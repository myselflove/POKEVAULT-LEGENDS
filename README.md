<div align="center">

# PokéVault Legends
### Cloud-Native Pokémon Collectibles Storefront on AWS EKS Auto Mode

[![AWS](https://img.shields.io/badge/AWS-ap--south--1-FF9900?logo=amazon-aws&logoColor=white)](https://aws.amazon.com/)
[![EKS Auto Mode](https://img.shields.io/badge/Kubernetes-v1.31_EKS_Auto_Mode-326CE5?logo=kubernetes&logoColor=white)](https://aws.amazon.com/eks/)
[![Terraform](https://img.shields.io/badge/Terraform-v1.6+-844FBA?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Argo CD](https://img.shields.io/badge/GitOps-Argo_CD-EF6B55?logo=argo&logoColor=white)](https://argoproj.github.io/cd/)
[![Argo Rollouts](https://img.shields.io/badge/Delivery-Canary_Rollouts-F38020?logo=argo&logoColor=white)](https://argoproj.github.io/rollouts/)
[![Prometheus](https://img.shields.io/badge/Metrics-Prometheus-E6522C?logo=prometheus&logoColor=white)](https://prometheus.io/)
[![Grafana](https://img.shields.io/badge/Dashboards-Grafana-F46800?logo=grafana&logoColor=white)](https://grafana.com/)
[![OpenCost](https://img.shields.io/badge/FinOps-OpenCost-00D3A9?logo=kubernetes&logoColor=white)](https://www.opencost.io/)

<br/>

<img src="public/assets/charizard_comic.png" alt="PokéVault Legends — Charizard Showcase" width="240" />
<img src="public/assets/pikachu_comic.png" alt="PokéVault Legends — Pikachu Showcase" width="240" />
<img src="public/assets/rayquaza_comic.png" alt="PokéVault Legends — Rayquaza Showcase" width="240" />

</div>

> **Non-Commercial Educational Project:** PokéVault Legends is a personal software engineering and cloud architecture showcase. No real goods are sold and no real monetary transactions occur. Pokémon is a registered trademark of Nintendo, Creatures Inc., and Game Freak.

---

## Live Public Endpoints (`ap-south-1`)

> **Important:** Because no custom domain / TLS certificate is attached, all endpoints run on **HTTP (port 80)**. If your browser (such as Brave) auto-upgrades `http://` to `https://`, disable **Upgrade connections to HTTPS** for the site or open with explicit `http://...:80`.

| Service / Dashboard | Public URL | Description |
| :--- | :--- | :--- |
| **Storefront (Frontend)** | http://k8s-pokevaultalb-4dbcce7d36-746159784.ap-south-1.elb.amazonaws.com | Containerized Vite storefront (Nginx) |
| **API Health** | http://k8s-pokevaultalb-4dbcce7d36-746159784.ap-south-1.elb.amazonaws.com/api/health | Gateway → `order-service` + RDS MySQL status |
| **Catalog API** | http://k8s-pokevaultalb-4dbcce7d36-746159784.ap-south-1.elb.amazonaws.com/api/cards | 64 products (`catalog-service` + Redis + MySQL) |
| **Categories API** | http://k8s-pokevaultalb-4dbcce7d36-746159784.ap-south-1.elb.amazonaws.com/api/categories | 18 storefront categories |
| **Argo CD UI** | http://k8s-argocd-pokevaul-8f56b3c4dd-1595563976.ap-south-1.elb.amazonaws.com | GitOps continuous delivery dashboard |
| **Grafana UI** | http://k8s-monitori-pokevaul-ad63738681-1786242795.ap-south-1.elb.amazonaws.com | Metrics, Loki logs & OpenCost dashboards |
| **OpenCost UI** | http://k8s-monitori-pokevaul-bd60281e90-751691335.ap-south-1.elb.amazonaws.com | Real-time Kubernetes cost visibility |
| **Prometheus UI** | http://k8s-monitori-pokevaul-580305f2ea-362867592.ap-south-1.elb.amazonaws.com | Raw metrics & scrape targets |

*(Loki and Alloy run as in-cluster log aggregation services and are queried directly inside Grafana → Explore → Loki.)*

### Retrieve Dashboard Passwords
```bash
# Argo CD (username: admin)
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d && echo

# Grafana (username: admin)
kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath="{.data.admin-password}" | base64 -d && echo
```

---

## Live Screenshots & Proof of Deployment

### 1. Architecture Diagrams (`ap-south-1`)
![PokéVault Legends — Production AWS Cloud Architecture](public/assets/production-aws-architecture.jpg)

![PokéVault Legends — Cloud-Native Platform Architecture](public/assets/architecture-diagram.jpg)

### 2. Live Storefront & API Gateway
#### Storefront Home (AWS ALB)
![Live Storefront](public/assets/live-storefront.png)

#### Product Detail Page (Graded Slab Showcase)
![Live Product Detail](public/assets/live-product-detail.png)

#### API Gateway Health JSON (`/api/health` — MySQL Connected)
![Live API Health JSON](public/assets/live-api-health.png)

### 3. GitOps — Argo CD
#### Applications View (`pokevault-production` — `Healthy` & `Synced`)
![Argo CD Applications](public/assets/live-argocd-apps.png)

#### Network Topology (All 5 Public ALBs & Microservices)
![Argo CD Network Topology](public/assets/live-argocd-topology.png)

### 4. Observability & FinOps
#### Grafana — Kubernetes / Compute Resources / Cluster
![Grafana Kubernetes Cluster Dashboard](public/assets/live-grafana-cluster.png)

#### Grafana — Kubernetes / Compute Resources / Namespace (`pokevault` Pods)
![Grafana PokeVault Pods Dashboard](public/assets/live-grafana-pods.png)

#### Grafana Loki — Live Pod Log Streaming (`{namespace="pokevault"}`)
![Grafana Loki Explore Logs](public/assets/live-grafana-loki.png)

#### OpenCost — Real-Time FinOps Cost Allocation
![OpenCost Dashboard](public/assets/live-opencost.png)

#### Prometheus — Live Scrape Targets (`UP`)
![Prometheus Targets](public/assets/live-prometheus-targets.png)

---

## Featured Storefront Visuals

| Charizard Slab | Pikachu Illustrator | Shining Rayquaza | Gengar Shadow |
| :---: | :---: | :---: | :---: |
| <img src="public/assets/charizard.png" alt="Charizard" width="160" /> | <img src="public/assets/pikachu.png" alt="Pikachu" width="160" /> | <img src="public/assets/rayquaza.png" alt="Rayquaza" width="160" /> | <img src="public/assets/gengar.png" alt="Gengar" width="160" /> |

| Lugia Legend | Mew Showcase | Card Detail View | Card Back View |
| :---: | :---: | :---: | :---: |
| <img src="public/assets/lugia.png" alt="Lugia" width="160" /> | <img src="public/assets/mew.png" alt="Mew" width="160" /> | <img src="public/assets/card_detail.png" alt="Card Detail" width="160" /> | <img src="public/assets/card_back.png" alt="Card Back" width="160" /> |

---

## Architecture Overview

Everything runs inside a **single unified Terraform root (`infra/`)** on **AWS EKS Auto Mode (`ap-south-1`)** — no custom domain required. A single AWS Application Load Balancer serves both the containerized Vite storefront (`/`) and the API gateway (`/api`), while each observability/GitOps dashboard runs on its own dedicated public ALB URL.

```mermaid
flowchart TD
    User["User / Browser"] --> ALB["AWS Application Load Balancer<br/>(HTTP :80 — ALB DNS)"]

    ALB -->|"/"| FE["Frontend Pod<br/>(Vite Static + Nginx :8080)"]
    ALB -->|"/api"| GW["Nginx API Gateway<br/>(:8080)"]

    GW -->|"/api/auth"| AUTH["Auth Service<br/>(:5001)"]
    GW -->|"/api/cards, /products, /categories, /search"| CAT["Catalog Service<br/>(:5002)"]
    GW -->|"/api/orders, /discounts, /settings, /paypal, /inventory"| ORD["Order Service<br/>(:5003 — Canary Rollout)"]

    CAT --> REDIS[("ElastiCache Redis 7")]
    CAT --> RDS[("RDS MySQL 8.0")]
    ORD --> RDS
    AUTH --> SM["AWS Secrets Manager<br/>(via External Secrets)"]

    subgraph GitOps_Obs["GitOps & Observability (Port-Forward Access)"]
        ARGO["Argo CD & Argo Rollouts"]
        PROM["Prometheus & Grafana"]
        LOKI["Loki & Grafana Alloy"]
        OC["OpenCost FinOps"]
    end
```

### Stack Highlights
- **Frontend:** Vite multi-page storefront, React admin dashboard, Three.js 3D card viewer, packaged as a non-root Nginx container ([Dockerfile](Dockerfile), [frontend.nginx.conf](frontend.nginx.conf)).
- **Microservices:** Node.js 20 + Express (`auth-service`, `catalog-service`, `order-service`) behind `nginx-gateway`, with MySQL 8.0 and Redis 7 (with in-memory cache fallback).
- **Cloud & IaC:** Single unified Terraform stack ([infra/](infra/)) provisioning VPC, EKS Auto Mode (v1.31), RDS MySQL, ElastiCache Redis, ECR, Secrets Manager, GitHub OIDC IAM role, and all Helm addons.
- **GitOps:** Argo CD ([gitops/root-app.yaml](gitops/root-app.yaml)) + Helm chart ([gitops/helm-chart/](gitops/helm-chart/)) + Argo Rollouts canary deployment for `order-service`.
- **Observability & FinOps:** `kube-prometheus-stack` (Prometheus + Grafana), Loki, Grafana Alloy, and OpenCost.
- **CI/CD:** Simple GitHub Actions workflow ([.github/workflows/ci-cd.yml](.github/workflows/ci-cd.yml)) that runs lint, tests, contract audit, and build on every push/PR — and pushes all 5 images to ECR + bumps Argo CD image tags when `AWS_ACCOUNT_ID` is configured.

---

## Project Structure

```text
.
├── .github/workflows/ci-cd.yml   # GitHub Actions CI/CD (test, lint, build, ECR, Argo CD)
├── gitops/                       # Argo CD root app & Helm chart
├── infra/                        # Unified Terraform stack (VPC, EKS, RDS, Redis, ECR, Helm addons)
├── public/assets/                # Storefront artwork & static assets
├── scripts/
│   ├── deploy.sh                 # One-command bootstrap + Terraform apply + ECR push + Helm/Argo CD
│   └── destroy.sh                # One-command cleanup + Terraform destroy
├── services/
│   ├── auth-service/             # Admin auth & JWT service (:5001)
│   ├── catalog-service/          # Catalog, categories, search & Redis cache (:5002)
│   ├── order-service/            # Orders, inventory, PayPal & reconciliation (:5003)
│   ├── nginx-gateway/            # API reverse proxy & rate limiting (:8080)
│   └── db/                       # MySQL schema & seed scripts
├── src/                          # Frontend JS/JSX, Three.js viewer, Admin dashboard
├── test/                         # Storefront unit tests
├── docker-compose.yml            # Local full-stack environment
├── Dockerfile                    # Multi-stage Vite + non-root Nginx frontend image
└── test-contract-audit.mjs       # Cross-file IaC, Helm, CI & service contract checks
```

---

## Local Development

### Option 1: Frontend Only (with built-in offline catalog fallback)
```bash
npm ci
npm run dev
```

### Option 2: Full Stack with Docker Compose
```bash
docker compose up -d --build
docker compose ps
```

### Tests, Lint & Build
```bash
npm run lint
npm test
npm test --prefix services/auth-service
npm test --prefix services/catalog-service
npm test --prefix services/order-service
node test-contract-audit.mjs
npm run build
```

---

## AWS EKS Deployment (`ap-south-1`)

### Prerequisites
- AWS CLI v2 configured (`aws sts get-caller-identity`)
- Terraform `>= 1.6`
- Docker Desktop running
- `kubectl` & `helm`
- `bash` (Git Bash / WSL on Windows)

### Deploy Everything (Single Command)
`scripts/deploy.sh` bootstraps the Terraform S3 state backend & DynamoDB lock table, applies `infra/`, builds & pushes all 5 Docker images to ECR, deploys the Helm chart + Argo CD root app, and prints the live ALB URL.

```bash
bash scripts/deploy.sh
```

To force rebuilding container images:
```bash
bash scripts/deploy.sh --force-build
```

### Access Dashboards
Each dashboard is exposed on its own dedicated public ALB URL (`kubectl get ingress -A`), or you can optionally use port-forward locally:
```bash
# List all public URLs
kubectl get ingress -A
```

### Destroy Everything (Single Command)
Removes Argo CD apps, releases the ALB cleanly, and destroys the entire `infra/` stack:
```bash
bash scripts/destroy.sh
```

---

## GitHub Actions CI/CD Variables

To enable automatic ECR image pushes and Argo CD tag updates on pushes to `main`, configure these **Repository Variables** in GitHub (`Settings → Secrets and variables → Actions → Variables`):

- `AWS_ACCOUNT_ID`: Your 12-digit AWS Account ID
- `AWS_REGION`: `ap-south-1`
