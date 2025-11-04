#!/bin/bash

# Reflexive RAG Platform - Setup Verification Script
# This script verifies that all components are properly installed and running

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
PASSED=0
FAILED=0
WARNINGS=0

# Functions
print_header() {
    echo -e "\n${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}\n"
}

check_pass() {
    echo -e "${GREEN}✓${NC} $1"
    ((PASSED++))
}

check_fail() {
    echo -e "${RED}✗${NC} $1"
    ((FAILED++))
}

check_warn() {
    echo -e "${YELLOW}⚠${NC} $1"
    ((WARNINGS++))
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

print_header "Reflexive RAG Platform - Setup Verification"

# 1. Check Prerequisites
print_header "1. Checking Prerequisites"

if command_exists kubectl; then
    KUBECTL_VERSION=$(kubectl version --client --short 2>/dev/null | grep -o 'v[0-9]\+\.[0-9]\+\.[0-9]\+')
    check_pass "kubectl installed ($KUBECTL_VERSION)"
else
    check_fail "kubectl not found"
fi

if command_exists terraform; then
    TERRAFORM_VERSION=$(terraform version | head -n1 | awk '{print $2}')
    check_pass "terraform installed ($TERRAFORM_VERSION)"
else
    check_fail "terraform not found"
fi

if command_exists helm; then
    HELM_VERSION=$(helm version --short 2>/dev/null | grep -o 'v[0-9]\+\.[0-9]\+\.[0-9]\+')
    check_pass "helm installed ($HELM_VERSION)"
else
    check_fail "helm not found"
fi

if command_exists aws; then
    AWS_VERSION=$(aws --version 2>&1 | awk '{print $1}')
    check_pass "AWS CLI installed ($AWS_VERSION)"
else
    check_warn "AWS CLI not found (needed for AWS deployments)"
fi

# 2. Check Cluster Connectivity
print_header "2. Checking Cluster Connectivity"

if kubectl cluster-info >/dev/null 2>&1; then
    check_pass "Cluster is reachable"
    
    CLUSTER_VERSION=$(kubectl version --short 2>/dev/null | grep 'Server Version' | awk '{print $3}')
    check_pass "Cluster version: $CLUSTER_VERSION"
else
    check_fail "Cannot connect to cluster"
    exit 1
fi

# 3. Check Nodes
print_header "3. Checking Cluster Nodes"

TOTAL_NODES=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)
READY_NODES=$(kubectl get nodes --no-headers 2>/dev/null | grep -c " Ready ")

if [ "$TOTAL_NODES" -gt 0 ]; then
    check_pass "Total nodes: $TOTAL_NODES"
    check_pass "Ready nodes: $READY_NODES"
    
    # Check for GPU nodes
    GPU_NODES=$(kubectl get nodes -o json 2>/dev/null | jq -r '.items[] | select(.status.capacity."nvidia.com/gpu" != null) | .metadata.name' | wc -l)
    if [ "$GPU_NODES" -gt 0 ]; then
        check_pass "GPU nodes available: $GPU_NODES"
    else
        check_warn "No GPU nodes found (required for model serving)"
    fi
else
    check_fail "No nodes found in cluster"
fi

# 4. Check Namespaces
print_header "4. Checking Namespaces"

EXPECTED_NAMESPACES=("argocd" "model-serving" "monitoring" "mlops" "vector-store" "mcp-pipeline")

for ns in "${EXPECTED_NAMESPACES[@]}"; do
    if kubectl get namespace "$ns" >/dev/null 2>&1; then
        check_pass "Namespace exists: $ns"
    else
        check_warn "Namespace missing: $ns"
    fi
done

# 5. Check Core Services
print_header "5. Checking Core Services"

