resource "aws_lambda_code_signing_config" "this" {
  description = "${var.resource_name}-code-signing"

  allowed_publishers {
    signing_profile_version_arns = [
      var.signing_profile_version_arn
    ]
  }

  policies {
    untrusted_artifact_on_deployment = "Enforce"
  }

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-code-signing"
    Purpose = "lambda-code-signing"
  })
}

resource "aws_lambda_function" "this" {
  #checkov:skip=CKV_AWS_116: Lambda is invoked synchronously by API Gateway. DLQs apply to asynchronous invocations.

  function_name = "${var.resource_name}-lambda"
  description   = "Processes health check requests and stores them in DynamoDB"

  role          = var.execution_role_arn
  runtime       = var.runtime
  handler       = "handler.lambda_handler"
  architectures = ["x86_64"]

  s3_bucket         = var.package_bucket
  s3_key            = var.package_key
  s3_object_version = var.package_version
  source_code_hash  = var.package_hash

  code_signing_config_arn = aws_lambda_code_signing_config.this.arn

  memory_size                    = var.memory_size
  timeout                        = var.timeout
  reserved_concurrent_executions = var.reserved_concurrent_executions

  publish     = true
  kms_key_arn = var.kms_key_arn

  environment {
    variables = {
      DYNAMODB_TABLE_NAME = var.dynamodb_table_name
    }
  }

  vpc_config {
    subnet_ids         = var.subnet_ids
    security_group_ids = var.security_group_ids
  }

  logging_config {
    log_format = "JSON"
    log_group  = var.log_group_name
  }

  tracing_config {
    mode = "Active"
  }

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-lambda"
    Purpose = "health-check-processing"
  })
}

resource "aws_lambda_alias" "live" {
  name             = "live"
  description      = "Active deployed Lambda version"
  function_name    = aws_lambda_function.this.function_name
  function_version = aws_lambda_function.this.version
}