# Reflexive RAG Platform - Quick Start Guide

This guide will help you get the Reflexive RAG Platform up and running in under 30 minutes.

## Prerequisites Checklist

Before starting, ensure you have:

- [ ] AWS Account with admin access
- [ ] AWS CLI configured (`aws configure`)
- [ ] kubectl installed (`kubectl version`)
- [ ] Terraform installed (`terraform version`)
- [ ] Helm installed (`helm version`)
- [ ] Docker installed (optional, for local testing)
- [ ] Git configured
- [ ] Domain name (optional, for production)

## Step-by-Step Setup

### 1. Clone and Configure (5 minutes)

```bash
# Clone repository
git clone https://github.com/your-org/reflexive-rag-platform.git
cd reflexive-rag-platform

# Configure AWS credentials
aws configure

# Create S3 bucket for Terraform state
aws s3api create-bucket \
  --bucket reflexive-rag-terraform-state-$(aws sts get-caller-identity --query Account --output text) \
  --region us-west-2 \
  --create-bucket-configuration LocationConstraint=us-west-2

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket reflexive-rag-terraform-state-$(aws sts get-caller-identity --query Account --output text) \
  --versioning-configuration Status=Enabled

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name reflexive-rag-terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-west-2
```

### 2. Configure Environment (3 minutes)

```bash
cd infrastructure/terraform/environments/dev

# Copy configuration templates
cp terraform.tfvars.example terraform.tfvars
cp backend.hcl.example backend.hcl

# Edit terraform.tfvars
# Update:
#   - aws_region (your preferred region)
#   - project_name (leave as default or customize)
#   - allowed_cidr_blocks (add your IP: "YOUR_IP/32")

# Edit backend.hcl
# Update bucket name to match what you created above
```

**Example terraform.tfvars for quick start:**
```hcl
aws_region = "us-west-2"
environment = "dev"
project_name = "reflexive-rag"

# Minimal setup for testing
cpu_node_desired_size = 2
gpu_node_desired_size = 1
memory_node_desired_size = 1

# Add your IP for security
allowed_cidr_blocks = ["YOUR_IP/32"]
```

### 3. Deploy Infrastructure (15-20 minutes)

```bash
# Initialize Terraform
terraform init -backend-config=backend.hcl

# Preview changes
terraform plan

# Deploy (this takes 15-20 minutes)
terraform apply -auto-approve

# Get cluster access
aws eks update-kubeconfig \
  --region us-west-2 \
  --name reflexive-rag-dev

# Verify cluster access
kubectl get nodes
```

### 4. Install Core Services (10 minutes)

```bash
cd ../../../../kubernetes/scripts

# Make script executable
chmod +x install-core-services.sh

# Run installation
./install-core-services.sh

# This installs:
# - ArgoCD
# - Prometheus Operator
# - NVIDIA GPU Operator
# - cert-manager
# - AWS Load Balancer Controller
```

### 5. Verify Installation (2 minutes)

```bash
# Check all namespaces
kubectl get pods --all-namespaces

# Check ArgoCD applications
kubectl get applications -n argocd

# Check GPU availability
kubectl get nodes -o json | jq '.items[] | {name: .metadata.name, gpu: .status.capacity."nvidia.com/gpu"}'

# Check services
kubectl get svc --all-namespaces
```

## Access Dashboards

### ArgoCD UI

```bash
# Port forward
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d; echo
```
Visit: https://localhost:8080
- Username: `admin`
- Password: (from command above)

### Grafana

```bash
kubectl port-forward svc/grafana -n monitoring 3000:80
```
Visit: http://localhost:3000
- Username: `admin`
- Password: `changeme` (or check values.yaml)

### Ray Dashboard

```bash
kubectl port-forward svc/ray-cluster-head -n model-serving 8265:8265
```
Visit: http://localhost:8265

### MLflow

```bash
kubectl port-forward svc/mlflow -n mlops 5000:5000
```
Visit: http://localhost:5000

## Quick Test

### Test Model Serving Endpoint

