output "resource_name" {
  description = "Environment resource naming prefix"
  value       = module.labels.id
}

output "vpc_id" {
  description = "ID of the environment VPC"
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.vpc.private_subnet_ids
}

output "lambda_security_group_id" {
  description = "Security group attached to Lambda"
  value       = module.vpc.lambda_security_group_id
}

output "dynamodb_table_name" {
  description = "DynamoDB request table name"
  value       = module.dynamodb.table_name
}

output "lambda_function_name" {
  description = "Name of the Lambda function"
  value       = module.lambda.function_name
}

output "lambda_function_version" {
  description = "Published Lambda version"
  value       = module.lambda.function_version
}

output "lambda_alias_arn" {
  description = "ARN of the active Lambda alias"
  value       = module.lambda.alias_arn
}

output "application_kms_key_arn" {
  description = "ARN of the application KMS key"
  value       = module.kms.key_arn
}

output "api_id" {
  description = "ID of the health check REST API"
  value       = module.api_gateway.api_id
}

output "health_endpoint_url" {
  description = "Health check API endpoint URL"
  value       = module.api_gateway.health_endpoint_url
}

output "api_key_id" {
  description = "ID of the health check API key"
  value       = module.api_gateway.api_key_id
}

output "api_usage_plan_id" {
  description = "ID of the API Gateway usage plan"
  value       = module.api_gateway.usage_plan_id
}

output "waf_web_acl_id" {
  description = "ID of the WAF Web ACL"
  value       = module.waf.web_acl_id
}

output "waf_web_acl_arn" {
  description = "ARN of the WAF Web ACL"
  value       = module.waf.web_acl_arn
}