# Project Structure

```
reflexive-rag-platform/
├── .github/                          # GitHub configurations
│   └── workflows/                    # CI/CD pipelines
│       └── ci-cd.yml                # Main pipeline
│
├── infrastructure/                   # Infrastructure as Code
│   ├── terraform/                   # Terraform modules
│   │   ├── modules/                # Reusable modules
│   │   │   ├── vpc/               # VPC networking
│   │   │   ├── eks/               # EKS cluster
│   │   │   ├── core-addons/       # K8s addons
│   │   │   ├── mlops/             # MLOps infrastructure
│   │   │   └── storage/           # Persistent storage
│   │   └── environments/          # Environment configs
│   │       ├── dev/              # Development
│   │       ├── staging/          # Staging
│   │       └── prod/             # Production
│   └── ansible/                    # Configuration management
│
├── kubernetes/                       # Kubernetes configurations
│   ├── manifests/                  # Raw K8s manifests
│   │   ├── namespaces/           # Namespace definitions
│   │   ├── rbac/                 # RBAC policies
│   │   └── network-policies/     # Network policies
│   ├── charts/                     # Helm charts
│   │   ├── ray-cluster/          # Ray serving
│   │   ├── vector-store/         # Qdrant/Milvus
│   │   └── mcp-pipeline/         # MCP orchestration
│   ├── argocd/                     # ArgoCD applications
│   │   ├── apps/                 # Application definitions
│   │   └── projects/             # ArgoCD projects
│   └── scripts/                    # Deployment scripts
│       └── install-core-services.sh
│
├── services/                         # Application services
│   ├── model-serving/              # Ray Serve models
│   │   ├── rag_service.py        # RAG inference
│   │   ├── Dockerfile            # Container image
│   │   └── requirements.txt      # Python deps
│   ├── mcp-pipeline/               # MCP orchestration
│   │   ├── orchestrator.py       # Main orchestrator
│   │   └── drift_detector.py     # Drift detection
│   └── api-gateway/                # API gateway
│       ├── main.py               # FastAPI app
│       └── routers/              # API routes
│
├── ml-ops/                           # ML Operations
│   ├── kubeflow/                   # Kubeflow pipelines
│   │   ├── pipelines/            # Pipeline definitions
│   │   │   └── rag_training_pipeline.py
│   │   └── components/           # Reusable components
│   ├── mlflow/                     # MLflow tracking
│   │   ├── tracking/            # Experiment tracking
│   │   └── registry/            # Model registry
│   └── training/                   # Training scripts
│       ├── train_embeddings.py
│       └── train_llm.py
│
├── observability/                    # Monitoring & Logging
│   ├── prometheus/                 # Prometheus configs
│   │   ├── prometheus.yml        # Main config
│   │   └── rules/               # Alert rules
│   │       └── alerts.yml
│   ├── grafana/                    # Grafana dashboards
│   │   ├── dashboards/          # JSON dashboards
│   │   │   └── rag-serving.json
│   │   └── provisioning/        # Dashboard configs
│   ├── loki/                       # Loki log aggregation
│   │   └── loki-config.yaml
│   └── jaeger/                     # Jaeger tracing
│       └── jaeger-config.yaml
│
├── security/                         # Security configurations
│   ├── vault/                      # HashiCorp Vault
│   │   ├── policies/            # Vault policies
│   │   └── config/              # Vault config
│   └── policies/                   # RBAC policies
│       ├── pod-security-policies.yaml
│       └── network-policies.yaml
│
├── ci-cd/                            # CI/CD configurations
│   ├── github-actions/             # GitHub Actions
│   └── gitlab-ci/                  # GitLab CI (alternative)
│
├── docs/                             # Documentation
│   ├── ARCHITECTURE.md             # System architecture
│   ├── DEPLOYMENT.md               # Deployment guide
│   ├── QUICKSTART.md               # Quick start guide
│   ├── OPERATIONS.md               # Operations manual
│   ├── MODEL_DEPLOYMENT.md         # Model deployment
│   ├── API.md                      # API reference
│   └── SECURITY.md                 # Security guide
│
├── scripts/                          # Utility scripts
│   ├── setup/                      # Setup scripts
│   ├── monitoring/                 # Monitoring scripts
│   └── backup/                     # Backup scripts
│
├── tests/                            # Test suites
│   ├── unit/                       # Unit tests
│   ├── integration/                # Integration tests
│   └── e2e/                        # End-to-end tests
│
├── .gitignore                        # Git ignore rules
├── LICENSE                           # MIT License
├── README.md                         # Main README
├── CONTRIBUTING.md                   # Contribution guide
└── CHANGELOG.md                      # Version changelog
```

## Key Directories Explained

### Infrastructure (`infrastructure/`)
Contains all Infrastructure as Code (IaC) for provisioning cloud resources, Kubernetes clusters, and related infrastructure.

### Kubernetes (`kubernetes/`)
Kubernetes manifests, Helm charts, and ArgoCD configurations for deploying applications.

### Services (`services/`)
Application code for various microservices including model serving, MCP pipeline, and API gateway.

### ML-Ops (`ml-ops/`)
Machine learning operations including Kubeflow pipelines, MLflow tracking, and training scripts.

### Observability (`observability/`)
Monitoring, logging, and tracing configurations for Prometheus, Grafana, Loki, and Jaeger.

### Security (`security/`)
Security-related configurations including Vault policies and Kubernetes security policies.

### Docs (`docs/`)
Comprehensive documentation covering architecture, deployment, operations, and API reference.

## File Naming Conventions

- **Terraform**: `main.tf`, `variables.tf`, `outputs.tf`
- **Kubernetes**: `<resource>-<name>.yaml`
- **Python**: `snake_case.py`
- **Documentation**: `UPPERCASE.md`
- **Scripts**: `kebab-case.sh`

## Technology Stack by Directory

| Directory | Technologies |
|-----------|-------------|
| infrastructure/ | Terraform, AWS/GCP/Azure |
| kubernetes/ | Kubernetes, Helm, ArgoCD |
| services/ | Python, Ray, FastAPI |
| ml-ops/ | Kubeflow, MLflow, PyTorch |
| observability/ | Prometheus, Grafana, Jaeger |
| security/ | Vault, cert-manager |
