# Azure AKS GitOps CI/CD Platform

A production-style DevOps portfolio project: a small FastAPI service shipped to
**Azure Kubernetes Service (AKS)** with **Terraform** infrastructure,
**Helm** packaging, **GitHub Actions** CI/CD using **OIDC federation**
(no stored cloud secrets), an equivalent **Azure Pipelines** definition,
image scanning with **Trivy**, and **Prometheus/Grafana** observability.

Built by **Mohideen Farhan** — Cloud DevOps Engineer
(AZ-900, AZ-400, Google Cloud Professional Cloud DevOps Engineer).

## Architecture

```mermaid
flowchart LR
    Dev[Developer] -->|git push| GH[GitHub repo]
    GH --> CI[GitHub Actions CI<br/>ruff · pytest · docker build · Trivy · helm lint · terraform fmt]
    CI -->|on success| CD[GitHub Actions CD<br/>OIDC login to Entra ID]
    CD -->|push image| ACR[Azure Container Registry]
    CD -->|helm upgrade| AKS[AKS cluster]
    TF[Terraform] -->|provisions| RG[Resource Group]
    RG --> ACR
    RG --> AKS
    RG --> LA[Log Analytics]
    AKS -->|AcrPull via managed identity| ACR
    AKS --> Pods[FastAPI pods<br/>HPA · probes · non-root]
    Pods -->|/metrics| Prom[Prometheus]
    Prom --> Graf[Grafana dashboard]
    Prom --> Alerts[Alert rules]
    Ing[Ingress] --> Pods
```

## Features

- **FastAPI service** — `/healthz`, `/readyz`, `/version`, Prometheus
  `/metrics`, and a small items CRUD API with an in-memory store, plus pytest
  coverage.
- **Hardened container** — multi-stage Dockerfile, non-root user, slim
  runtime, healthcheck, `.dockerignore`, docker-compose for local dev.
- **Helm chart** — Deployment, Service, Ingress, HPA (CPU + memory),
  ConfigMap, ServiceAccount, liveness/readiness probes, resource
  requests/limits, pod/container security contexts (non-root, read-only root
  filesystem, dropped capabilities, seccomp), Prometheus scrape annotations
  and an optional ServiceMonitor.
- **Terraform (Azure)** — resource group, VNet + AKS subnet, ACR (admin
  disabled), AKS with system-assigned managed identity, Azure CNI, autoscaling
  node pool, Log Analytics + OMS agent, and an `AcrPull` role assignment so
  the kubelet identity pulls images with no secrets. Variables with
  validation, outputs, and a remote-state backend example.
- **GitHub Actions CI** — ruff lint, pytest, Docker build, Trivy scan
  (fails on HIGH/CRITICAL), Helm lint/template, Terraform fmt check.
- **GitHub Actions CD** — OIDC login to Microsoft Entra ID (no client
  secrets), build + push to ACR, `helm upgrade --atomic` to AKS, rollout
  verification, protected `production` environment.
- **Azure Pipelines** — `azure-pipelines.yml` mirrors the same CI/CD stages
  using a workload-identity-federated service connection.
- **Monitoring** — Prometheus alert rules (error rate, p95 latency, target
  down) and an importable Grafana dashboard JSON.
- **Developer UX** — Makefile, bootstrap/deploy/smoke-test shell scripts.

## Repository layout

```text
.
├── app/                     # FastAPI service
├── tests/                   # pytest suite
├── Dockerfile               # multi-stage, non-root
├── docker-compose.yml       # local dev
├── helm/azure-aks-gitops-cicd/   # Helm chart
├── terraform/               # Azure infrastructure
├── .github/workflows/       # CI + CD (OIDC)
├── azure-pipelines.yml      # Azure Pipelines alternative
├── monitoring/              # Grafana dashboard + alert rules
├── scripts/                 # bootstrap / deploy / smoke-test
└── Makefile
```

## Run locally

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
pytest -q
uvicorn app.main:app --reload --port 8000
# or: make compose-up
curl http://127.0.0.1:8000/healthz
curl http://127.0.0.1:8000/metrics
BASE_URL=http://127.0.0.1:8000 ./scripts/smoke-test.sh
```

## Deploy to Azure

> ⚠️ **Cost warning:** AKS nodes, ACR, load balancers and Log Analytics are
> billable Azure resources. Use a small node size, and run
> `terraform destroy` (see Cleanup) when you are done experimenting.

### 1. Provision infrastructure

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # edit values if needed
terraform init
terraform plan
terraform apply
terraform output
```

For team use, copy `backend.tf.example` to `backend.tf`, point it at an
Azure Storage account, and run `terraform init -migrate-state`.

### 2. Configure GitHub OIDC (no secrets)

1. In Microsoft Entra ID, create an app registration and add a **federated
   credential** for this GitHub repository (and the `production`
   environment).
2. Grant that identity `AcrPush` on the registry and
   `Azure Kubernetes Service Cluster User Role` on the cluster.
3. In the GitHub repo, add **variables** (not secrets):
   `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`,
   `ACR_NAME`, `ACR_LOGIN_SERVER`, `AKS_RESOURCE_GROUP`, `AKS_CLUSTER_NAME`.
4. Create a `production` environment with required reviewers.

### 3. Deploy

Push to `main` — CI runs first, then CD builds, pushes to ACR and deploys
with Helm. Or deploy manually:

```bash
export ACR_NAME=... ACR_LOGIN_SERVER=... \
       AKS_RESOURCE_GROUP=... AKS_CLUSTER_NAME=...
./scripts/deploy.sh
```

### Cleanup

```bash
helm uninstall azure-aks-gitops-cicd -n production
terraform -chdir=terraform destroy
```

## Monitoring

- Pods expose `/metrics` and carry Prometheus scrape annotations; enable
  `serviceMonitor.enabled=true` if you run the Prometheus Operator.
- Import `monitoring/grafana-dashboard.json` into Grafana.
- Load `monitoring/prometheus-alerts.yaml` as Prometheus rule files.

## Resume bullets

- Built an end-to-end CI/CD platform deploying a containerised FastAPI
  service to Azure AKS: GitHub Actions CI (lint, tests, Trivy image scan,
  Helm/Terraform validation) and OIDC-federated CD to ACR + Helm with a
  protected production environment and zero stored cloud secrets.
- Provisioned Azure infrastructure as code with Terraform — AKS with managed
  identity and Azure CNI, ACR with `AcrPull` role assignment, VNet, and Log
  Analytics — with validated variables, outputs and remote-state support.
- Packaged the workload as a production Helm chart (HPA, probes, resource
  limits, non-root/read-only security contexts, Ingress, ConfigMap) with
  Prometheus metrics, alert rules and a Grafana dashboard for observability.

## License

MIT — see [LICENSE](LICENSE).
