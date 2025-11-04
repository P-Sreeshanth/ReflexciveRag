locals {
  cluster_name = "${var.project_name}-${var.environment}"
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    },
    var.additional_tags
  )
}

# VPC Module
module "vpc" {
  source = "../../modules/vpc"

  project_name       = var.project_name
  environment        = var.environment
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones
  
  tags = local.common_tags
}

# EKS Cluster Module
module "eks" {
  source = "../../modules/eks"

  project_name    = var.project_name
  environment     = var.environment
  cluster_name    = local.cluster_name
  cluster_version = var.cluster_version

  vpc_id          = module.vpc.vpc_id
  private_subnets = module.vpc.private_subnets
  public_subnets  = module.vpc.public_subnets

  # Node Groups
  cpu_node_instance_types = var.cpu_node_instance_types
  cpu_node_desired_size   = var.cpu_node_desired_size
  cpu_node_min_size       = var.cpu_node_min_size
  cpu_node_max_size       = var.cpu_node_max_size

  gpu_node_instance_types = var.gpu_node_instance_types
  gpu_node_desired_size   = var.gpu_node_desired_size
  gpu_node_min_size       = var.gpu_node_min_size
  gpu_node_max_size       = var.gpu_node_max_size

  memory_node_instance_types = var.memory_node_instance_types
  memory_node_desired_size   = var.memory_node_desired_size
  memory_node_min_size       = var.memory_node_min_size
  memory_node_max_size       = var.memory_node_max_size

  allowed_cidr_blocks = var.allowed_cidr_blocks

  tags = local.common_tags
}

# Core Add-ons
module "core_addons" {
  source = "../../modules/core-addons"

  cluster_name     = module.eks.cluster_name
  cluster_endpoint = module.eks.cluster_endpoint
  oidc_provider_arn = module.eks.oidc_provider_arn

  enable_prometheus = var.enable_prometheus
  enable_grafana    = var.enable_grafana
  enable_loki       = var.enable_loki
  enable_jaeger     = var.enable_jaeger
  enable_vault      = var.enable_vault

  tags = local.common_tags
}

# MLOps Infrastructure
module "mlops" {
  source = "../../modules/mlops"

  cluster_name      = module.eks.cluster_name
  cluster_endpoint  = module.eks.cluster_endpoint
  oidc_provider_arn = module.eks.oidc_provider_arn

  enable_kubeflow = var.enable_kubeflow
  enable_mlflow   = var.enable_mlflow

  tags = local.common_tags
}

# Storage (EBS, EFS for persistent volumes)
module "storage" {
  source = "../../modules/storage"

  cluster_name      = module.eks.cluster_name
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  oidc_provider_arn = module.eks.oidc_provider_arn

  tags = local.common_tags
}
