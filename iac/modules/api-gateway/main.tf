resource "aws_api_gateway_rest_api" "this" {
  name           = "${var.resource_name}-api"
  description    = "Health check REST API"
  api_key_source = "HEADER"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-api"
    Purpose = "health-check-api"
  })
}

resource "aws_api_gateway_resource" "health" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "health"
}

resource "aws_api_gateway_model" "request" {
  rest_api_id  = aws_api_gateway_rest_api.this.id
  name         = "HealthCheckRequest"
  description  = "Health check request schema"
  content_type = "application/json"

  schema = jsonencode({
    "$schema" = "http://json-schema.org/draft-04/schema#"
    title     = "HealthCheckRequest"
    type      = "object"
    required  = ["payload"]

    properties = {
      payload = {}
    }
  })
}

resource "aws_api_gateway_request_validator" "this" {
  name                        = "${var.resource_name}-request-validator"
  rest_api_id                 = aws_api_gateway_rest_api.this.id
  validate_request_body       = true
  validate_request_parameters = false
}

resource "aws_api_gateway_method" "health" {
  rest_api_id          = aws_api_gateway_rest_api.this.id
  resource_id          = aws_api_gateway_resource.health.id
  http_method          = "POST"
  authorization        = "NONE"
  api_key_required     = true
  request_validator_id = aws_api_gateway_request_validator.this.id

  request_models = {
    "$default" = aws_api_gateway_model.request.name
  }
}

resource "aws_api_gateway_integration" "lambda" {
  rest_api_id             = aws_api_gateway_rest_api.this.id
  resource_id             = aws_api_gateway_resource.health.id
  http_method             = aws_api_gateway_method.health.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = var.lambda_invoke_arn
}

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_rest_api.this.endpoint_configuration,
      aws_api_gateway_resource.health.path,
      aws_api_gateway_model.request.schema,
      aws_api_gateway_request_validator.this.validate_request_body,
      aws_api_gateway_request_validator.this.validate_request_parameters,
      aws_api_gateway_method.health.http_method,
      aws_api_gateway_method.health.authorization,
      aws_api_gateway_method.health.api_key_required,
      aws_api_gateway_method.health.request_models,
      aws_api_gateway_method.health.request_validator_id,
      aws_api_gateway_integration.lambda.type,
      aws_api_gateway_integration.lambda.integration_http_method,
      aws_api_gateway_integration.lambda.uri
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.lambda
  ]
}

resource "aws_cloudwatch_log_group" "execution" {
  name              = "API-Gateway-Execution-Logs_${aws_api_gateway_rest_api.this.id}/${var.environment}"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-api-execution-logs"
    Purpose = "api-gateway-execution-logging"
  })
}

resource "aws_api_gateway_stage" "this" {
  #checkov:skip=CKV_AWS_120: Caching is disabled because every POST request must be processed and persisted in DynamoDB.
  #checkov:skip=CKV2_AWS_51: Backend client certificates are not applicable to native Lambda proxy integration.

  rest_api_id           = aws_api_gateway_rest_api.this.id
  deployment_id         = aws_api_gateway_deployment.this.id
  stage_name            = var.environment
  xray_tracing_enabled  = true
  cache_cluster_enabled = false

  access_log_settings {
    destination_arn = trimsuffix(var.access_log_group_arn, ":*")

    format = jsonencode({
      requestId         = "$context.requestId"
      extendedRequestId = "$context.extendedRequestId"
      sourceIp          = "$context.identity.sourceIp"
      requestTime       = "$context.requestTime"
      httpMethod        = "$context.httpMethod"
      resourcePath      = "$context.resourcePath"
      status            = "$context.status"
      responseLength    = "$context.responseLength"
      responseLatency   = "$context.responseLatency"
    })
  }

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-api-stage"
    Purpose = "api-deployment-stage"
  })

  depends_on = [aws_cloudwatch_log_group.execution]
}

resource "aws_api_gateway_method_settings" "this" {
  #checkov:skip=CKV_AWS_225: Every POST request must invoke Lambda and create a unique DynamoDB record.

  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "*/*"

  settings {
    metrics_enabled        = true
    logging_level          = "ERROR"
    data_trace_enabled     = false
    caching_enabled        = false
    throttling_rate_limit  = var.throttling_rate_limit
    throttling_burst_limit = var.throttling_burst_limit
  }
}

resource "aws_api_gateway_api_key" "this" {
  name        = "${var.resource_name}-api-key"
  description = "API key for health check requests"
  enabled     = true

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-api-key"
    Purpose = "api-access-control"
  })
}

resource "aws_api_gateway_usage_plan" "this" {
  name        = "${var.resource_name}-usage-plan"
  description = "Health check API usage plan"

  api_stages {
    api_id = aws_api_gateway_rest_api.this.id
    stage  = aws_api_gateway_stage.this.stage_name
  }

  throttle_settings {
    rate_limit  = var.throttling_rate_limit
    burst_limit = var.throttling_burst_limit
  }

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-usage-plan"
    Purpose = "api-throttling"
  })
}

resource "aws_api_gateway_usage_plan_key" "this" {
  key_id        = aws_api_gateway_api_key.this.id
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.this.id
}

resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_function_name
  qualifier     = var.lambda_alias_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/${var.environment}/POST/health"
}