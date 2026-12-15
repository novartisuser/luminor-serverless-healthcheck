output "api_id" {
  description = "ID of the REST API"
  value       = aws_api_gateway_rest_api.this.id
}

output "api_execution_arn" {
  description = "Execution ARN of the REST API"
  value       = aws_api_gateway_rest_api.this.execution_arn
}

output "stage_name" {
  description = "API Gateway deployment stage"
  value       = aws_api_gateway_stage.this.stage_name
}

output "invoke_url" {
  description = "Base invocation URL of the API Gateway stage"
  value       = aws_api_gateway_stage.this.invoke_url
}

output "health_endpoint_url" {
  description = "Complete health check endpoint URL"
  value       = "${aws_api_gateway_stage.this.invoke_url}/health"
}

output "api_key_id" {
  description = "ID of the API Gateway API key"
  value       = aws_api_gateway_api_key.this.id
}

output "usage_plan_id" {
  description = "ID of the API Gateway usage plan"
  value       = aws_api_gateway_usage_plan.this.id
}

output "stage_arn" {
  description = "ARN of the API Gateway stage"
  value       = aws_api_gateway_stage.this.arn
}