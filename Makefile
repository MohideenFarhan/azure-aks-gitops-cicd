IMAGE ?= azure-aks-gitops-cicd:local
NAMESPACE ?= production
RELEASE ?= azure-aks-gitops-cicd
CHART := helm/azure-aks-gitops-cicd

.PHONY: help install test lint run build compose-up compose-down \
	helm-lint helm-template tf-fmt tf-init tf-plan tf-apply tf-destroy \
	deploy smoke clean

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-16s %s\n", $$1, $$2}'

install: ## Install Python dev dependencies
	pip install -r requirements-dev.txt

test: ## Run unit tests
	pytest -q

lint: ## Lint Python code
	ruff check app tests

run: ## Run the API locally with uvicorn
	uvicorn app.main:app --reload --port 8000

build: ## Build the Docker image
	docker build -t $(IMAGE) .

compose-up: ## Start the API with docker compose
	docker compose up --build -d

compose-down: ## Stop docker compose
	docker compose down

helm-lint: ## Lint and render the Helm chart
	helm lint $(CHART)
	helm template $(RELEASE) $(CHART) > /dev/null

tf-fmt: ## Check Terraform formatting
	terraform fmt -check -recursive terraform

tf-init: ## Initialise Terraform
	terraform -chdir=terraform init

tf-plan: ## Plan Azure infrastructure
	terraform -chdir=terraform plan

tf-apply: ## Apply Azure infrastructure (creates billable resources)
	terraform -chdir=terraform apply

tf-destroy: ## Destroy Azure infrastructure
	terraform -chdir=terraform destroy

deploy: ## Deploy to AKS with Helm (see scripts/deploy.sh)
	./scripts/deploy.sh

smoke: ## Smoke-test a running instance (BASE_URL=http://...)
	./scripts/smoke-test.sh

clean: ## Remove Python caches
	find . -type d -name __pycache__ -prune -exec rm -rf {} +
	rm -rf .pytest_cache .ruff_cache
