# @TODOs
# * support transit gateways
# * support overriding route tables
# * Add nacl options? decide that

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  region    = data.aws_region.current.region
  acct      = data.aws_caller_identity.current.account_id
  partition = data.aws_partition.current.partition

  other_subnets = flatten([for name, subnet_group in var.other_subnets : [
    for i, subnet in subnet_group :
    merge(subnet, {
      name = "${name}-${i + 1}"
    })
  ]])

  # Map of the indexes for the ingress subnets that contain a nat gateway
  nat_subnet_map = [for i, v in var.ingress_subnets : i if v.nat == true]
  # Map of az to the ingress subnet index
  nat_az_map = { for i, v in var.ingress_subnets :
    v.az => i if v.nat
  }
  # Mapping of compute subnets to their azs then mapped to the matching ingress subnet id joined by az if possible
  # If no match is found, default is random pick
  # NOW
  # If there are no nats, aka we want a publicly reachable system but keep the private subnets totally private, 
  # we default to the only route table for internal traffic
  compute_subnet_route_mapping = length(local.nat_subnet_map) < 1 ? [for i, v in var.compute_subnets : 0] : [for i, v in var.compute_subnets :
    index(local.nat_subnet_map, lookup(local.nat_az_map, v.az, local.nat_subnet_map[i % length(local.nat_subnet_map)]))
  ]
  other_subnet_route_mapping = length(local.nat_subnet_map) < 1 ? [for i, v in local.other_subnets : 0] : [for i, v in local.other_subnets :
    index(local.nat_subnet_map, lookup(local.nat_az_map, v.az, local.nat_subnet_map[i % length(local.nat_subnet_map)]))
  ]
  # @TODO integrate this
  # other_subnet_route_mapping = [for i, v in local.other_subnets :
  #   index(local.nat_subnet_map, lookup(local.nat_az_map, v.az, local.nat_subnet_map[i % length(local.nat_subnet_map)]))
  # ]
  create_internal_rt = var.public && length(var.compute_subnets) + length(local.other_subnets) > 0
}

resource "aws_vpc" "main" {
  cidr_block                           = var.ipv4_cidr
  ipv6_cidr_block_network_border_group = var.ipv6_conf != null ? var.ipv6_conf.border_group : null
  assign_generated_ipv6_cidr_block     = var.ipv6_conf != null
  instance_tenancy                     = var.instance_tenancy
  enable_dns_support                   = var.enable_dns_support
  enable_dns_hostnames                 = var.enable_dns_hostnames


  tags = merge(var.tags, {
    Name = var.name
  })
}

# @TODO: filter these with locals to make a single input
resource "aws_vpc_ipv4_cidr_block_association" "secondary_cidr" {
  count = length(var.secondary_ipv4_cidrs)

  vpc_id     = aws_vpc.main.id
  cidr_block = var.secondary_ipv4_cidrs[count.index]
}

# @TODO figure this out
# resource "aws_vpc_ipv6_cidr_block_association" "secondary_cidr" {
#   count = length(var.secondary_ipv6_cidrs)

#   vpc_id     = aws_vpc.main.id
#   # ipv6_ipam_pool_id = 
#   ipv6_cidr_block = var.secondary_ipv6_cidrs[count.index]
# }

resource "aws_subnet" "ingress" {
  count = length(var.ingress_subnets)

  vpc_id                                         = aws_vpc.main.id
  cidr_block                                     = var.ingress_subnets[count.index].ipv4_cidr
  enable_resource_name_dns_a_record_on_launch    = var.ingress_subnets[count.index].a_record_on_launch
  ipv6_cidr_block                                = var.ingress_subnets[count.index].ipv6_block != null ? cidrsubnet(aws_vpc.main.ipv6_cidr_block, var.ingress_subnets[count.index].ipv6_block_size, var.ingress_subnets[count.index].ipv6_block) : null
  ipv6_native                                    = var.ingress_subnets[count.index].ipv6_native
  enable_dns64                                   = var.ingress_subnets[count.index].enable_dns64
  enable_resource_name_dns_aaaa_record_on_launch = var.ingress_subnets[count.index].aaaa_record_on_launch
  availability_zone                              = var.ingress_subnets[count.index].az
  map_public_ip_on_launch                        = var.public
  # enable_resource_name_dns_aaaa_record_on_launch = var.public && var.ingress_subnets[count.index].ipv6_cidr != null
  assign_ipv6_address_on_creation = var.public && var.ingress_subnets[count.index].ipv6_block != null

  tags = merge(var.tags, {
    Name = "${var.name}-Ingress-${count.index + 1}"
  })
}

