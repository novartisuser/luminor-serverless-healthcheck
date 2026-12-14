variable "resource_name" {
  description = "Base name for API Gateway resources"
  type        = string
}

variable "environment" {
  description = "API Gateway deployment stage"
  type        = string
}

variable "lambda_function_name" {
  description = "Name of the Lambda function"
  type        = string
}

variable "lambda_alias_name" {
  description = "Lambda alias to invoke"
  type        = string
}

variable "lambda_invoke_arn" {
  description = "Invocation ARN of the Lambda alias"
  type        = string
}

variable "access_log_group_arn" {
  description = "CloudWatch log group ARN for API Gateway access logs"
  type        = string
}

variable "throttling_rate_limit" {
  description = "Steady-state API request rate per second"
  type        = number
  default     = 5
}

variable "throttling_burst_limit" {
  description = "Maximum API request burst capacity"
  type        = number
  default     = 10
}

variable "resource_tags" {
  description = "Tags to apply to API Gateway resources"
  type        = map(string)
  default     = {}
}