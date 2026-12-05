variable "name" {
  description = "Name of the VPC and the prefix of its resources."
  type        = string
}

variable "cidr" {
  description = "The VPC's IPv4 range."
  type        = string
  default     = "10.40.0.0/16"
}

variable "az_count" {
  description = "How many availability zones to spread the subnets over."
  type        = number
  default     = 3
}

variable "single_nat_gateway" {
  description = "One NAT gateway for every zone (cheaper) instead of one per zone."
  type        = bool
  default     = true
}

variable "enable_nat_gateway" {
  description = "Create the NAT gateway and the private subnets' default route to it. Before turning it off, route the private subnets elsewhere (private_route_table_ids)."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
  default     = {}
}
