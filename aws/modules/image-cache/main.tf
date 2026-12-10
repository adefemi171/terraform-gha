# An ECR pull-through cache of public registries, next to the cluster, and
# optional ECR interface endpoints. The first pull of an image creates its
# repository in ECR and imports it; later pulls come from ECR. With the
# endpoints in the runners' zone (and the network module's S3 gateway
# endpoint, which serves the layers), a pull goes through neither NAT nor
# another zone.
#
# An image is pulled from <registry>/<prefix>/<upstream path>, for example
# public.ecr.aws/docker/library/alpine from <registry>/ecr-public/docker/library/alpine.
# Docker Official Images are on public.ecr.aws, so no Docker Hub login is
# needed for them.

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

locals {
  registry = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.region}.amazonaws.com"
}

resource "aws_ecr_pull_through_cache_rule" "this" {
  for_each = var.upstreams

  ecr_repository_prefix = each.key
  upstream_registry_url = each.value.upstream
  credential_arn        = each.value.credential_arn
}

# Settings of each repository the cache creates: untagged images (pulled
# by digest only, or a tag's previous image) expire.
resource "aws_ecr_repository_creation_template" "this" {
  for_each = var.upstreams

  prefix               = each.key
  description          = "Pull-through cache of ${each.value.upstream}"
  applied_for          = ["PULL_THROUGH_CACHE"]
  image_tag_mutability = "MUTABLE"
  encryption_configuration {
    encryption_type = "AES256"
  }
  lifecycle_policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Expire untagged images after ${var.untagged_expiry_days} days"
      selection = {
        tagStatus   = "untagged"
        countType   = "sinceImagePushed"
        countUnit   = "days"
        countNumber = var.untagged_expiry_days
      }
      action = { type = "expire" }
    }]
  })
  resource_tags = var.tags
}

# Lets the nodes create and fill cached repositories on first pull. Plain
# pulls are covered by the node role's ECR pull policy.
data "aws_iam_policy_document" "pull" {
  statement {
    actions = [
      "ecr:BatchImportUpstreamImage",
      "ecr:CreateRepository",
      "ecr:BatchGetImage",
      "ecr:BatchCheckLayerAvailability",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = [
      for prefix in keys(var.upstreams) :
      "arn:${data.aws_partition.current.partition}:ecr:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:repository/${prefix}/*"
    ]
  }
}

resource "aws_iam_role_policy" "pull" {
  count = var.node_role_name == null ? 0 : 1

  name   = "pull-through-image-cache"
  role   = var.node_role_name
  policy = data.aws_iam_policy_document.pull.json
}

resource "aws_security_group" "endpoints" {
  count = length(var.endpoint_subnet_ids) > 0 ? 1 : 0

  name        = "${var.name}-ecr-endpoints"
  description = "ECR interface endpoints: HTTPS from the VPC"
  vpc_id      = var.vpc_id
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }
  tags = merge(var.tags, { Name = "${var.name}-ecr-endpoints" })
}

# One interface per subnet given. Each endpoint bills per hour per zone, so
# one subnet (the runners' zone) is usually enough; other zones still reach
# it, across zones.
resource "aws_vpc_endpoint" "ecr" {
  for_each = length(var.endpoint_subnet_ids) > 0 ? toset(["ecr.api", "ecr.dkr"]) : toset([])

  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.endpoint_subnet_ids
  security_group_ids  = [aws_security_group.endpoints[0].id]
  private_dns_enabled = true
  tags                = merge(var.tags, { Name = "${var.name}-${each.key}" })
}