# ArgoCD
if kubectl get deployment argocd-server -n argocd >/dev/null 2>&1; then
    ARGOCD_READY=$(kubectl get deployment argocd-server -n argocd -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
    if [ "$ARGOCD_READY" -gt 0 ]; then
        check_pass "ArgoCD is running ($ARGOCD_READY replicas)"
    else
        check_fail "ArgoCD deployment exists but no ready replicas"
    fi
else
    check_warn "ArgoCD not deployed"
fi

# Prometheus
if kubectl get statefulset prometheus-kube-prometheus-prometheus -n monitoring >/dev/null 2>&1; then
    check_pass "Prometheus is deployed"
else
    check_warn "Prometheus not found in monitoring namespace"
fi

# Grafana
if kubectl get deployment grafana -n monitoring >/dev/null 2>&1; then
    check_pass "Grafana is deployed"
else
    check_warn "Grafana not found in monitoring namespace"
fi

# 6. Check Model Serving
print_header "6. Checking Model Serving Components"

# Ray Cluster
if kubectl get deployment -n model-serving 2>/dev/null | grep -q ray-cluster; then
    RAY_REPLICAS=$(kubectl get deployment -l component=head -n model-serving -o jsonpath='{.items[0].status.readyReplicas}' 2>/dev/null)
    if [ "$RAY_REPLICAS" -gt 0 ]; then
        check_pass "Ray head node is running"
    else
        check_warn "Ray head node deployment exists but not ready"
    fi
    
    WORKER_REPLICAS=$(kubectl get deployment -l component=worker -n model-serving -o jsonpath='{.items[0].status.readyReplicas}' 2>/dev/null)
    if [ "$WORKER_REPLICAS" -gt 0 ]; then
        check_pass "Ray worker nodes are running ($WORKER_REPLICAS replicas)"
    else
        check_warn "Ray worker nodes not ready"
    fi
else
    check_warn "Ray cluster not deployed"
fi

# 7. Check Storage
print_header "7. Checking Storage Configuration"

# Storage classes
STORAGE_CLASSES=$(kubectl get storageclass --no-headers 2>/dev/null | wc -l)
if [ "$STORAGE_CLASSES" -gt 0 ]; then
    check_pass "Storage classes available: $STORAGE_CLASSES"
else
    check_fail "No storage classes found"
fi

# PVCs
PVCS=$(kubectl get pvc --all-namespaces --no-headers 2>/dev/null | wc -l)
if [ "$PVCS" -gt 0 ]; then
    check_pass "Persistent volume claims: $PVCS"
    
    BOUND_PVCS=$(kubectl get pvc --all-namespaces --no-headers 2>/dev/null | grep -c "Bound")
    if [ "$BOUND_PVCS" -eq "$PVCS" ]; then
        check_pass "All PVCs are bound"
    else
        check_warn "Some PVCs are not bound: $((PVCS - BOUND_PVCS)) pending"
    fi
fi

# 8. Check Monitoring Stack
print_header "8. Checking Monitoring Stack"

# Prometheus targets
if kubectl get servicemonitor -A >/dev/null 2>&1; then
    SM_COUNT=$(kubectl get servicemonitor -A --no-headers 2>/dev/null | wc -l)
    check_pass "ServiceMonitors configured: $SM_COUNT"
else
    check_warn "ServiceMonitors CRD not installed"
fi

# Pod metrics
if kubectl top nodes >/dev/null 2>&1; then
    check_pass "Metrics server is working"
else
    check_warn "Metrics server not responding"
fi

# 9. Check ArgoCD Applications
print_header "9. Checking ArgoCD Applications"

if kubectl get applications -n argocd >/dev/null 2>&1; then
    TOTAL_APPS=$(kubectl get applications -n argocd --no-headers 2>/dev/null | wc -l)
    SYNCED_APPS=$(kubectl get applications -n argocd -o json 2>/dev/null | jq -r '.items[] | select(.status.sync.status=="Synced") | .metadata.name' | wc -l)
    
    if [ "$TOTAL_APPS" -gt 0 ]; then
        check_pass "Total ArgoCD applications: $TOTAL_APPS"
        check_pass "Synced applications: $SYNCED_APPS"
        
        if [ "$SYNCED_APPS" -lt "$TOTAL_APPS" ]; then
            check_warn "$((TOTAL_APPS - SYNCED_APPS)) applications are out of sync"
        fi
    else
        check_warn "No ArgoCD applications found"
    fi
else
    check_warn "ArgoCD applications CRD not available"
fi

# 10. Check Network Policies
print_header "10. Checking Network Configuration"

NP_COUNT=$(kubectl get networkpolicy --all-namespaces --no-headers 2>/dev/null | wc -l)
if [ "$NP_COUNT" -gt 0 ]; then
    check_pass "Network policies configured: $NP_COUNT"
else
    check_warn "No network policies found"
fi

# 11. Check Security
print_header "11. Checking Security Configuration"

# Service accounts
SA_COUNT=$(kubectl get serviceaccount --all-namespaces --no-headers 2>/dev/null | wc -l)
check_pass "Service accounts: $SA_COUNT"

# RBAC
ROLE_COUNT=$(kubectl get role --all-namespaces --no-headers 2>/dev/null | wc -l)
ROLEBINDING_COUNT=$(kubectl get rolebinding --all-namespaces --no-headers 2>/dev/null | wc -l)
check_pass "Roles: $ROLE_COUNT, RoleBindings: $ROLEBINDING_COUNT"

# 12. Resource Usage
print_header "12. Checking Resource Usage"

if kubectl top nodes >/dev/null 2>&1; then
    echo "Node Resource Usage:"
    kubectl top nodes 2>/dev/null | head -n 5
    check_pass "Node metrics available"
    
    echo -e "\nPod Resource Usage (Top 5):"
    kubectl top pods --all-namespaces 2>/dev/null | head -n 6
    check_pass "Pod metrics available"
else
    check_warn "Resource metrics not available"
fi

# 13. Check Connectivity
print_header "13. Checking Service Connectivity"

# Test internal DNS
if kubectl run test-dns --image=busybox --rm -it --restart=Never -- nslookup kubernetes.default >/dev/null 2>&1; then
    check_pass "Internal DNS is working"
else
    check_warn "Internal DNS test failed"
fi

# Summary
print_header "Verification Summary"

TOTAL_CHECKS=$((PASSED + FAILED + WARNINGS))
echo -e "Total checks: $TOTAL_CHECKS"
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${RED}Failed: $FAILED${NC}"
echo -e "${YELLOW}Warnings: $WARNINGS${NC}"

echo ""
if [ "$FAILED" -eq 0 ]; then
    echo -e "${GREEN}✓ Setup verification completed successfully!${NC}"
    echo ""
    echo "Next steps:"
    echo "  1. Access ArgoCD: kubectl port-forward svc/argocd-server -n argocd 8080:443"
    echo "  2. Get ArgoCD password: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
    echo "  3. Access Grafana: kubectl port-forward svc/grafana -n monitoring 3000:80"
    echo "  4. Check documentation: docs/QUICKSTART.md"
    exit 0
else
    echo -e "${RED}✗ Setup verification found issues. Please review failed checks above.${NC}"
    exit 1
fi
