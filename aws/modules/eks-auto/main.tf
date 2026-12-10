# An EKS cluster in Auto Mode: AWS runs the nodes (launches, patches and
# removes them), so there is no node group to manage. The built-in "system"
# pool runs cluster add-ons; runners go on the pools the ci-nodes module
# defines, and nodes are removed once they are empty.
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.30"

  name               = var.name
  kubernetes_version = var.kubernetes_version

  endpoint_public_access       = var.endpoint_public_access
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs
  endpoint_private_access      = true

  # Access entries instead of the aws-auth ConfigMap.
  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = var.creator_is_admin
  access_entries = {
    for name, arn in var.admin_principal_arns : name => {
      principal_arn = arn
      policy_associations = {
        admin = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = { type = "cluster" }
        }
      }
    }
  }

  compute_config = {
    enabled    = true
    node_pools = ["system"]
  }

  # Fixed, so the kubernetes service (.1) and DNS (.10) addresses are known
  # in advance, for network policies.
  service_ipv4_cidr = var.service_cidr

  vpc_id     = var.vpc_id
  subnet_ids = var.subnet_ids

  # Control-plane logs: only the types switched on, and a log group only
  # when there is at least one.
  enabled_log_types                      = local.log_types
  create_cloudwatch_log_group            = length(local.log_types) > 0
  cloudwatch_log_group_retention_in_days = var.log_retention_days

  tags = var.tags
}

locals {
  log_types = [for type, on in {
    api               = var.log_api
    audit             = var.log_audit
    authenticator     = var.log_authenticator
    controllerManager = var.log_controller_manager
    scheduler         = var.log_scheduler
  } : type if on]
}
