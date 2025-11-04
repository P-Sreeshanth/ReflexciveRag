# Reflexive RAG Platform - Deployment Guide

## Prerequisites

Before deploying the platform, ensure you have:

- **Cloud Account**: AWS, GCP, or Azure account with admin access
- **Tools Installed**:
  - Terraform >= 1.6.0
  - kubectl >= 1.28.0
  - Helm >= 3.12.0
  - AWS CLI (for AWS deployments)
- **Permissions**: Ability to create VPCs, EKS clusters, and IAM roles
- **Domain**: A domain for ingress (optional but recommended)

## Deployment Steps

### 1. Clone Repository

```bash
git clone https://github.com/your-org/reflexive-rag-platform.git
cd reflexive-rag-platform
```

### 2. Configure Backend Storage

Create an S3 bucket for Terraform state:

```bash
aws s3api create-bucket \
  --bucket reflexive-rag-terraform-state \
  --region us-west-2 \
  --create-bucket-configuration LocationConstraint=us-west-2

aws s3api put-bucket-versioning \
  --bucket reflexive-rag-terraform-state \
  --versioning-configuration Status=Enabled

aws dynamodb create-table \
  --table-name reflexive-rag-terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-west-2
```

### 3. Configure Infrastructure

```bash
cd infrastructure/terraform/environments/dev

# Copy example files
cp terraform.tfvars.example terraform.tfvars
cp backend.hcl.example backend.hcl

# Edit terraform.tfvars with your configuration
# Update:
#   - aws_region
#   - allowed_cidr_blocks (your IP for security)
#   - node group sizes based on your needs
```

### 4. Deploy Infrastructure

```bash
# Initialize Terraform
terraform init -backend-config=backend.hcl

# Review the plan
terraform plan

# Apply the configuration
terraform apply
```

This will provision:
- VPC with public/private subnets
- EKS cluster with GPU support
- Node groups (CPU, GPU, Memory)
- IAM roles and policies
- VPC endpoints

**⏱️ Expected time**: 15-20 minutes

### 5. Configure kubectl

```bash
# Update kubeconfig
aws eks update-kubeconfig \
  --region us-west-2 \
  --name reflexive-rag-dev

# Verify connection
kubectl get nodes
```

You should see nodes with labels:
- `workload-type=cpu`
- `workload-type=gpu`
- `workload-type=memory`

### 6. Install Core Services

```bash
cd ../../../../kubernetes/scripts
chmod +x install-core-services.sh
./install-core-services.sh
```

This script installs:
- ArgoCD (GitOps controller)
- Prometheus Operator CRDs
- NVIDIA GPU Operator
- cert-manager
- AWS Load Balancer Controller

**⏱️ Expected time**: 10-15 minutes

### 7. Access ArgoCD

```bash
# Port forward to ArgoCD
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d; echo
```

Visit: https://localhost:8080
- Username: `admin`
- Password: (from command above)

### 8. Deploy Applications via ArgoCD

All applications are defined in `kubernetes/argocd/apps/` and will auto-sync:

```bash
# Check application status
kubectl get applications -n argocd

# Applications deployed:
# - ray-cluster (model serving)
# - monitoring-stack (Prometheus)
# - grafana (dashboards)
# - loki (log aggregation)
# - jaeger (distributed tracing)
# - mlflow (experiment tracking)
# - kubeflow-pipelines (ML workflows)
```

### 9. Verify Deployments

```bash
# Check all pods
kubectl get pods --all-namespaces

# Check specific namespaces
kubectl get pods -n model-serving
kubectl get pods -n monitoring
kubectl get pods -n mlops

# Check GPU availability
kubectl get nodes -o json | jq '.items[] | {name: .metadata.name, gpu: .status.capacity."nvidia.com/gpu"}'
```

### 10. Access Dashboards

#### Grafana
```bash
kubectl port-forward svc/grafana -n monitoring 3000:80
```
Visit: http://localhost:3000

#### MLflow
```bash
kubectl port-forward svc/mlflow -n mlops 5000:5000
```
Visit: http://localhost:5000

#### Jaeger
```bash
kubectl port-forward svc/jaeger-query -n monitoring 16686:16686
```
Visit: http://localhost:16686

