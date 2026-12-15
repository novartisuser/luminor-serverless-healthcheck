variable "resource_name" {
  description = "Base name for VPC resources"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "private_subnets" {
  description = "Map of availability zones to private subnet CIDR blocks"
  type        = map(string)
}

variable "resource_tags" {
  description = "Additional tags for VPC resources"
  type        = map(string)
  default     = {}
}

variable "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table accessible through the VPC endpoint"
  type        = string
}

variable "flow_log_group_arn" {
  description = "ARN of the CloudWatch log group for VPC Flow Logs"
  type        = string
}

variable "flow_log_role_arn" {
  description = "ARN of the IAM role used by VPC Flow Logs"
  type        = string
}

variable "lambda_execution_role_arn" {
  description = "ARN of the Lambda execution role allowed to access DynamoDB"
  type        = string
}