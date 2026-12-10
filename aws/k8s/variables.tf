variable "region" {
  type    = string
  default = "eu-central-1"
}

variable "name" {
  description = "Name of the cluster and its VPC."
  type        = string
  default     = "actions-runners"
}

variable "vpc_cidr" {
  type    = string
  default = "10.40.0.0/16"
}

variable "nat_type" {
  description = "\"gateway\" (managed NAT gateway) or \"instance\" (a small NAT instance, cheaper for steady traffic)."
  type        = string
  default     = "gateway"
}

variable "kubernetes_version" {
  type    = string
  default = "1.37"
}

variable "api_allowed_cidrs" {
  description = "Addresses allowed to reach the cluster's API endpoint."
  type        = list(string)
}

variable "admin_principal_arns" {
  type    = map(string)
  default = {}
}

variable "github_config_url" {
  description = "The repository, organization or enterprise URL the runners register with."
  type        = string
}

variable "github_app_secret_id" {
  description = "Secrets Manager secret with the GitHub App (app_id, installation_id, private_key)."
  type        = string
}

variable "runner_label" {
  description = "The scale set's name, which workflows use in runs-on."
  type        = string
  default     = "arc-runners"
}

variable "max_runners" {
  type    = number
  default = 3
}

variable "max_cpu" {
  description = "Upper bound on the runner pool's total vCPUs (memory is 4 GiB per vCPU), which caps its cost."
  type        = number
  default     = 16
}

variable "tags" {
  type = map(string)
  default = {
    Project   = "terraform-gha"
    Terraform = "true"
  }
}
