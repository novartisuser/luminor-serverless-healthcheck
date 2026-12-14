output "lambda_execution_role_arn" {
  description = "ARN of the Lambda execution role"
  value       = aws_iam_role.lambda.arn

  depends_on = [
    aws_iam_role_policy_attachment.lambda
  ]
}

output "flow_log_role_arn" {
  description = "ARN of the VPC Flow Logs role"
  value       = aws_iam_role.flow_logs.arn

  depends_on = [
    aws_iam_role_policy_attachment.flow_logs
  ]
}