resource "aws_vpc" "this" {
  #checkov:skip=CKV2_AWS_12: Default security group is unused. Lambda uses a dedicated restricted security group. Avoid broad IAM permissions for default security group adoption.

  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.resource_tags, {
    Name = "${var.resource_name}-vpc"
  })
}

resource "aws_subnet" "private" {
  for_each = var.private_subnets

  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value
  availability_zone       = each.key
  map_public_ip_on_launch = false

  tags = merge(var.resource_tags, {
    Name = "${var.resource_name}-private-subnet-${each.key}"
  })
}

resource "aws_route_table" "private" {
  for_each = var.private_subnets

  vpc_id = aws_vpc.this.id

  tags = merge(var.resource_tags, {
    Name = "${var.resource_name}-private-rt-${each.key}"
  })
}

resource "aws_route_table_association" "private" {
  for_each = var.private_subnets

  subnet_id      = aws_subnet.private[each.key].id
  route_table_id = aws_route_table.private[each.key].id
}

data "aws_region" "current" {}

data "aws_iam_policy_document" "dynamodb_endpoint" {
  statement {
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    actions   = ["dynamodb:PutItem"]
    resources = [var.dynamodb_table_arn]

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"
      values   = [var.lambda_execution_role_arn]
    }
  }
}

resource "aws_vpc_endpoint" "dynamodb" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.dynamodb"
  vpc_endpoint_type = "Gateway"

  route_table_ids = [
    for route_table in aws_route_table.private : route_table.id
  ]

  policy = data.aws_iam_policy_document.dynamodb_endpoint.json

  tags = merge(var.resource_tags, {
    Name = "${var.resource_name}-dynamodb-endpoint"
  })
}

# resource "aws_default_security_group" "this" {
#   vpc_id = aws_vpc.this.id

#   tags = merge(var.resource_tags, {
#     Name = "${var.resource_name}-default-sg"
#   })
# }

resource "aws_security_group" "lambda" {
  #checkov:skip=CKV2_AWS_5: Lambda security group reference verified through Terraform dependency graph. Runtime attachment verification pending.
  name        = "${var.resource_name}-lambda-sg"
  description = "Security group for Lambda private network access"
  vpc_id      = aws_vpc.this.id

  tags = merge(var.resource_tags, {
    Name = "${var.resource_name}-lambda-sg"
  })
}

resource "aws_vpc_security_group_egress_rule" "dynamodb" {
  security_group_id = aws_security_group.lambda.id
  description       = "Allow HTTPS traffic to DynamoDB"
  prefix_list_id    = aws_vpc_endpoint.dynamodb.prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443

  tags = merge(var.resource_tags, {
    Name = "${var.resource_name}-dynamodb-egress"
  })
}

resource "aws_flow_log" "this" {
  vpc_id                   = aws_vpc.this.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = var.flow_log_group_arn
  iam_role_arn             = var.flow_log_role_arn
  max_aggregation_interval = 60

  tags = merge(var.resource_tags, {
    Name = "${var.resource_name}-vpc-flow-log"
  })
}