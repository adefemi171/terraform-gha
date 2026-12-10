output "vpc_id" {
  value = module.vpc.vpc_id
}

output "private_subnet_ids" {
  value = module.vpc.private_subnets
}

output "public_subnet_ids" {
  value = module.vpc.public_subnets
}

output "nat_instance_interface_id" {
  description = "The network interface the private route tables send internet traffic to (nat_type = \"instance\"), or null."
  value       = one(aws_network_interface.nat[*].id)
}
