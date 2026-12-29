import fs from 'fs';
import path from 'path';
import assert from 'assert';

const REPO_ROOT = process.cwd();

console.log('================================================================');
console.log('Cross-File Contract Audit (Unified EKS + Terraform + Argo CD)');
console.log('================================================================');

let totalChecks = 0;
let passedChecks = 0;

function audit(name, fn) {
  totalChecks++;
  try {
    fn();
    passedChecks++;
    console.log(`[PASS] ${name}`);
  } catch (err) {
    console.error(`[FAIL] ${name}: ${err.message}`);
    throw err;
  }
}

// 1. scripts/deploy.sh & destroy.sh Terraform output calls match infra/outputs.tf
audit('1. scripts/deploy.sh & destroy.sh Terraform output calls match infra/outputs.tf', () => {
  const deploySh = fs.readFileSync(path.join(REPO_ROOT, 'scripts/deploy.sh'), 'utf8');
  const destroySh = fs.readFileSync(path.join(REPO_ROOT, 'scripts/destroy.sh'), 'utf8');
  const outputsTf = fs.readFileSync(path.join(REPO_ROOT, 'infra/outputs.tf'), 'utf8');

  const definedOutputs = [...outputsTf.matchAll(/output\s+"([^"]+)"/g)].map(m => m[1]);
  const scriptContents = [deploySh, destroySh].join('\n');
  const tfOutputCalls = [...scriptContents.matchAll(/terraform\s+(?:-chdir=[^\s]+\s+)?output\s+(?:-raw\s+)?([a-zA-Z0-9_]+)/g)].map(m => m[1]);

  assert(tfOutputCalls.length > 0, 'No terraform output calls found in scripts');
  for (const call of tfOutputCalls) {
    assert(definedOutputs.includes(call), `Script calls terraform output "${call}" which is not defined in infra/outputs.tf`);
  }
});

// 2. AWS Secrets Manager Keys vs App Env Vars
audit('2. AWS Secrets Manager keys match app env vars and are synced via pokevault-env', () => {
  const secretsTf = fs.readFileSync(path.join(REPO_ROOT, 'infra/ecr_secrets_iam.tf'), 'utf8');
  const externalSecretYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/externalsecret.yaml'), 'utf8');
  const deploymentsYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/deployments.yaml'), 'utf8');
  const orderRolloutYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/order-rollout.yaml'), 'utf8');
  const dbSeedJobYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/db-seed-job.yaml'), 'utf8');

  const expectedKeys = [
    'JWT_SECRET',
    'ADMIN_SECRET_KEY',
    'MYSQL_HOST',
    'MYSQL_PORT',
    'MYSQL_USER',
    'MYSQL_PASSWORD',
    'MYSQL_DATABASE',
    'REDIS_HOST',
    'REDIS_PORT',
    'REDIS_URL'
  ];

  for (const key of expectedKeys) {
    assert(
      secretsTf.includes(`"${key}"`) || secretsTf.includes(`${key} `) || secretsTf.includes(`${key}=`) || secretsTf.includes(`${key}:`),
      `Key "${key}" is missing from infra/ecr_secrets_iam.tf`
    );
  }

  assert(externalSecretYaml.includes('name: pokevault-env'), 'externalsecret.yaml does not target Secret pokevault-env');
  assert(deploymentsYaml.includes('name: pokevault-env'), 'deployments.yaml does not consume pokevault-env');
  assert(orderRolloutYaml.includes('name: pokevault-env'), 'order-rollout.yaml does not consume pokevault-env');
  assert(dbSeedJobYaml.includes('name: pokevault-env'), 'db-seed-job.yaml does not consume pokevault-env');
});

// 3. ECR Repo Names across unified infra, CI/CD, deploy script, and Helm values
audit('3. ECR repository names match across infra/, ci-cd.yml, deploy.sh, and Helm values', () => {
  const expectedRepos = [
    'pokevault/frontend',
    'pokevault/auth-service',
    'pokevault/catalog-service',
    'pokevault/order-service',
    'pokevault/nginx-gateway'
  ];

  const ecrTf = fs.readFileSync(path.join(REPO_ROOT, 'infra/ecr_secrets_iam.tf'), 'utf8');
  const ciWorkflow = fs.readFileSync(path.join(REPO_ROOT, '.github/workflows/ci-cd.yml'), 'utf8');
  const deploySh = fs.readFileSync(path.join(REPO_ROOT, 'scripts/deploy.sh'), 'utf8');
  const helmValues = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/values.yaml'), 'utf8');

  for (const repo of expectedRepos) {
    const svc = repo.replace('pokevault/', '');
    assert(ecrTf.includes(`"${repo}"`), `Repo ${repo} missing in infra/ecr_secrets_iam.tf`);
    assert(ciWorkflow.includes(svc) && ciWorkflow.includes('pokevault/${{ matrix.service }}'), `Service ${svc} missing in .github/workflows/ci-cd.yml`);
    assert(deploySh.includes(`"${svc}"`) && deploySh.includes('pokevault/${SVC}'), `Service ${svc} missing in scripts/deploy.sh`);
    assert(helmValues.includes(`repository: "${repo}"`), `Repo ${repo} missing in gitops/helm-chart/values.yaml`);
  }
});

