variable "resource_name" {
  description = "Prefix used for resource naming"
  type        = string
}

variable "retention_in_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 30
}

variable "kms_key_arn" {
  description = "ARN of the customer-managed KMS key for log encryption"
  type        = string
}

variable "resource_tags" {
  description = "Tags applied to CloudWatch resources"
  type        = map(string)
  default     = {}
}