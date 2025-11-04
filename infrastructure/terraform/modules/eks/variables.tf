variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version to use for the EKS cluster"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where the cluster will be deployed"
  type        = string
}

variable "private_subnets" {
  description = "List of private subnet IDs for the cluster"
  type        = list(string)
}

variable "public_subnets" {
  description = "List of public subnet IDs for the cluster"
  type        = list(string)
}

variable "cpu_node_instance_types" {
  description = "Instance types for CPU node group"
  type        = list(string)
}

variable "cpu_node_desired_size" {
  description = "Desired number of CPU nodes"
  type        = number
}

variable "cpu_node_min_size" {
  description = "Minimum number of CPU nodes"
  type        = number
}

variable "cpu_node_max_size" {
  description = "Maximum number of CPU nodes"
  type        = number
}

variable "gpu_node_instance_types" {
  description = "Instance types for GPU node group"
  type        = list(string)
}

variable "gpu_node_desired_size" {
  description = "Desired number of GPU nodes"
  type        = number
}

variable "gpu_node_min_size" {
  description = "Minimum number of GPU nodes"
  type        = number
}

variable "gpu_node_max_size" {
  description = "Maximum number of GPU nodes"
  type        = number
}

variable "memory_node_instance_types" {
  description = "Instance types for memory-optimized node group"
  type        = list(string)
}

variable "memory_node_desired_size" {
  description = "Desired number of memory-optimized nodes"
  type        = number
}

variable "memory_node_min_size" {
  description = "Minimum number of memory-optimized nodes"
  type        = number
}

variable "memory_node_max_size" {
  description = "Maximum number of memory-optimized nodes"
  type        = number
}

variable "allowed_cidr_blocks" {
  description = "List of CIDR blocks allowed to access the cluster API"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
