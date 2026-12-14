output "function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.this.arn
}

output "function_version" {
  description = "Published Lambda function version"
  value       = aws_lambda_function.this.version
}

output "alias_name" {
  description = "Name of the active Lambda alias"
  value       = aws_lambda_alias.live.name
}

output "alias_arn" {
  description = "ARN of the active Lambda alias"
  value       = aws_lambda_alias.live.arn
}

output "invoke_arn" {
  description = "Invocation ARN of the Lambda alias"
  value       = aws_lambda_alias.live.invoke_arn
}