#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

REGION="${AWS_REGION:-ap-south-1}"
LOCK_TABLE="pokevault-tflock"
FORCE_BUILD=false

for arg in "$@"; do
  if [[ "${arg}" == "--force-build" ]]; then
    FORCE_BUILD=true
  fi
done

echo "[deploy] Checking AWS credentials..."
ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text --region "${REGION}")
if [[ -z "${ACCOUNT_ID}" || "${ACCOUNT_ID}" == "None" ]]; then
  echo "[deploy] ERROR: Unable to retrieve AWS Account ID." >&2
  exit 1
fi
echo "[deploy] Authenticated as AWS Account: ${ACCOUNT_ID}"

# Resolve GitHub repo (owner/name) and clone URL dynamically from git remote if available
RAW_GIT_URL=$(git -C "${REPO_ROOT}" config --get remote.origin.url 2>/dev/null || echo "")
if [[ -z "${RAW_GIT_URL}" ]]; then
  GIT_REPO_URL="${GIT_REPO_URL:-https://github.com/myselflove/POKEVAULT-LEGENDS.git}"
elif [[ "${RAW_GIT_URL}" =~ ^git@github\.com:(.+)\.git$ ]]; then
  GIT_REPO_URL="https://github.com/${BASH_REMATCH[1]}.git"
elif [[ "${RAW_GIT_URL}" =~ ^git@github\.com:(.+)$ ]]; then
  GIT_REPO_URL="https://github.com/${BASH_REMATCH[1]}.git"
else
  GIT_REPO_URL="${RAW_GIT_URL}"
fi
GITHUB_REPO=$(echo "${GIT_REPO_URL}" | sed -E 's#^https?://github\.com/##; s#\.git$##')

# 1. Ensure Terraform remote state backend (S3 bucket + DynamoDB lock table)
STATE_BUCKET="pokevault-tfstate-${ACCOUNT_ID}"
echo "[deploy] Ensuring Terraform state bucket: ${STATE_BUCKET} in ${REGION}..."
if ! aws s3api head-bucket --bucket "${STATE_BUCKET}" --region "${REGION}" 2>/dev/null; then
  if [[ "${REGION}" == "us-east-1" ]]; then
    aws s3api create-bucket --bucket "${STATE_BUCKET}" --region "${REGION}"
  else
    aws s3api create-bucket --bucket "${STATE_BUCKET}" --region "${REGION}" \
      --create-bucket-configuration LocationConstraint="${REGION}"
  fi
  echo "[deploy] S3 state bucket created."
else
  echo "[deploy] S3 state bucket already exists."
fi

aws s3api put-bucket-versioning \
  --bucket "${STATE_BUCKET}" \
  --versioning-configuration Status=Enabled \
  --region "${REGION}"

aws s3api put-bucket-encryption \
  --bucket "${STATE_BUCKET}" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}' \
  --region "${REGION}"

aws s3api put-public-access-block \
  --bucket "${STATE_BUCKET}" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true \
  --region "${REGION}"

echo "[deploy] Ensuring DynamoDB lock table: ${LOCK_TABLE} in ${REGION}..."
if ! aws dynamodb describe-table --table-name "${LOCK_TABLE}" --region "${REGION}" 2>/dev/null; then
  aws dynamodb create-table \
    --table-name "${LOCK_TABLE}" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "${REGION}"
  aws dynamodb wait table-exists --table-name "${LOCK_TABLE}" --region "${REGION}"
  echo "[deploy] DynamoDB lock table created."
else
  echo "[deploy] DynamoDB lock table already exists."
fi

cat <<EOF > "${REPO_ROOT}/infra/backend.hcl"
bucket = "${STATE_BUCKET}"
EOF

# 2. Provision complete unified infrastructure (VPC, EKS Auto Mode, RDS, Redis, ECR, Secrets Manager, Argo CD, Observability)
echo "[deploy] Provisioning unified infrastructure in infra/..."
terraform -chdir="${REPO_ROOT}/infra" init -backend-config=backend.hcl -reconfigure
TF_MAX_ATTEMPTS=3
TF_ATTEMPT=1
until terraform -chdir="${REPO_ROOT}/infra" apply -auto-approve -var="aws_region=${REGION}" -var="github_repo=${GITHUB_REPO}"; do
  if [ $TF_ATTEMPT -ge $TF_MAX_ATTEMPTS ]; then
    echo "[deploy] ERROR: Terraform apply failed after $TF_ATTEMPT attempts." >&2
    exit 1
  fi
  echo "[deploy] Terraform apply attempt $TF_ATTEMPT failed. Retrying in 10s..."
  sleep 10
  ((TF_ATTEMPT++))
done

EKS_CLUSTER_NAME=$(terraform -chdir="${REPO_ROOT}/infra" output -raw eks_cluster_name)

# 3. Build & Push all 5 container images to ECR (linux/amd64)
echo "[deploy] Authenticating Docker with ECR..."
aws ecr get-login-password --region "${REGION}" | docker login --username AWS --password-stdin "${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

SERVICES=("auth-service" "catalog-service" "order-service" "nginx-gateway" "frontend")
for SVC in "${SERVICES[@]}"; do
  IMAGE_URI="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/pokevault/${SVC}:latest"

  IMAGE_EXISTS=false
  if [[ "${FORCE_BUILD}" != "true" ]]; then
    if aws ecr describe-images --repository-name "pokevault/${SVC}" --image-ids imageTag=latest --region "${REGION}" >/dev/null 2>&1; then
      IMAGE_EXISTS=true
    fi
  fi

  if [[ "${IMAGE_EXISTS}" == "true" ]]; then
    echo "[deploy] Image pokevault/${SVC}:latest already exists in ECR. Skipping build (pass --force-build to override)."
  else
    echo "[deploy] Building and pushing ${SVC} (--platform linux/amd64) -> ${IMAGE_URI}..."
    if [[ "${SVC}" == "frontend" ]]; then
      docker build --platform linux/amd64 -t "${IMAGE_URI}" -f "${REPO_ROOT}/Dockerfile" "${REPO_ROOT}"
    else
      docker build --platform linux/amd64 -t "${IMAGE_URI}" "${REPO_ROOT}/services/${SVC}"
    fi
    docker push "${IMAGE_URI}"
  fi
