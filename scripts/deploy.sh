#!/usr/bin/env bash
# Build, push and deploy the API to AKS.
# Required environment variables:
#   ACR_NAME            e.g. aksgitopsdevacr
#   ACR_LOGIN_SERVER    e.g. aksgitopsdevacr.azurecr.io
#   AKS_RESOURCE_GROUP  e.g. rg-aks-gitops-dev
#   AKS_CLUSTER_NAME    e.g. aks-aks-gitops-dev
# Optional: IMAGE_TAG (default: short git SHA), NAMESPACE, RELEASE
set -euo pipefail

cd "$(dirname "$0")/.."

: "${ACR_NAME:?set ACR_NAME}"
: "${ACR_LOGIN_SERVER:?set ACR_LOGIN_SERVER}"
: "${AKS_RESOURCE_GROUP:?set AKS_RESOURCE_GROUP}"
: "${AKS_CLUSTER_NAME:?set AKS_CLUSTER_NAME}"

IMAGE_NAME="azure-aks-gitops-cicd"
IMAGE_TAG="${IMAGE_TAG:-$(git rev-parse --short HEAD 2>/dev/null || echo latest)}"
NAMESPACE="${NAMESPACE:-production}"
RELEASE="${RELEASE:-azure-aks-gitops-cicd}"
IMAGE="${ACR_LOGIN_SERVER}/${IMAGE_NAME}:${IMAGE_TAG}"

echo "==> Logging in to ACR (${ACR_NAME})"
az acr login --name "${ACR_NAME}"

echo "==> Building and pushing ${IMAGE}"
docker build -t "${IMAGE}" .
docker push "${IMAGE}"

echo "==> Fetching AKS credentials"
az aks get-credentials \
  --resource-group "${AKS_RESOURCE_GROUP}" \
  --name "${AKS_CLUSTER_NAME}" \
  --overwrite-existing

echo "==> Deploying with Helm (release=${RELEASE}, namespace=${NAMESPACE})"
helm upgrade --install "${RELEASE}" helm/azure-aks-gitops-cicd \
  --namespace "${NAMESPACE}" \
  --create-namespace \
  --set image.repository="${ACR_LOGIN_SERVER}/${IMAGE_NAME}" \
  --set image.tag="${IMAGE_TAG}" \
  --set config.gitSha="${IMAGE_TAG}" \
  --atomic \
  --timeout 5m

echo "==> Verifying rollout"
kubectl rollout status "deployment/${RELEASE}" \
  --namespace "${NAMESPACE}" --timeout=180s

echo "Deploy complete: ${IMAGE}"
