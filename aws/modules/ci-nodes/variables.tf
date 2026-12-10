variable "release_name" {
  type    = string
  default = "ci-nodes"
}

variable "namespace" {
  type    = string
  default = "ci-nodes"
}

variable "node_pools" {
  description = <<-EOT
    Auto Mode node pools by name. Pods pick one with the node selector
    ci.runner/pool: <name> (and a toleration when the pool has taints).
    cpuLimit and memoryLimit cap the pool's total size, which caps its cost.
    zones limits the pool to those availability zones: set it when its pods
    use an EBS volume, which can attach only in the zone it was created in.

    The defaults favour spot: capacityTypes spot first with on-demand as
    the fallback, instanceCategories m and r, minGeneration 4 (generation 5
    and up), consolidateAfter 5m, and memoryLimit 8 GiB per vCPU of
    cpuLimit. More categories and generations give spot more capacity pools
    to pick from before it falls back to on-demand. The memory default
    leaves room for r types (8 GiB per vCPU), so cpuLimit, not memory, caps
    the pool.
  EOT
  type = map(object({
    capacityTypes      = optional(list(string), ["spot", "on-demand"])
    instanceCategories = optional(list(string), ["m", "r"])
    instanceCpu        = optional(list(string))
    minGeneration      = optional(number, 4)
    architectures      = optional(list(string))
    zones              = optional(list(string))
    cpuLimit           = number
    memoryLimit        = optional(string)
    consolidateAfter   = optional(string, "5m")
    expireAfter        = optional(string)
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })))
  }))
}

variable "storage_classes" {
  description = "EBS storage classes by name (Auto Mode's own EBS driver). Auto Mode creates none."
  type = map(object({
    default       = optional(bool, false)
    type          = optional(string)
    iops          = optional(number)
    throughput    = optional(number)
    reclaimPolicy = optional(string)
  }))
  default = {}
}

variable "node_role_name" {
  description = "IAM role of the runner nodes: the eks-auto module's node_iam_role_name."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the runner nodes (the cluster's private subnets)."
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups for the runner nodes: the eks-auto module's cluster_primary_security_group_id."
  type        = list(string)
}

variable "node_class_name" {
  description = "Name of the runner node class. Not \"default\", which Auto Mode owns."
  type        = string
  default     = "runners"
}

variable "node_ephemeral_storage" {
  description = "Each runner node's disk, for images and job containers."
  type        = string
  default     = "100Gi"
}

variable "enable_network_policies" {
  description = "Turn on NetworkPolicy enforcement (the amazon-vpc-cni ConfigMap). Without it, NetworkPolicy objects have no effect."
  type        = bool
  default     = true
}

variable "network_policy_default" {
  description = "What pods with no NetworkPolicy may do: DefaultAllow, or DefaultDeny (which also blocks DNS until a policy allows it)."
  type        = string
  default     = "DefaultAllow"
}

variable "network_policy_event_logs" {
  description = "Log allowed and denied connections on the nodes (/var/log/aws-routed-eni/network-policy-agent.log)."
  type        = bool
  default     = false
}
