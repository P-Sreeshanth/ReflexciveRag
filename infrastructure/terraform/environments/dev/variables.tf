variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-west-2"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "reflexive-rag"
}

variable "cluster_version" {
  description = "Kubernetes cluster version"
  type        = string
  default     = "1.28"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["us-west-2a", "us-west-2b", "us-west-2c"]
}

# Node Group Configuration
variable "cpu_node_instance_types" {
  description = "Instance types for CPU node group"
  type        = list(string)
  default     = ["t3.large", "t3.xlarge"]
}

variable "cpu_node_desired_size" {
  description = "Desired number of CPU nodes"
  type        = number
  default     = 3
}

variable "cpu_node_min_size" {
  description = "Minimum number of CPU nodes"
  type        = number
  default     = 2
}

variable "cpu_node_max_size" {
  description = "Maximum number of CPU nodes"
  type        = number
  default     = 10
}

variable "gpu_node_instance_types" {
  description = "Instance types for GPU node group"
  type        = list(string)
  default     = ["g4dn.xlarge", "g4dn.2xlarge"]
}

variable "gpu_node_desired_size" {
  description = "Desired number of GPU nodes"
  type        = number
  default     = 2
}

variable "gpu_node_min_size" {
  description = "Minimum number of GPU nodes"
  type        = number
  default     = 1
}

variable "gpu_node_max_size" {
  description = "Maximum number of GPU nodes"
  type        = number
  default     = 5
}

variable "memory_node_instance_types" {
  description = "Instance types for high-memory node group"
  type        = list(string)
  default     = ["r5.2xlarge", "r5.4xlarge"]
}

variable "memory_node_desired_size" {
  description = "Desired number of memory-optimized nodes"
  type        = number
  default     = 2
}

variable "memory_node_min_size" {
  description = "Minimum number of memory-optimized nodes"
  type        = number
  default     = 1
}

variable "memory_node_max_size" {
  description = "Maximum number of memory-optimized nodes"
  type        = number
  default     = 5
}

# Monitoring and Observability
variable "enable_prometheus" {
  description = "Enable Prometheus monitoring"
  type        = bool
  default     = true
}

variable "enable_grafana" {
  description = "Enable Grafana dashboards"
  type        = bool
  default     = true
}

variable "enable_loki" {
  description = "Enable Loki log aggregation"
  type        = bool
  default     = true
}

variable "enable_jaeger" {
  description = "Enable Jaeger tracing"
  type        = bool
  default     = true
}

# Security
variable "enable_vault" {
  description = "Enable HashiCorp Vault"
  type        = bool
  default     = true
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to access cluster API"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # Restrict in production
}

# ML Ops
variable "enable_kubeflow" {
  description = "Enable Kubeflow pipelines"
  type        = bool
  default     = true
}

variable "enable_mlflow" {
  description = "Enable MLflow tracking server"
  type        = bool
  default     = true
}

# Tags
variable "additional_tags" {
  description = "Additional tags for all resources"
  type        = map(string)
  default     = {}
}
