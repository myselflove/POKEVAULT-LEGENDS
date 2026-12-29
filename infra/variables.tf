variable "aws_region" {
  type        = string
  description = "AWS deployment region"
  default     = "ap-south-1"
}

variable "cluster_name" {
  type        = string
  description = "EKS cluster name"
  default     = "pokevault-eks"
}

variable "cluster_version" {
  type        = string
  description = "Kubernetes control plane version"
  default     = "1.31"
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  type        = list(string)
  description = "Target Availability Zones"
  default     = ["ap-south-1a", "ap-south-1b"]
}

variable "github_repo" {
  type        = string
  description = "GitHub repository (owner/name) for CI/CD OIDC trust"
  default     = "myselflove/POKEVAULT-LEGENDS"
}

variable "cors_origin" {
  type        = string
  description = "Allowed CORS origin for backend services"
  default     = "*"
}
