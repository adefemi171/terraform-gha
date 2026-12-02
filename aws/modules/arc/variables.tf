variable "chart_version" {
  description = "Version of both ARC charts (controller and scale set); they must match."
  type        = string
  default     = "0.15.1"
}

variable "controller_namespace" {
  type    = string
  default = "arc-systems"
}

variable "runner_namespace" {
  type    = string
  default = "arc-runners"
}

variable "runner_pod_security" {
  description = "Pod Security level enforced on the runner namespace. dind runners need privileged."
  type        = string
  default     = "baseline"
}

variable "controller_values" {
  description = "Extra Helm values for the controller chart."
  type        = any
  default     = {}
}

variable "github_app_secret_id" {
  description = "Secrets Manager secret (name or ARN) holding the GitHub App as JSON: app_id, installation_id, private_key."
  type        = string
}

variable "github_app_config_name" {
  description = "Name of the Kubernetes object holding the GitHub App configuration that the scale sets read."
  type        = string
  default     = "arc-github-app"
}

variable "runner_config_maps" {
  description = "ConfigMaps to create in the runner namespace, by name (for example container hook templates)."
  type        = map(map(string))
  default     = {}
}

variable "scale_sets" {
  description = <<-EOT
    Runner scale sets by name; the name is the runs-on label. values holds
    any other gha-runner-scale-set chart values (template, containerMode,
    listenerTemplate...).
  EOT
  type = map(object({
    github_config_url = string
    min_runners       = optional(number, 0)
    max_runners       = number
    values            = optional(any, {})
  }))
}
