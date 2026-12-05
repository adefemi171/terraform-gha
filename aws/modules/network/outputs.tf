output "vpc_id" {
  value = module.vpc.vpc_id
}

output "private_subnet_ids" {
  value = module.vpc.private_subnets
}

output "public_subnet_ids" {
  value = module.vpc.public_subnets
}

output "azs" {
  description = "The zones of the subnets, in the order of the subnet lists."
  value       = local.azs
}

output "private_route_table_ids" {
  value = module.vpc.private_route_table_ids
}