resource "aws_subnet" "compute" {
  count = length(var.compute_subnets)

  vpc_id                                         = aws_vpc.main.id
  cidr_block                                     = var.compute_subnets[count.index].ipv4_cidr
  enable_resource_name_dns_a_record_on_launch    = var.compute_subnets[count.index].a_record_on_launch
  ipv6_cidr_block                                = var.compute_subnets[count.index].ipv6_block != null ? cidrsubnet(aws_vpc.main.ipv6_cidr_block, var.compute_subnets[count.index].ipv6_block_size, var.compute_subnets[count.index].ipv6_block) : null
  ipv6_native                                    = var.compute_subnets[count.index].ipv6_native
  enable_dns64                                   = var.compute_subnets[count.index].enable_dns64
  enable_resource_name_dns_aaaa_record_on_launch = var.compute_subnets[count.index].aaaa_record_on_launch
  availability_zone                              = var.compute_subnets[count.index].az

  tags = merge(var.tags, {
    Name = "${var.name}-Compute-${count.index + 1}"
  })
}

resource "aws_subnet" "other_subnets" {
  count = length(local.other_subnets)

  vpc_id                                         = aws_vpc.main.id
  cidr_block                                     = local.other_subnets[count.index].ipv4_cidr
  enable_resource_name_dns_a_record_on_launch    = local.other_subnets[count.index].a_record_on_launch
  ipv6_cidr_block                                = local.other_subnets[count.index].ipv6_block != null ? cidrsubnet(aws_vpc.main.ipv6_cidr_block, local.other_subnets[count.index].ipv6_block_size, local.other_subnets[count.index].ipv6_block) : null
  ipv6_native                                    = local.other_subnets[count.index].ipv6_native
  enable_dns64                                   = local.other_subnets[count.index].enable_dns64
  enable_resource_name_dns_aaaa_record_on_launch = local.other_subnets[count.index].aaaa_record_on_launch
  availability_zone                              = local.other_subnets[count.index].az

  tags = merge(var.tags, {
    Name = local.other_subnets[count.index].name
  })
}

resource "aws_default_route_table" "primary" {
  default_route_table_id = aws_vpc.main.default_route_table_id

  tags = merge(var.tags, {
    Name = "${var.name}-default"
  })
}

resource "aws_internet_gateway" "gw" {
  count = var.public ? 1 : 0

  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = var.name
  })
}

resource "aws_route" "public_routes_ipv4" {
  count = var.public && var.ipv4_cidr != null ? 1 : 0

  route_table_id         = aws_default_route_table.primary.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.gw[0].id
}

resource "aws_route" "public_routes_ipv6" {
  count = var.public && var.ipv6_conf != null ? 1 : 0

  route_table_id              = aws_default_route_table.primary.id
  destination_ipv6_cidr_block = "::/0"
  gateway_id                  = aws_internet_gateway.gw[0].id

  depends_on = [
    aws_vpc.main
  ]
}

locals {
  internal_rt_length = local.create_internal_rt ? max(length(local.nat_subnet_map), 1) : 0
}

resource "aws_route_table" "internal" {
  count = local.internal_rt_length

  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = "${var.name}-internal-${var.ingress_subnets[count.index].az}"
  })
}

resource "aws_eip" "nat" {
  count = var.public ? length(local.nat_subnet_map) : 0

  depends_on = [
    aws_internet_gateway.gw,
    aws_subnet.ingress
  ]

  tags = merge(var.tags, {
    Name = "${var.name}-nat-${var.ingress_subnets[local.nat_subnet_map[count.index]].az}"
  })
}

resource "aws_nat_gateway" "private_internet_access" {
  count = var.public ? length(local.nat_subnet_map) : 0

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.ingress[local.nat_subnet_map[count.index]].id

  tags = merge(var.tags, {
    Name = "${var.name}-${var.ingress_subnets[local.nat_subnet_map[count.index]].az}"
  })

  # To ensure proper ordering, it is recommended to add an explicit dependency
  # on the Internet Gateway for the VPC.
  depends_on = [
    aws_internet_gateway.gw,
    aws_subnet.ingress,
    aws_eip.nat
  ]
}

resource "aws_route_table_association" "ingress" {
  count = length(var.ingress_subnets)

  subnet_id      = aws_subnet.ingress[count.index].id
  route_table_id = aws_default_route_table.primary.id
}