#### Ray Dashboard
```bash
kubectl port-forward svc/ray-cluster-head -n model-serving 8265:8265
```
Visit: http://localhost:8265

## Configuration for Production

### 1. Update Ingress Domains

Edit `kubernetes/charts/*/values.yaml` and update:
```yaml
ingress:
  hosts:
    - host: your-domain.com  # Change this
```

### 2. Configure TLS Certificates

```bash
# Create ClusterIssuer for Let's Encrypt
kubectl apply -f - <<EOF
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: your-email@example.com  # Change this
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
    - http01:
        ingress:
          class: nginx
EOF
```

### 3. Configure Vault for Secrets

```bash
# Install Vault
helm repo add hashicorp https://helm.releases.hashicorp.com
helm install vault hashicorp/vault -n vault --create-namespace

# Initialize and unseal Vault
kubectl exec -n vault vault-0 -- vault operator init
kubectl exec -n vault vault-0 -- vault operator unseal <key-1>
kubectl exec -n vault vault-0 -- vault operator unseal <key-2>
kubectl exec -n vault vault-0 -- vault operator unseal <key-3>
```

### 4. Set Up Monitoring Alerts

Configure AlertManager:
```bash
kubectl apply -f observability/prometheus/alertmanager-config.yaml
```

## Scaling Considerations

### Horizontal Scaling

Node groups auto-scale based on:
- CPU utilization > 70%
- GPU utilization > 80%
- Memory utilization > 85%

### Vertical Scaling

For larger models, increase node instance types:
```terraform
# In terraform.tfvars
gpu_node_instance_types = ["g4dn.12xlarge"]  # 4x T4 GPUs
```

### Cost Optimization

1. **Use Spot Instances for Training**:
```terraform
capacity_type = "SPOT"
```

2. **Enable Cluster Autoscaler**:
```bash
kubectl apply -f kubernetes/manifests/autoscaling/cluster-autoscaler.yaml
```

3. **Set Resource Requests/Limits**:
Ensure all pods have proper resource requests to avoid over-provisioning.

## Troubleshooting

### Pods Not Scheduling

```bash
# Check node capacity
kubectl describe nodes

# Check pod events
kubectl describe pod <pod-name> -n <namespace>
```

### GPU Not Available

```bash
# Check NVIDIA device plugin
kubectl get pods -n gpu-operator

# Check GPU resources
kubectl get nodes -o yaml | grep nvidia
```

### ArgoCD Sync Issues

```bash
# Check application status
kubectl describe application <app-name> -n argocd

# Manual sync
argocd app sync <app-name>
```

### Network Connectivity Issues

```bash
# Check network policies
kubectl get networkpolicies --all-namespaces

# Test pod-to-pod connectivity
kubectl run test-pod --image=busybox -it --rm -- /bin/sh
```

## Backup and Recovery

### Backup Terraform State

```bash
# State is automatically backed up to S3 with versioning enabled
aws s3 ls s3://reflexive-rag-terraform-state/
```

### Backup Kubernetes Resources

```bash
# Install Velero for cluster backups
helm repo add vmware-tanzu https://vmware-tanzu.github.io/helm-charts
helm install velero vmware-tanzu/velero \
  --namespace velero \
  --create-namespace \
  --set configuration.provider=aws \
  --set configuration.backupStorageLocation.bucket=reflexive-rag-backups
```

### Disaster Recovery

1. **Recreate infrastructure**: `terraform apply`
2. **Restore from backup**: `velero restore create --from-backup <backup-name>`
3. **Verify services**: Check all pods and services are running

## Monitoring Deployment Health

```bash
# Overall cluster health
kubectl get componentstatuses

# Resource utilization
kubectl top nodes
kubectl top pods --all-namespaces

# Check ArgoCD sync status
kubectl get applications -n argocd
```

## Next Steps

- [Operations Manual](OPERATIONS.md)
- [Model Deployment Guide](MODEL_DEPLOYMENT.md)
- [Monitoring and Alerting](MONITORING.md)
- [Security Best Practices](SECURITY.md)

## Support

- 📧 Email: support@reflexive-rag.io
- 💬 Slack: [Join our community](https://slack.reflexive-rag.io)
- 📖 Docs: [Full Documentation](https://docs.reflexive-rag.io)
