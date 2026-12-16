##### Tagging #####
variable "resource_name" {
  description = "Prefix used for resource naming"
  type        = string
}

variable "resource_tags" {
  description = "Tags applied to CloudWatch resources"
  type        = map(string)
  default     = {}
}

##### Logging #####
variable "retention_in_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 365

  validation {
    condition     = var.retention_in_days >= 365
    error_message = "CloudWatch log retention must be at least 365 days."
  }
}

##### Encryption #####
variable "kms_key_arn" {
  description = "ARN of the customer-managed KMS key for log encryption"
  type        = string
}
