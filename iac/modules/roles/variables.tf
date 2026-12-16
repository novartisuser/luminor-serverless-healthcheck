##### Tagging #####
variable "resource_name" {
  description = "Prefix used for resource naming"
  type        = string
}

variable "resource_tags" {
  description = "Tags applied to IAM resources"
  type        = map(string)
  default     = {}
}

##### DynamoDB #####
variable "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table accessed by Lambda"
  type        = string
}

##### Logging #####
variable "lambda_log_group_arn" {
  description = "ARN of the Lambda CloudWatch log group"
  type        = string
}

variable "flow_log_group_arn" {
  description = "ARN of the VPC Flow Logs CloudWatch log group"
  type        = string
}

##### Lambda #####
variable "lambda_function_arn" {
  description = "Unqualified ARN of the Lambda function"
  type        = string
}

##### Permissions Boundaries #####
variable "lambda_permissions_boundary_arn" {
  description = "ARN of the permissions boundary for the Lambda execution role"
  type        = string
}

variable "flow_logs_permissions_boundary_arn" {
  description = "ARN of the permissions boundary for the VPC flow logs execution role"
  type        = string
}
