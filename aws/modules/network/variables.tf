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

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
  default     = {}
}

variable "nat_type" {
  description = <<-EOT
    How the private subnets reach the internet: "gateway" (the managed NAT
    gateway) or "instance" (one small EC2 instance, nat-instance.tf). A NAT
    gateway charges per hour and for every GB it processes; an instance
    costs only its hourly price, but its network baseline caps sustained
    traffic and a replacement takes a few minutes when it fails.
  EOT
  type        = string
  default     = "gateway"
  validation {
    condition     = contains(["gateway", "instance"], var.nat_type)
    error_message = "nat_type must be \"gateway\" or \"instance\"."
  }
}

variable "nat_instance_type" {
  description = "Instance type of the NAT instance. Its network baseline caps sustained traffic: a t4g.micro allows about 64 Mbit/s, with bursts above it."
  type        = string
  default     = "t4g.micro"
}

variable "nat_instance_ami" {
  description = "Image of the NAT instance: Amazon Linux 2023 for the instance type's architecture. The default resolves the newest arm64 one at each launch."
  type        = string
  default     = "resolve:ssm:/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

variable "nat_instance_az" {
  description = "Zone of the NAT instance. Put it in the zone of your runner nodes, so their traffic doesn't cross zones. Defaults to the first zone."
  type        = string
  default     = null
}