```bash
# Port forward to Ray service
kubectl port-forward svc/ray-cluster-head -n model-serving 8000:8000

# Test embedding generation
curl -X POST http://localhost:8000/embedding-service \
  -H "Content-Type: application/json" \
  -d '{
    "texts": ["Hello world", "Machine learning is awesome"]
  }'

# Test RAG endpoint
curl -X POST http://localhost:8000/rag-service \
  -H "Content-Type: application/json" \
  -d '{
    "query": "What is machine learning?",
    "max_tokens": 100
  }'
```

## Troubleshooting

### Pods Not Starting

```bash
# Check pod status
kubectl describe pod <pod-name> -n <namespace>

# Check logs
kubectl logs <pod-name> -n <namespace>

# Check events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'
```

### GPU Not Available

```bash
# Check GPU operator
kubectl get pods -n gpu-operator

# Check device plugin
kubectl get pods -n gpu-operator -l app=nvidia-device-plugin-daemonset

# Describe node to see GPU resources
kubectl describe node <node-name> | grep -A 5 Allocatable
```

### ArgoCD Sync Issues

```bash
# Check application status
kubectl describe application <app-name> -n argocd

# Force sync
kubectl patch application <app-name> -n argocd \
  --type merge -p '{"operation":{"initiatedBy":{"username":"admin"},"sync":{"syncStrategy":{"hook":{}}}}}'
```

### Terraform Errors

```bash
# Check AWS credentials
aws sts get-caller-identity

# Destroy and recreate if needed
terraform destroy -auto-approve
terraform apply -auto-approve
```

## Next Steps

Once everything is running:

1. **Configure Monitoring Alerts**
   ```bash
   kubectl apply -f observability/prometheus/rules/
   ```

2. **Deploy Sample RAG Application**
   ```bash
   # Deploy sample documents to vector store
   python scripts/load_sample_data.py
   
   # Test RAG queries
   python scripts/test_rag_queries.py
   ```

3. **Set Up CI/CD**
   - Configure GitHub Actions secrets
   - Push code to trigger pipeline
   - Watch deployment in ArgoCD

4. **Configure Production Settings**
   - Update domain names in ingress
   - Configure TLS certificates
   - Set up backup policies
   - Configure Vault for secrets

## Cost Optimization Tips

For development/testing:

```hcl
# In terraform.tfvars
cpu_node_instance_types = ["t3.medium"]
cpu_node_min_size = 1
cpu_node_desired_size = 2

gpu_node_instance_types = ["g4dn.xlarge"]
gpu_node_min_size = 0  # Scale to zero when not in use
gpu_node_desired_size = 1

# Use spot instances for non-critical workloads
# capacity_type = "SPOT"  # In Terraform modules
```

**Estimated Costs (us-west-2):**
- Minimal setup (above): ~$200-300/month
- Production setup: ~$800-1200/month
- With heavy GPU usage: ~$2000+/month

## Cleanup

To tear down everything:

```bash
# Delete Kubernetes resources first
kubectl delete -f kubernetes/argocd/apps/
kubectl delete namespace model-serving monitoring mlops argocd

# Destroy infrastructure
cd infrastructure/terraform/environments/dev
terraform destroy -auto-approve

# Clean up S3 and DynamoDB
aws s3 rb s3://reflexive-rag-terraform-state-$(aws sts get-caller-identity --query Account --output text) --force
aws dynamodb delete-table --table-name reflexive-rag-terraform-locks
```

## Getting Help

- 📖 [Full Documentation](../docs/ARCHITECTURE.md)
- 💬 [Slack Community](https://slack.reflexive-rag.io)
- 🐛 [GitHub Issues](https://github.com/your-org/reflexive-rag-platform/issues)
- 📧 [Email Support](mailto:support@reflexive-rag.io)

## What's Next?

- [Deployment Guide](../docs/DEPLOYMENT.md) - Production deployment
- [Operations Manual](../docs/OPERATIONS.md) - Day 2 operations
- [Model Deployment](../docs/MODEL_DEPLOYMENT.md) - Deploy your models
- [API Reference](../docs/API.md) - Integration guide
