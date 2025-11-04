# Reflexive RAG Platform - Makefile

.PHONY: help init deploy destroy test clean validate format

# Variables
ENV ?= dev
REGION ?= us-west-2
CLUSTER_NAME = reflexive-rag-$(ENV)

# Default target
help:
	@echo "Reflexive RAG Platform - Make targets"
	@echo ""
	@echo "Infrastructure:"
	@echo "  make init              - Initialize Terraform backend"
	@echo "  make plan              - Preview infrastructure changes"
	@echo "  make deploy            - Deploy complete platform"
	@echo "  make destroy           - Destroy all infrastructure"
	@echo ""
	@echo "Kubernetes:"
	@echo "  make k8s-install       - Install core Kubernetes services"
	@echo "  make k8s-status        - Check cluster status"
	@echo "  make k8s-logs          - View pod logs"
	@echo ""
	@echo "Development:"
	@echo "  make test              - Run all tests"
	@echo "  make lint              - Run linters"
	@echo "  make format            - Format code"
	@echo "  make validate          - Validate configurations"
	@echo ""
	@echo "Monitoring:"
	@echo "  make dashboard         - Port-forward to dashboards"
	@echo "  make logs              - Tail application logs"
	@echo ""
	@echo "Variables:"
	@echo "  ENV=$(ENV)             - Environment (dev/staging/prod)"
	@echo "  REGION=$(REGION)       - AWS region"

##@ Infrastructure

init: ## Initialize Terraform
	@echo "🔧 Initializing Terraform..."
	cd infrastructure/terraform/environments/$(ENV) && \
	terraform init -backend-config=backend.hcl

plan: init ## Plan infrastructure changes
	@echo "📋 Planning infrastructure changes..."
	cd infrastructure/terraform/environments/$(ENV) && \
	terraform plan

deploy: plan ## Deploy infrastructure and services
	@echo "🚀 Deploying infrastructure..."
	cd infrastructure/terraform/environments/$(ENV) && \
	terraform apply -auto-approve
	@echo "⏳ Waiting for cluster to be ready..."
	sleep 30
	@echo "🔧 Configuring kubectl..."
	aws eks update-kubeconfig --region $(REGION) --name $(CLUSTER_NAME)
	@echo "📦 Installing core services..."
	bash kubernetes/scripts/install-core-services.sh
	@echo "✅ Deployment complete!"

destroy: ## Destroy all infrastructure
	@echo "⚠️  WARNING: This will destroy all resources!"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		cd infrastructure/terraform/environments/$(ENV) && \
		terraform destroy -auto-approve; \
	fi

##@ Kubernetes

k8s-install: ## Install Kubernetes services
	@echo "📦 Installing Kubernetes services..."
	bash kubernetes/scripts/install-core-services.sh

k8s-status: ## Check cluster status
	@echo "📊 Cluster Status:"
	@kubectl cluster-info
	@echo ""
	@echo "📦 Nodes:"
	@kubectl get nodes
	@echo ""
	@echo "🚀 Pods by Namespace:"
	@kubectl get pods --all-namespaces

k8s-logs: ## View logs from all pods
	@kubectl logs -f -l app=ray-cluster -n model-serving --tail=100

##@ Development

test: ## Run all tests
	@echo "🧪 Running tests..."
	pytest tests/ -v --cov

lint: ## Run linters
	@echo "🔍 Running linters..."
	flake8 services/
	black --check services/
	mypy services/

format: ## Format code
	@echo "✨ Formatting code..."
	black services/
	terraform fmt -recursive infrastructure/terraform/

validate: format ## Validate all configurations
	@echo "✅ Validating configurations..."
	cd infrastructure/terraform/environments/$(ENV) && \
	terraform validate
	helm lint kubernetes/charts/ray-cluster/
	yamllint kubernetes/manifests/

##@ Monitoring