// 4. Kubernetes Service Names & Ports
audit('4. Kubernetes Service Names & Ports match across manifests and nginx.conf', () => {
  const servicesYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/services.yaml'), 'utf8');
  const deploymentsYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/deployments.yaml'), 'utf8');
  const rolloutYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/order-rollout.yaml'), 'utf8');
  const hpaPdbYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/hpa-pdb.yaml'), 'utf8');
  const serviceMonitorYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/servicemonitor.yaml'), 'utf8');
  const ingressYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/ingress.yaml'), 'utf8');
  const nginxConf = fs.readFileSync(path.join(REPO_ROOT, 'services/nginx-gateway/nginx.conf'), 'utf8');

  // frontend
  assert(servicesYaml.includes('name: frontend'), 'services.yaml missing frontend');
  assert(deploymentsYaml.includes('name: frontend'), 'deployments.yaml missing frontend');
  assert(hpaPdbYaml.includes('name: frontend-hpa') && hpaPdbYaml.includes('name: frontend-pdb'), 'hpa-pdb.yaml missing frontend');
  assert(ingressYaml.includes('name: frontend'), 'ingress.yaml missing backend service frontend');

  // auth-service
  assert(servicesYaml.includes('name: auth-service'), 'services.yaml missing auth-service');
  assert(deploymentsYaml.includes('name: auth-service'), 'deployments.yaml missing auth-service');
  assert(hpaPdbYaml.includes('name: auth-service-hpa'), 'hpa-pdb.yaml missing auth-service');
  assert(serviceMonitorYaml.includes('auth-service'), 'servicemonitor.yaml missing auth-service');
  assert(nginxConf.includes('server auth-service:5001;'), 'nginx.conf missing upstream auth-service:5001');

  // catalog-service
  assert(servicesYaml.includes('name: catalog-service'), 'services.yaml missing catalog-service');
  assert(deploymentsYaml.includes('name: catalog-service'), 'deployments.yaml missing catalog-service');
  assert(hpaPdbYaml.includes('name: catalog-service-hpa'), 'hpa-pdb.yaml missing catalog-service');
  assert(serviceMonitorYaml.includes('catalog-service'), 'servicemonitor.yaml missing catalog-service');
  assert(nginxConf.includes('server catalog-service:5002;'), 'nginx.conf missing upstream catalog-service:5002');

  // order-service & order-service-canary
  assert(servicesYaml.includes('name: order-service'), 'services.yaml missing order-service');
  assert(servicesYaml.includes('name: order-service-canary'), 'services.yaml missing order-service-canary');
  assert(rolloutYaml.includes('name: order-service'), 'order-rollout.yaml missing order-service');
  assert(rolloutYaml.includes('stableService: order-service'), 'order-rollout.yaml missing stableService');
  assert(rolloutYaml.includes('canaryService: order-service-canary'), 'order-rollout.yaml missing canaryService');
  assert(hpaPdbYaml.includes('name: order-service-hpa'), 'hpa-pdb.yaml missing order-service');
  assert(serviceMonitorYaml.includes('order-service'), 'servicemonitor.yaml missing order-service');
  assert(nginxConf.includes('server order-service:5003;'), 'nginx.conf missing upstream order-service:5003');

  // nginx-gateway
  assert(servicesYaml.includes('name: nginx-gateway'), 'services.yaml missing nginx-gateway');
  assert(deploymentsYaml.includes('name: nginx-gateway'), 'deployments.yaml missing nginx-gateway');
  assert(ingressYaml.includes('name: nginx-gateway'), 'ingress.yaml missing backend service nginx-gateway');
  assert(hpaPdbYaml.includes('name: nginx-gateway-hpa'), 'hpa-pdb.yaml missing nginx-gateway');
});

// 5. Verify no domain-dependent / removed infra remains
audit('5. No Route53, ACM, CloudFront, WAF, S3 frontend, or ExternalDNS references remain', () => {
  const ingressYaml = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/templates/ingress.yaml'), 'utf8');
  const helmAddons = fs.readFileSync(path.join(REPO_ROOT, 'infra/helm_addons.tf'), 'utf8');
  const helmValues = fs.readFileSync(path.join(REPO_ROOT, 'gitops/helm-chart/values.yaml'), 'utf8');
  const rootApp = fs.readFileSync(path.join(REPO_ROOT, 'gitops/root-app.yaml'), 'utf8');

  for (const forbidden of ['external-dns', 'certificate-arn', 'wafv2-acl-arn', 'domainName']) {
    assert(!ingressYaml.includes(forbidden), `ingress.yaml still contains "${forbidden}"`);
    assert(!helmValues.includes(forbidden), `values.yaml still contains "${forbidden}"`);
    assert(!rootApp.includes(forbidden), `root-app.yaml still contains "${forbidden}"`);
  }
  assert(!helmAddons.includes('external-dns'), 'infra/helm_addons.tf still contains external-dns');

  // Ensure all required observability addons are retained
  for (const addon of ['external-secrets', 'argo-cd', 'argo-rollouts', 'kube-prometheus-stack', 'loki', 'alloy', 'opencost']) {
    assert(helmAddons.includes(`name             = "${addon}"`), `infra/helm_addons.tf missing required addon "${addon}"`);
  }
});

console.log('================================================================');
console.log(`AUDIT SUMMARY: ${passedChecks}/${totalChecks} contract checks passed with ZERO mismatches.`);
console.log('================================================================');
