# Node pools and storage classes for runners on an EKS Auto Mode cluster, as a
# local Helm chart so they plan before the cluster exists.
resource "helm_release" "ci_nodes" {
  name             = var.release_name
  namespace        = var.namespace
  create_namespace = true
  chart            = "${path.module}/chart"

  values = [yamlencode({
    nodePools      = var.node_pools
    storageClasses = var.storage_classes
  })]
}
