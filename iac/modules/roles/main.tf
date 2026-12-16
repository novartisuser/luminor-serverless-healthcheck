data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# Lambda execution role

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name                 = "${var.resource_name}-lambda-role"
  assume_role_policy   = data.aws_iam_policy_document.lambda_assume_role.json
  permissions_boundary = var.lambda_permissions_boundary_arn

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-lambda-role"
    Purpose = "lambda-execution"
  })
}

data "aws_iam_policy_document" "lambda" {
  statement {
    sid    = "WriteDynamoDBRequests"
    effect = "Allow"

    actions = [
      "dynamodb:PutItem"
    ]

    resources = [
      var.dynamodb_table_arn
    ]
  }

  statement {
    sid    = "DecryptDynamoDBTableKey"
    effect = "Allow"

    actions = ["kms:Decrypt"]

    resources = [
      var.application_kms_key_arn
    ]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["dynamodb.${data.aws_region.current.region}.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:dynamodb:tableName"
      values   = ["${var.resource_name}-requests-db"]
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
      "${trimsuffix(var.lambda_log_group_arn, ":*")}:log-stream:*"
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
      values   = [data.aws_region.current.region]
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
      values   = [data.aws_region.current.region]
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
      values   = [data.aws_region.current.region]
    }
  }

  statement {
    sid    = "DenyNetworkInterfaceAccessFromFunctionCode"
    effect = "Deny"

    actions = [
      "ec2:CreateNetworkInterface",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeSubnets",
      "ec2:DeleteNetworkInterface",
      "ec2:AssignPrivateIpAddresses",
      "ec2:UnassignPrivateIpAddresses"
    ]

    resources = ["*"]

    condition {
      test     = "ArnEquals"
      variable = "lambda:SourceFunctionArn"
      values   = [var.lambda_function_arn]
    }
  }
}

resource "aws_iam_policy" "lambda" {
  name        = "${var.resource_name}-lambda-policy"
  description = "Permissions for Lambda execution"
  policy      = data.aws_iam_policy_document.lambda.json

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-lambda-policy"
    Purpose = "lambda-execution"
  })
}

resource "aws_iam_role_policy_attachment" "lambda" {
  role       = aws_iam_role.lambda.name
  policy_arn = aws_iam_policy.lambda.arn
}

# VPC Flow Logs role

data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:ec2:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"
      ]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  name                 = "${var.resource_name}-flow-log-role"
  assume_role_policy   = data.aws_iam_policy_document.flow_logs_assume_role.json
  permissions_boundary = var.flow_logs_permissions_boundary_arn

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-flow-log-role"
    Purpose = "vpc-flow-logs"
  })
}

data "aws_iam_policy_document" "flow_logs" {
  statement {
    sid    = "WriteVPCFlowLogs"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]

    resources = [
      "${trimsuffix(var.flow_log_group_arn, ":*")}:log-stream:*"
    ]
  }

  statement {
    sid    = "DescribeFlowLogStreams"
    effect = "Allow"

    actions = [
      "logs:DescribeLogStreams"
    ]

    resources = [
      trimsuffix(var.flow_log_group_arn, ":*"),
      "${trimsuffix(var.flow_log_group_arn, ":*")}:*"
    ]
  }

  statement {
    sid    = "DescribeLogGroups"
    effect = "Allow"

    actions = [
      "logs:DescribeLogGroups"
    ]

    resources = ["*"]
  }
}

resource "aws_iam_policy" "flow_logs" {
  name        = "${var.resource_name}-flow-log-policy"
  description = "Permissions for VPC Flow Logs delivery"
  policy      = data.aws_iam_policy_document.flow_logs.json

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-flow-log-policy"
    Purpose = "vpc-flow-logs"
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs" {
  role       = aws_iam_role.flow_logs.name
  policy_arn = aws_iam_policy.flow_logs.arn
}
