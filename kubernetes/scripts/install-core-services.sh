#!/bin/bash
set -e

echo "🚀 Installing Reflexive RAG Platform Core Services"

# Check prerequisites
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl is required but not installed."; exit 1; }
command -v helm >/dev/null 2>&1 || { echo "❌ helm is required but not installed."; exit 1; }

# Get cluster context
CURRENT_CONTEXT=$(kubectl config current-context)
echo "📍 Current cluster context: $CURRENT_CONTEXT"
read -p "Continue with this cluster? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "❌ Installation cancelled"
    exit 1
fi

# Create namespaces
echo "📦 Creating namespaces..."
kubectl apply -f ../manifests/namespaces/

# Install ArgoCD
echo "🔄 Installing ArgoCD..."
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for ArgoCD to be ready
echo "⏳ Waiting for ArgoCD to be ready..."
kubectl wait --for=condition=available --timeout=300s deployment/argocd-server -n argocd

# Install ArgoCD CLI (optional)
echo "🔧 ArgoCD is installed. To access the UI:"
echo "   kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "   Username: admin"
echo "   Password: $(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)"

# Install Prometheus Operator CRDs
echo "📊 Installing Prometheus Operator CRDs..."
kubectl apply -f https://raw.githubusercontent.com/prometheus-operator/prometheus-operator/v0.68.0/example/prometheus-operator-crd/monitoring.coreos.com_servicemonitors.yaml
kubectl apply -f https://raw.githubusercontent.com/prometheus-operator/prometheus-operator/v0.68.0/example/prometheus-operator-crd/monitoring.coreos.com_prometheusrules.yaml
kubectl apply -f https://raw.githubusercontent.com/prometheus-operator/prometheus-operator/v0.68.0/example/prometheus-operator-crd/monitoring.coreos.com_podmonitors.yaml

# Add Helm repositories
echo "📚 Adding Helm repositories..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add jaegertracing https://jaegertracing.github.io/helm-charts
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo add nvidia https://nvidia.github.io/k8s-device-plugin
helm repo update

# Install NVIDIA GPU Operator
echo "🎮 Installing NVIDIA GPU Operator..."
kubectl create namespace gpu-operator --dry-run=client -o yaml | kubectl apply -f -
helm install --wait --generate-name \
    -n gpu-operator \
    nvidia/gpu-operator \
    --set driver.enabled=false

# Install cert-manager (for TLS certificates)
echo "🔐 Installing cert-manager..."
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml
kubectl wait --for=condition=available --timeout=300s deployment/cert-manager -n cert-manager

# Install AWS Load Balancer Controller
echo "🌐 Installing AWS Load Balancer Controller..."
helm repo add eks https://aws.github.io/eks-charts
helm repo update
kubectl apply -k "github.com/aws/eks-charts/stable/aws-load-balancer-controller/crds?ref=master"
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=$(kubectl config view --minify -o jsonpath='{.clusters[0].name}') \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller || true

# Apply ArgoCD Applications
echo "🔄 Deploying ArgoCD Applications..."
kubectl apply -f ../argocd/apps/

echo "✅ Core services installation complete!"
echo ""
echo "📋 Next steps:"
echo "   1. Access ArgoCD UI: kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "   2. Check application status: kubectl get applications -n argocd"
echo "   3. Monitor deployments: kubectl get pods --all-namespaces"
echo ""
echo "📖 Full documentation: https://docs.reflexive-rag.io"
