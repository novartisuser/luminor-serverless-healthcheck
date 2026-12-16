##### Tagging #####
variable "resource_name" {
  description = "Base name for API Gateway resources"
  type        = string
}

variable "environment" {
  description = "API Gateway deployment stage"
  type        = string
}

variable "resource_tags" {
  description = "Tags to apply to API Gateway resources"
  type        = map(string)
  default     = {}
}

##### Lambda Integration #####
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

##### Logging #####
variable "access_log_group_arn" {
  description = "CloudWatch log group ARN for API Gateway access logs"
  type        = string
}

variable "log_retention_days" {
  description = "Retention period for API Gateway execution logs in days"
  type        = number
  default     = 365

  validation {
    condition     = var.log_retention_days >= 365
    error_message = "Log retention must be at least 365 days."
  }
}

##### Throttling #####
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

##### Encryption #####
variable "kms_key_arn" {
  description = "KMS key ARN for API Gateway execution log encryption"
  type        = string
}
