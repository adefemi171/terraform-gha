# GitHub Actions runners (Docker-in-Docker container mode) on EKS Auto Mode.
# The dind sidecar runs privileged, so the runner namespace allows it.
module "network" {
  source = "../modules/network"

  name               = var.name
  cidr               = var.vpc_cidr
  single_nat_gateway = true
  nat_type           = var.nat_type
  tags               = var.tags
}

module "cluster" {
  source = "../modules/eks-auto"

  name                         = var.name
  kubernetes_version           = var.kubernetes_version
  vpc_id                       = module.network.vpc_id
  subnet_ids                   = module.network.private_subnet_ids
  endpoint_public_access_cidrs = var.api_allowed_cidrs
  admin_principal_arns         = var.admin_principal_arns
  tags                         = var.tags
}

module "nodes" {
  source = "../modules/ci-nodes"

  node_role_name     = module.cluster.node_iam_role_name
  subnet_ids         = module.network.private_subnet_ids
  security_group_ids = [module.cluster.cluster_primary_security_group_id]

  node_pools = {
    runners = {
      capacityTypes      = ["spot", "on-demand"]
      instanceCategories = ["c", "m"]
      cpuLimit           = var.max_cpu
      memoryLimit        = "${var.max_cpu * 4}Gi"
    }
  }
  storage_classes = {
    arc-work = {}
  }

  depends_on = [module.cluster]
}

module "arc" {
  source = "../modules/arc"

  github_app_secret_id = var.github_app_secret_id
  runner_pod_security  = "privileged"
  scale_sets = {
    (var.runner_label) = {
      github_config_url = var.github_config_url
      max_runners       = var.max_runners
      values = {
        containerMode = { type = "dind" }
        template = {
          spec = {
            nodeSelector = { "ci.runner/pool" = "runners" }
          }
        }
      }
    }
  }

  depends_on = [module.nodes]
}
