variable "name" {
  description = "The cluster's name."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version of the control plane. Upgrade before standard support ends: EKS charges much more for a version in extended support."
  type        = string
  default     = "1.37"
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  description = "Private subnets for the nodes and the control plane's network interfaces."
  type        = list(string)
}

variable "endpoint_public_access" {
  description = "Whether the API server is reachable from the internet (limited to endpoint_public_access_cidrs)."
  type        = bool
  default     = true
}

variable "endpoint_public_access_cidrs" {
  description = "Addresses allowed to reach the public API endpoint. Narrow this to your own."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "creator_is_admin" {
  description = "Give the identity that creates the cluster admin access."
  type        = bool
  default     = true
}

variable "admin_principal_arns" {
  description = "Other IAM roles or users that get cluster admin, by a name of your choice."
  type        = map(string)
  default     = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "service_cidr" {
  description = "The cluster's service address range. The kubernetes service gets its .1 address and cluster DNS its .10."
  type        = string
  default     = "172.20.0.0/16"
}

# Control-plane logs, one switch per log type. The first three are on by
# default, as before; turn them all off to skip CloudWatch (and its cost).
variable "log_api" {
  description = "Send the Kubernetes API server log to CloudWatch."
  type        = bool
  default     = true
}

variable "log_audit" {
  description = "Send the Kubernetes audit log to CloudWatch."
  type        = bool
  default     = true
}

variable "log_authenticator" {
  description = "Send the IAM authenticator log to CloudWatch."
  type        = bool
  default     = true
}

variable "log_controller_manager" {
  description = "Send the controller manager log to CloudWatch."
  type        = bool
  default     = false
}

variable "log_scheduler" {
  description = "Send the scheduler log to CloudWatch."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Days CloudWatch keeps the control-plane logs."
  type        = number
  default     = 90
}
