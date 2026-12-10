output "registry" {
  description = "The account's ECR registry host."
  value       = local.registry
}

output "image_prefixes" {
  description = "What replaces each upstream registry in an image name, by prefix: ghcr.io/x/y becomes <image_prefixes[\"ghcr\"]>/x/y."
  value       = { for prefix, _ in var.upstreams : prefix => "${local.registry}/${prefix}" }
}
