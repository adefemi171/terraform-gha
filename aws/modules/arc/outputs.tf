output "runner_namespace" {
  value = kubernetes_namespace_v1.runners.metadata[0].name
}

output "scale_sets" {
  description = "The runs-on labels this module created."
  value       = keys(helm_release.scale_set)
}
