resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.resource_name}-lambda"
  retention_in_days = var.retention_in_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-lambda-logs"
    Purpose = "lambda-logging"
  })
}

resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "${var.resource_name}-vpc-flow-logs"
  retention_in_days = var.retention_in_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-vpc-flow-logs"
    Purpose = "vpc-flow-logging"
  })
}

resource "aws_cloudwatch_log_group" "api_gateway" {
  name              = "${var.resource_name}-api-gateway-logs"
  retention_in_days = var.retention_in_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-api-gateway-logs"
    Purpose = "api-gateway-logging"
  })
}

resource "aws_cloudwatch_log_group" "waf" {
  name              = "aws-waf-logs-${var.resource_name}"
  retention_in_days = var.retention_in_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.resource_tags, {
    Name    = "aws-waf-logs-${var.resource_name}"
    Purpose = "waf-logging"
  })
}