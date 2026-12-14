data "aws_iam_policy_document" "api_gateway_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["apigateway.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "api_gateway_cloudwatch" {
  name               = "${module.labels.id}-api-gateway-role"
  assume_role_policy = data.aws_iam_policy_document.api_gateway_assume_role.json

  tags = merge(module.labels.tags, {
    Name    = "${module.labels.id}-api-gateway-role"
    Purpose = "api-gateway-logging"
  })
}

data "aws_iam_policy_document" "api_gateway_cloudwatch" {
  statement {
    sid    = "APIGatewayCloudWatchLogging"
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
      "logs:PutLogEvents",
      "logs:GetLogEvents",
      "logs:FilterLogEvents"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }
}

resource "aws_iam_policy" "api_gateway_cloudwatch" {
  name        = "${module.labels.id}-api-gateway-policy"
  description = "Permissions for API Gateway CloudWatch logging"
  policy      = data.aws_iam_policy_document.api_gateway_cloudwatch.json

  tags = merge(module.labels.tags, {
    Name    = "${module.labels.id}-api-gateway-policy"
    Purpose = "api-gateway-logging"
  })
}

resource "aws_iam_role_policy_attachment" "api_gateway_cloudwatch" {
  role       = aws_iam_role.api_gateway_cloudwatch.name
  policy_arn = aws_iam_policy.api_gateway_cloudwatch.arn
}

resource "aws_api_gateway_account" "this" {
  cloudwatch_role_arn = aws_iam_role.api_gateway_cloudwatch.arn

  depends_on = [
    aws_iam_role_policy_attachment.api_gateway_cloudwatch
  ]
}