done

# 4. Update kubeconfig
echo "[deploy] Configuring kubectl context for ${EKS_CLUSTER_NAME}..."
aws eks update-kubeconfig --region "${REGION}" --name "${EKS_CLUSTER_NAME}"

# 5. Update Argo CD root application manifest parameters
PYTHON_BIN=""
if command -v python3 >/dev/null 2>&1 && python3 -c "import sys" >/dev/null 2>&1; then
  PYTHON_BIN="python3"
elif command -v python >/dev/null 2>&1 && python -c "import sys" >/dev/null 2>&1; then
  PYTHON_BIN="python"
else
  echo "[deploy] ERROR: Python 3 is required but not found on PATH." >&2
  exit 1
fi
ROOT_APP_FILE="${REPO_ROOT}/gitops/root-app.yaml"
ACCOUNT_ID="${ACCOUNT_ID}" REGION="${REGION}" GIT_REPO_URL="${GIT_REPO_URL}" ROOT_APP_FILE="${ROOT_APP_FILE}" "${PYTHON_BIN}" -c '
import os, re

root_app = os.environ["ROOT_APP_FILE"]
account_id = os.environ["ACCOUNT_ID"]
region = os.environ["REGION"]
repo_url = os.environ["GIT_REPO_URL"]

with open(root_app, "r") as f:
    content = f.read()

content = re.sub(r"(repoURL:\s*)\S+", lambda m: f"{m.group(1)}{repo_url}", content)
content = re.sub(r"(- name: awsAccountId\s+value:\s*)\"[^\"]*\"", lambda m: f"{m.group(1)}\"{account_id}\"", content)
content = re.sub(r"(- name: awsRegion\s+value:\s*)\"[^\"]*\"", lambda m: f"{m.group(1)}\"{region}\"", content)

with open(root_app, "w") as f:
    f.write(content)
'

# 6. Wait for CRDs & controllers
echo "[deploy] Waiting for required CRDs and controllers..."
for crd in clustersecretstores.external-secrets.io externalsecrets.external-secrets.io rollouts.argoproj.io servicemonitors.monitoring.coreos.com applications.argoproj.io; do
  kubectl wait --for condition=established --timeout=180s "crd/${crd}" 2>/dev/null || true
done

kubectl rollout status deployment/external-secrets-webhook -n external-secrets --timeout=180s 2>/dev/null || true
kubectl rollout status deployment/argo-rollouts -n argo-rollouts --timeout=180s 2>/dev/null || true
kubectl rollout status deployment/argo-cd-argocd-server -n argocd --timeout=180s 2>/dev/null || true

# 7. Install/upgrade Helm chart and apply Argo CD root app
echo "[deploy] Deploying PokéVault Helm Chart..."
kubectl delete job pokevault-db-seeder -n pokevault --ignore-not-found 2>/dev/null || true
MAX_ATTEMPTS=5
ATTEMPT=1
until helm upgrade --install pokevault "${REPO_ROOT}/gitops/helm-chart" \
  --namespace pokevault \
  --create-namespace \
  --set awsAccountId="${ACCOUNT_ID}" \
  --set awsRegion="${REGION}" \
  --force-conflicts; do
  if [ $ATTEMPT -ge $MAX_ATTEMPTS ]; then
    echo "[deploy] ERROR: Helm upgrade failed after $MAX_ATTEMPTS attempts." >&2
    exit 1
  fi
  echo "[deploy] Helm upgrade attempt $ATTEMPT failed. Waiting 10s..."
  sleep 10
  ((ATTEMPT++))
done

echo "[deploy] Applying Argo CD Root Application..."
kubectl apply -f "${ROOT_APP_FILE}"

# 8. Verify workload convergence
echo "[deploy] Verifying deployment rollouts..."
kubectl rollout status deployment/frontend -n pokevault --timeout=300s
kubectl rollout status deployment/auth-service -n pokevault --timeout=300s
kubectl rollout status deployment/catalog-service -n pokevault --timeout=300s
kubectl rollout status deployment/nginx-gateway -n pokevault --timeout=300s
kubectl wait --for=condition=Ready pod -l app=order-service -n pokevault --timeout=300s 2>/dev/null || true
kubectl wait --for=condition=complete job/pokevault-db-seeder -n pokevault --timeout=300s 2>/dev/null || true

echo ""
echo "[deploy] PokéVault Stack deployed successfully!"
ALB_HOST=$(kubectl get ingress pokevault-ingress -n pokevault -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "")
if [[ -n "${ALB_HOST}" ]]; then
  echo "  App URL (Storefront + API): http://${ALB_HOST}"
  echo "  API Health Check:           http://${ALB_HOST}/api/health"
else
  echo "  ALB is still provisioning. Check with: kubectl get ingress -n pokevault"
fi
echo ""
echo "  Argo CD UI: kubectl port-forward svc/argo-cd-argocd-server -n argocd 8081:80"
echo "  Grafana UI: kubectl port-forward svc/kube-prometheus-stack-grafana -n monitoring 3000:80"
echo "  OpenCost:   kubectl port-forward svc/opencost -n monitoring 9090:9090"
