##### Tagging #####
variable "resource_name" {
  description = "Base name for WAF resources"
  type        = string
}

variable "resource_tags" {
  description = "Tags applied to WAF resources"
  type        = map(string)
  default     = {}
}

##### Rate Limiting #####
# variable "api_gateway_stage_arn" {
#   description = "ARN of the API Gateway stage protected by WAF"
#   type        = string
# }

variable "rate_limit" {
  description = "Maximum requests per IP address within the evaluation window"
  type        = number
  default     = 1000

  validation {
    condition     = var.rate_limit >= 10
    error_message = "WAF rate limit must be at least 10."
  }
}

##### Logging #####
variable "log_group_arn" {
  description = "ARN of the CloudWatch log group for WAF logging"
  type        = string
}
