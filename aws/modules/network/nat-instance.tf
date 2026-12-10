# The NAT instance (nat_type = "instance"): one small EC2 instance in place
# of the managed NAT gateway. An auto scaling group of one replaces it when
# it fails; at boot it attaches a fixed network interface, which the private
# route tables point at, so a new instance takes over the same routes.
#
# The routes are 0.0.0.0/1 and 128.0.0.0/1, not 0.0.0.0/0. Being more
# specific than a NAT gateway's 0.0.0.0/0, they take all internet traffic
# even while a gateway still exists, so switching an existing VPC from
# "gateway" to "instance" doesn't fail on a duplicate route. The S3 gateway
# endpoint's prefix list is more specific still and keeps S3 off the NAT.

locals {
  nat_instance = var.nat_type == "instance"
  nat_az       = coalesce(var.nat_instance_az, local.azs[0])
  # The VPC module makes one private route table with single_nat_gateway,
  # else one per zone, with or without a gateway.
  private_route_table_count = var.single_nat_gateway ? 1 : length(local.azs)
  nat_routes = local.nat_instance ? {
    for pair in setproduct(range(local.private_route_table_count), ["0.0.0.0/1", "128.0.0.0/1"]) :
    "${pair[0]}-${pair[1]}" => { table = pair[0], cidr = pair[1] }
  } : {}
  nat_tags = merge(var.tags, { Name = "${var.name}-nat", nat-instance = var.name })
}

data "aws_partition" "current" {}

data "aws_region" "current" {}

resource "aws_security_group" "nat" {
  count = local.nat_instance ? 1 : 0

  name        = "${var.name}-nat"
  description = "NAT instance: forwards traffic from the VPC only"
  vpc_id      = module.vpc.vpc_id
  ingress {
    description = "Traffic to forward, from the VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = local.nat_tags

  lifecycle {
    precondition {
      condition     = contains(local.azs, local.nat_az)
      error_message = "nat_instance_az must be one of the VPC's zones: ${join(", ", local.azs)}."
    }
  }
}

# The VPC side: the route target, kept across instances. Forwarded packets
# carry other addresses, so the source/destination check is off.
resource "aws_network_interface" "nat" {
  count = local.nat_instance ? 1 : 0

  subnet_id         = module.vpc.public_subnets[index(local.azs, local.nat_az)]
  security_groups   = [aws_security_group.nat[0].id]
  source_dest_check = false
  description       = "NAT instance: target of the private route tables"
  tags              = local.nat_tags
}

resource "aws_route" "nat" {
  for_each = local.nat_routes

  route_table_id         = module.vpc.private_route_table_ids[each.value.table]
  destination_cidr_block = each.value.cidr
  network_interface_id   = aws_network_interface.nat[0].id

  # The instance must be up before the routes go to its interface.
  depends_on = [aws_autoscaling_group.nat]
}

data "aws_iam_policy_document" "nat_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# Attach the fixed interface to a NAT instance, and nothing else. SSM gives
# a shell in place of SSH.
data "aws_iam_policy_document" "nat" {
  count = local.nat_instance ? 1 : 0

  statement {
    sid       = "AttachTheInterface"
    actions   = ["ec2:AttachNetworkInterface"]
    resources = [aws_network_interface.nat[0].arn]
  }
  statement {
    sid       = "ToANatInstance"
    actions   = ["ec2:AttachNetworkInterface"]
    resources = ["arn:${data.aws_partition.current.partition}:ec2:*:*:instance/*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/nat-instance"
      values   = [var.name]
    }
  }
}

resource "aws_iam_role" "nat" {
  count = local.nat_instance ? 1 : 0

  name               = "${var.name}-nat"
  assume_role_policy = data.aws_iam_policy_document.nat_trust.json
  tags               = var.tags
}

resource "aws_iam_role_policy" "nat" {
  count = local.nat_instance ? 1 : 0

  name   = "attach-nat-interface"
  role   = aws_iam_role.nat[0].id
  policy = data.aws_iam_policy_document.nat[0].json
}

resource "aws_iam_role_policy_attachment" "nat_ssm" {
  count = local.nat_instance ? 1 : 0

  role       = aws_iam_role.nat[0].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "nat" {
  count = local.nat_instance ? 1 : 0

  name = "${var.name}-nat"
  role = aws_iam_role.nat[0].name
  tags = var.tags
}

resource "aws_launch_template" "nat" {
  count = local.nat_instance ? 1 : 0

  name                                 = "${var.name}-nat"
  image_id                             = var.nat_instance_ami
  instance_type                        = var.nat_instance_type
  instance_initiated_shutdown_behavior = "terminate"
  update_default_version               = true

  iam_instance_profile {
    arn = aws_iam_instance_profile.nat[0].arn
  }
  # The internet side: the instance's own interface and public address.
  network_interfaces {
    device_index                = 0
    associate_public_ip_address = true
    security_groups             = [aws_security_group.nat[0].id]
    delete_on_termination       = true
  }
  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size           = 8
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  tag_specifications {
    resource_type = "instance"
    tags          = local.nat_tags
  }
  tag_specifications {
    resource_type = "volume"
    tags          = local.nat_tags
  }
  user_data = base64encode(templatefile("${path.module}/nat-instance.sh", {
    region    = data.aws_region.current.region
    interface = aws_network_interface.nat[0].id
    mac       = aws_network_interface.nat[0].mac_address
    vpc_cidr  = var.cidr
  }))
  tags = var.tags
}

# A new launch template version takes effect when the instance is next
# replaced: start an instance refresh at a quiet time.
resource "aws_autoscaling_group" "nat" {
  count = local.nat_instance ? 1 : 0

  name                      = "${var.name}-nat"
  min_size                  = 1
  max_size                  = 1
  desired_capacity          = 1
  vpc_zone_identifier       = [aws_network_interface.nat[0].subnet_id]
  health_check_type         = "EC2"
  health_check_grace_period = 120

  launch_template {
    id      = aws_launch_template.nat[0].id
    version = "$Latest"
  }
  tag {
    key                 = "Name"
    value               = "${var.name}-nat"
    propagate_at_launch = false
  }
}
