variable "name" {
  description = "Prefix of the module's resource names."
  type        = string
}

variable "upstreams" {
  description = <<-EOT
    Registries to cache, by ECR repository prefix. credential_arn is a
    Secrets Manager secret named ecr-pullthroughcache/<something> holding
    {"username": ..., "accessToken": ...}; registries such as ghcr.io and
    Docker Hub need one, public.ecr.aws does not.
  EOT
  type = map(object({
    upstream       = string
    credential_arn = optional(string)
  }))
  default = {
    ecr-public = { upstream = "public.ecr.aws" }
  }
}

variable "untagged_expiry_days" {
  description = "Days after which an untagged cached image expires."
  type        = number
  default     = 14
}

variable "node_role_name" {
  description = "IAM role of the nodes that pull through the cache (the eks-auto module's node_iam_role_name). Null to attach the policy yourself."
  type        = string
  default     = null
}

variable "vpc_id" {
  description = "VPC of the ECR endpoints. Needed only with endpoint_subnet_ids."
  type        = string
  default     = null
}

variable "vpc_cidr" {
  description = "Range allowed to reach the ECR endpoints. Needed only with endpoint_subnet_ids."
  type        = string
  default     = null
}

variable "endpoint_subnet_ids" {
  description = "Subnets for the ecr.api and ecr.dkr interface endpoints, usually one in the runners' zone. Empty for no endpoints, for example when the VPC already has them."
  type        = list(string)
  default     = []
  validation {
    condition     = length(var.endpoint_subnet_ids) == 0 || (var.vpc_id != null && var.vpc_cidr != null)
    error_message = "endpoint_subnet_ids needs vpc_id and vpc_cidr."
  }
}

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
  default     = {}
}
