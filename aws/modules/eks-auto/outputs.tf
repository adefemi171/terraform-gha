output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  value = module.eks.cluster_certificate_authority_data
}

output "node_iam_role_name" {
  description = "The Auto Mode node role; attach extra policies (such as S3 cache access) here."
  value       = module.eks.node_iam_role_name
}

output "oidc_provider_arn" {
  value = module.eks.oidc_provider_arn
}

output "service_cidr" {
  value = module.eks.cluster_service_cidr
}

output "cluster_primary_security_group_id" {
  description = "The security group EKS creates for the cluster; Auto Mode's nodes use it."
  value       = module.eks.cluster_primary_security_group_id
}
