#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

REGION="${AWS_REGION:-ap-south-1}"

echo "[destroy] Validating AWS credentials..."
ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text --region "${REGION}")
if [[ -z "${ACCOUNT_ID}" || "${ACCOUNT_ID}" == "None" ]]; then
  echo "[destroy] ERROR: Unable to retrieve AWS Account ID." >&2
  exit 1
fi
echo "[destroy] Authenticated as AWS Account: ${ACCOUNT_ID}"

# 1. Remove Argo CD apps, Helm release & Ingress so the ALB cleanly detaches
EKS_CLUSTER_NAME=$(terraform -chdir="${REPO_ROOT}/infra" output -raw eks_cluster_name 2>/dev/null || echo "")
if [[ -n "${EKS_CLUSTER_NAME}" ]]; then
  echo "[destroy] Updating kubeconfig for ${EKS_CLUSTER_NAME}..."
  if aws eks update-kubeconfig --region "${REGION}" --name "${EKS_CLUSTER_NAME}" 2>/dev/null; then
    echo "[destroy] Deleting Argo CD Applications..."
    kubectl get applications.argoproj.io -n argocd -o jsonpath='{.items[*].metadata.name}' 2>/dev/null | xargs -I {} kubectl patch application {} -n argocd -p '{"metadata":{"finalizers":null}}' --type=merge 2>/dev/null || true
    kubectl delete applications.argoproj.io --all -n argocd --ignore-not-found=true --timeout=30s || true

    echo "[destroy] Uninstalling Helm release and deleting Ingresses..."
    helm uninstall pokevault -n pokevault 2>/dev/null || true
    kubectl delete ingress --all -A --ignore-not-found=true

    echo "[destroy] Polling AWS ELBv2 until ALB is deleted..."
    while true; do
      ALB_COUNT=$(aws elbv2 describe-load-balancers --region "${REGION}" \
        --query "length(LoadBalancers[?contains(LoadBalancerName, 'pokevault')])" --output text 2>/dev/null || echo "0")
      if [[ "${ALB_COUNT}" -eq 0 || "${ALB_COUNT}" == "None" ]]; then
        echo "[destroy] All ALBs removed."
        break
      fi
      echo "[destroy] Waiting for ${ALB_COUNT} active ALB(s) to delete... (10s)"
      sleep 10
    done

    echo "[destroy] Waiting 20s for ENIs to detach..."
    sleep 20

    kubectl delete namespace pokevault --ignore-not-found=true --timeout=60s || true
  fi
fi

# 2. Destroy complete unified infrastructure (EKS, VPC, RDS, Redis, ECR, Secrets Manager, IAM, Helm addons)
echo "[destroy] Destroying unified infrastructure in infra/..."
MAX_RETRIES=4
RETRY_DELAY=20
DESTROY_SUCCESS=false

for ((i=1; i<=MAX_RETRIES; i++)); do
  echo "[destroy] Attempt $i of $MAX_RETRIES: terraform destroy..."
  if terraform -chdir="${REPO_ROOT}/infra" destroy -auto-approve -var="aws_region=${REGION}"; then
    DESTROY_SUCCESS=true
    echo "[destroy] Full infrastructure teardown completed."
    break
  else
    echo "[destroy] Attempt $i failed (likely transient VPC/ENI dependency). Retrying in ${RETRY_DELAY}s..."
    sleep "${RETRY_DELAY}"
  fi
done

if [[ "${DESTROY_SUCCESS}" != "true" ]]; then
  echo "[destroy] ERROR: Terraform destroy failed after $MAX_RETRIES attempts." >&2
  exit 1
fi
