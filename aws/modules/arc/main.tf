# Actions Runner Controller (runner scale sets mode): the controller, the
# GitHub App secret the scale sets authenticate with, and one scale set per
# entry of var.scale_sets. Each scale set's name is the runs-on label.

locals {
  # The GitHub App's private key never goes in variables or tfvars: it is
  # read from Secrets Manager (a JSON secret with app_id, installation_id
  # and private_key). It still ends up in Terraform state, so keep the state
  # bucket private and encrypted.
  app = jsondecode(data.aws_secretsmanager_secret_version.github_app.secret_string)
}

data "aws_secretsmanager_secret_version" "github_app" {
  secret_id = var.github_app_secret_id
}

resource "kubernetes_namespace_v1" "controller" {
  metadata {
    name = var.controller_namespace
    labels = {
      "pod-security.kubernetes.io/enforce" = "restricted"
      "pod-security.kubernetes.io/warn"    = "restricted"
    }
  }
}

resource "kubernetes_namespace_v1" "runners" {
  metadata {
    name = var.runner_namespace
    labels = {
      "pod-security.kubernetes.io/enforce" = var.runner_pod_security
      "pod-security.kubernetes.io/warn"    = var.runner_pod_security
    }
  }
}

resource "kubernetes_secret_v1" "github_app" {
  metadata {
    name      = var.github_app_config_name
    namespace = kubernetes_namespace_v1.runners.metadata[0].name
  }
  data = {
    github_app_id              = local.app.app_id
    github_app_installation_id = local.app.installation_id
    github_app_private_key     = local.app.private_key
  }
}

# ConfigMaps the scale sets mount, such as container hook templates.
resource "kubernetes_config_map_v1" "runner" {
  for_each = var.runner_config_maps
  metadata {
    name      = each.key
    namespace = kubernetes_namespace_v1.runners.metadata[0].name
  }
  data = each.value
}

resource "helm_release" "controller" {
  name       = "arc"
  namespace  = kubernetes_namespace_v1.controller.metadata[0].name
  repository = "oci://ghcr.io/actions/actions-runner-controller-charts"
  chart      = "gha-runner-scale-set-controller"
  version    = var.chart_version
  values     = [yamlencode(var.controller_values)]
}

resource "helm_release" "scale_set" {
  for_each = var.scale_sets

  name       = each.key
  namespace  = kubernetes_namespace_v1.runners.metadata[0].name
  repository = "oci://ghcr.io/actions/actions-runner-controller-charts"
  chart      = "gha-runner-scale-set"
  version    = var.chart_version

  values = [yamlencode(merge(each.value.values, {
    githubConfigUrl    = each.value.github_config_url
    githubConfigSecret = kubernetes_secret_v1.github_app.metadata[0].name
    runnerScaleSetName = each.key
    minRunners         = each.value.min_runners
    maxRunners         = each.value.max_runners
    controllerServiceAccount = {
      namespace = kubernetes_namespace_v1.controller.metadata[0].name
      name      = "arc-gha-rs-controller"
    }
  }))]

  depends_on = [helm_release.controller, kubernetes_config_map_v1.runner]
}
