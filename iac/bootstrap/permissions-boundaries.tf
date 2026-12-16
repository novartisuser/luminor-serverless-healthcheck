data "aws_iam_policy_document" "lambda_boundary" {
  for_each = toset(var.environments)

  statement {
    sid    = "WriteDynamoDBRequests"
    effect = "Allow"

    actions = [
      "dynamodb:PutItem"
    ]

    resources = [
      "arn:aws:dynamodb:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:table/${module.deployment_labels[each.key].id}-requests-db"
    ]
  }

  # The application CMK is created after bootstrap; require its ownership tags
  # and the DynamoDB service and table context to scope the key ARN pattern.
  statement {
    sid    = "DecryptDynamoDBTableKey"
    effect = "Allow"

    actions = ["kms:Decrypt"]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["dynamodb.${var.resource_vars.region}.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:dynamodb:tableName"
      values   = ["${module.deployment_labels[each.key].id}-requests-db"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:dynamodb:subscriberId"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "WriteCloudWatchLogs"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda:log-stream:*"
    ]
  }

  statement {
    sid    = "PublishXRayTraces"
    effect = "Allow"

    actions = [
      "xray:PutTraceSegments",
      "xray:PutTelemetryRecords"
    ]

    resources = ["*"]
  }

  statement {
    sid    = "DescribeLambdaNetworkResources"
    effect = "Allow"

    actions = [
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeSubnets"
    ]

    resources = ["*"]

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }

  # Lambda VPC provisioning requires wildcard resource matching for ENI
  # permissions. Restrict the Region when present; function code is denied below.
  statement {
    sid    = "CreateLambdaNetworkInterfaces"
    effect = "Allow"

    actions = [
      "ec2:CreateNetworkInterface"
    ]

    resources = ["*"]

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }

  statement {
    sid    = "ManageLambdaNetworkInterfaces"
    effect = "Allow"

    actions = [
      "ec2:DeleteNetworkInterface",
      "ec2:AssignPrivateIpAddresses",
      "ec2:UnassignPrivateIpAddresses"
    ]

    resources = ["*"]

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }

  statement {
    sid    = "DenyNetworkAccessFromFunctionCode"
    effect = "Deny"

    actions = [
      "ec2:CreateNetworkInterface",
      "ec2:DeleteNetworkInterface",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeSubnets",
      "ec2:AssignPrivateIpAddresses",
      "ec2:UnassignPrivateIpAddresses"
    ]

    resources = ["*"]

    condition {
      test     = "ArnEquals"
      variable = "lambda:SourceFunctionArn"

      values = [
        "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda"
      ]
    }
  }
}

resource "aws_iam_policy" "lambda_boundary" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-lambda-boundary"
  description = "Maximum permissions for the environment Lambda execution role"
  policy      = data.aws_iam_policy_document.lambda_boundary[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-lambda-boundary"
    Purpose = "permissions-boundary"
  })
}

data "aws_iam_policy_document" "flow_logs_boundary" {
  for_each = toset(var.environments)

  statement {
    sid    = "WriteVPCFlowLogs"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs:log-stream:*"
    ]
  }

  statement {
    sid    = "DescribeFlowLogStreams"
    effect = "Allow"

    actions = [
      "logs:DescribeLogStreams"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs:*"
    ]
  }

  statement {
    sid    = "DescribeLogGroups"
    effect = "Allow"

    actions = [
      "logs:DescribeLogGroups"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }
}

resource "aws_iam_policy" "flow_logs_boundary" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-flow-log-boundary"
  description = "Maximum permissions for the environment VPC flow logs execution role"
  policy      = data.aws_iam_policy_document.flow_logs_boundary[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-flow-log-boundary"
    Purpose = "permissions-boundary"
  })
}
