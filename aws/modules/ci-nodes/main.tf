# Node pools and storage classes for runners on an EKS Auto Mode cluster, as a
# local Helm chart so they plan before the cluster exists.
resource "helm_release" "ci_nodes" {
  name             = var.release_name
  namespace        = var.namespace
  create_namespace = true
  chart            = "${path.module}/chart"

  values = [yamlencode({
    nodePools = { for name, pool in var.node_pools : name => merge(pool, {
      memoryLimit = coalesce(pool.memoryLimit, "${pool.cpuLimit * 8}Gi")
    }) }
    storageClasses = var.storage_classes
    nodeClass = {
      name                   = var.node_class_name
      role                   = var.node_role_name
      subnetIds              = var.subnet_ids
      securityGroupIds       = var.security_group_ids
      ephemeralStorage       = var.node_ephemeral_storage
      networkPolicy          = var.network_policy_default
      networkPolicyEventLogs = var.network_policy_event_logs ? "Enabled" : "Disabled"
    }
    networkPolicyController = var.enable_network_policies
  })]
}
