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
  EOT
  type = map(object({
    capacityTypes      = list(string)
    instanceCategories = list(string)
    instanceCpu        = optional(list(string))
    minGeneration      = optional(number)
    architectures      = optional(list(string))
    cpuLimit           = number
    memoryLimit        = string
    consolidateAfter   = optional(string)
    expireAfter        = optional(string)
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })))
  }))
}

variable "storage_classes" {
  description = "EBS storage classes by name (Auto Mode's own EBS driver)."
  type = map(object({
    type          = optional(string)
    iops          = optional(number)
    throughput    = optional(number)
    reclaimPolicy = optional(string)
  }))
  default = {}
}