resource "aws_route_table_association" "compute" {
  count = length(var.compute_subnets)

  # @TODO this does not normalize to az matches to minimize latency and cost
  subnet_id      = aws_subnet.compute[count.index].id
  route_table_id = local.create_internal_rt ? aws_route_table.internal[local.compute_subnet_route_mapping[count.index]].id : aws_default_route_table.primary.id
}

resource "aws_route_table_association" "other" {
  count = length(local.other_subnets)

  # @TODO this does not normalize to az matches to minimize latency and cost
  subnet_id      = aws_subnet.other_subnets[count.index].id
  route_table_id = local.create_internal_rt ? aws_route_table.internal[local.other_subnet_route_mapping[count.index]].id : aws_default_route_table.primary.id
}

resource "aws_route" "nat_gateways_ipv4" {
  count = local.create_internal_rt && var.ipv4_cidr != null ? length(local.nat_subnet_map) : 0

  route_table_id         = aws_route_table.internal[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.private_internet_access[count.index].id
}

resource "aws_egress_only_internet_gateway" "private_ipv6_egress" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = "${var.name}-ipv6-private-egress"
  })
}

resource "aws_route" "private_gateways_ipv6" {
  count = local.internal_rt_length

  route_table_id              = aws_route_table.internal[count.index].id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.private_ipv6_egress.id
}

resource "aws_vpc_endpoint" "gateway_endpoints" {
  count = length(var.gateway_endpoints)

  vpc_id          = aws_vpc.main.id
  service_name    = "com.amazonaws.${local.region}.${var.gateway_endpoints[count.index]}"
  route_table_ids = concat([aws_default_route_table.primary.id], aws_route_table.internal[*].id)

  tags = merge(var.tags, {
    Name = "${var.name}-gateway-endpoint-${var.gateway_endpoints[count.index]}"
  })
}

###############################################################################################
############ Logging
###############################################################################################

resource "aws_cloudwatch_log_group" "logging" {
  count = var.flow_logs.enabled ? 1 : 0

  name              = var.flow_logs.log_group != null ? var.flow_logs.log_group : "${var.name}-flow-logs"
  kms_key_id        = var.flow_logs.kms_key_arn != null ? var.flow_logs.kms_key_arn : var.flow_logs.kms_key_alias
  retention_in_days = var.flow_logs.retention_in_days

  tags = var.tags
}

data "aws_iam_policy_document" "assume_role_logging" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "logging" {
  count = var.flow_logs.enabled ? 1 : 0

  name               = "${var.name}-flow-logger"
  assume_role_policy = data.aws_iam_policy_document.assume_role_logging.json

  tags = var.tags
}


data "aws_iam_policy_document" "logging" {
  count = var.flow_logs.enabled ? 1 : 0

  statement {
    effect = "Allow"

    actions = [
      "logs:DescribeLogGroups",
    ]

    resources = ["*"]
  }

  statement {
    effect = "Allow"

    actions = [
      "logs:DescribeLogStreams",
    ]

    resources = ["${aws_cloudwatch_log_group.logging[0].arn}:*"]
  }

  statement {
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]

    resources = ["${aws_cloudwatch_log_group.logging[0].arn}:log-stream:*"]
  }

  dynamic "statement" {
    for_each = var.flow_logs.kms_key_arn != null ? [1] : []

    content {
      effect = "Allow"

      actions = [
        "kms:encrypt",
        "kms:decrypt"
      ]

      resources = [var.flow_logs.kms_key_arn]
    }
  }
}

resource "aws_iam_role_policy" "logging" {
  count = var.flow_logs.enabled ? 1 : 0

  name   = "${var.name}-logging"
  role   = aws_iam_role.logging[0].id
  policy = data.aws_iam_policy_document.logging[0].json
}

resource "aws_flow_log" "this" {
  count = var.flow_logs.enabled ? 1 : 0

  iam_role_arn    = aws_iam_role.logging[0].arn
  log_destination = aws_cloudwatch_log_group.logging[0].arn
  traffic_type    = var.flow_logs.traffic_type
  vpc_id          = aws_vpc.main.id

  tags = merge(var.tags, {
    Name = var.name
  })
}

data "aws_security_group" "default" {
  filter {
    name   = "vpc-id"
    values = [aws_vpc.main.id]
  }
  filter {
    name   = "group-name"
    values = ["default"]
  }
}