dashboard: ## Port-forward to monitoring dashboards
	@echo "🔗 Port-forwarding to dashboards..."
	@echo "ArgoCD:  https://localhost:8080"
	@echo "Grafana: http://localhost:3000"
	@echo "Ray:     http://localhost:8265"
	@echo "MLflow:  http://localhost:5000"
	@echo ""
	@kubectl port-forward svc/argocd-server -n argocd 8080:443 & \
	kubectl port-forward svc/grafana -n monitoring 3000:80 & \
	kubectl port-forward svc/ray-cluster-head -n model-serving 8265:8265 & \
	kubectl port-forward svc/mlflow -n mlops 5000:5000 & \
	wait

logs: ## Tail logs from key services
	@echo "📜 Tailing logs..."
	stern -n model-serving ray

##@ Docker

docker-build: ## Build all Docker images
	@echo "🐳 Building Docker images..."
	docker build -t reflexive-rag/model-serving:latest services/model-serving/
	docker build -t reflexive-rag/mcp-pipeline:latest services/mcp-pipeline/

docker-push: docker-build ## Push Docker images
	@echo "📤 Pushing Docker images..."
	docker push reflexive-rag/model-serving:latest
	docker push reflexive-rag/mcp-pipeline:latest

##@ Utilities

clean: ## Clean temporary files
	@echo "🧹 Cleaning temporary files..."
	find . -type f -name "*.pyc" -delete
	find . -type d -name "__pycache__" -delete
	find . -type d -name ".pytest_cache" -delete
	find . -type f -name ".terraform.lock.hcl" -delete
	rm -rf .terraform/

get-password: ## Get dashboard passwords
	@echo "🔑 Dashboard Passwords:"
	@echo ""
	@echo "ArgoCD Admin:"
	@kubectl -n argocd get secret argocd-initial-admin-secret \
		-o jsonpath="{.data.password}" | base64 -d; echo
	@echo ""
	@echo "Grafana Admin:"
	@kubectl -n monitoring get secret grafana \
		-o jsonpath="{.data.admin-password}" | base64 -d; echo

update-kubeconfig: ## Update kubeconfig for cluster access
	@echo "🔧 Updating kubeconfig..."
	aws eks update-kubeconfig --region $(REGION) --name $(CLUSTER_NAME)

##@ CI/CD

ci-lint: ## CI: Run linting
	flake8 services/ --count --statistics
	black --check services/
	terraform fmt -check -recursive infrastructure/terraform/

ci-test: ## CI: Run tests
	pytest tests/ -v --cov --cov-report=xml

ci-security: ## CI: Run security scans
	trivy fs --security-checks vuln,config .

##@ Backup & Recovery

backup: ## Backup cluster state
	@echo "💾 Creating backup..."
	@mkdir -p backups/$(shell date +%Y%m%d)
	kubectl get all --all-namespaces -o yaml > backups/$(shell date +%Y%m%d)/cluster-state.yaml
	cd infrastructure/terraform/environments/$(ENV) && \
		terraform state pull > ../../../../backups/$(shell date +%Y%m%d)/terraform.tfstate

restore: ## Restore from backup
	@echo "⚠️  This will restore cluster state from latest backup"
	@read -p "Continue? [y/N] " -n 1 -r; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		LATEST=$$(ls -t backups/ | head -1); \
		kubectl apply -f backups/$$LATEST/cluster-state.yaml; \
	fi

##@ Quick Actions

quick-deploy: ## Quick deploy for development
	@echo "⚡ Quick deploy..."
	make ENV=dev deploy

quick-test: ## Quick test without coverage
	@echo "⚡ Quick test..."
	pytest tests/ -v --tb=short

quick-status: ## Quick status check
	@echo "⚡ Quick status..."
	@echo "Nodes:"
	@kubectl get nodes -o wide
	@echo ""
	@echo "Applications:"
	@kubectl get applications -n argocd
	@echo ""
	@echo "Pods:"
	@kubectl get pods -n model-serving -n monitoring -n mlops

##@ Documentation

docs: ## Open documentation
	@echo "📖 Opening documentation..."
	@if command -v open > /dev/null; then \
		open docs/QUICKSTART.md; \
	elif command -v xdg-open > /dev/null; then \
		xdg-open docs/QUICKSTART.md; \
	else \
		echo "Please open docs/QUICKSTART.md manually"; \
	fi

.DEFAULT_GOAL := help
