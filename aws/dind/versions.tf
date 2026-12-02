terraform {
  required_version = ">= 1.17" # 1.10+ for S3 backend locking (use_lockfile)
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.74"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38"
    }
  }
  # Copy backend.tf.example to backend.tf to keep state in S3.
}
