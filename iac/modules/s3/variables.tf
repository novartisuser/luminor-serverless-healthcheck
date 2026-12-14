########### Common bucket configuration ###########
variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

variable "sse_algorithm" {
  description = "Server-side encryption algorithm"
  type        = string
  default     = "AES256"
}

variable "noncurrent_version_days" {
  description = "Retention period for noncurrent object versions"
  type        = number
  default     = 365
}

variable "resource_tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}


########### State bucket configuration ###########
variable "enable_access_logging" {
  description = "Enable S3 server access logging"
  type        = bool
  default     = false
}

variable "kms_key_arn" {
  description = "KMS key ARN for S3 encryption"
  type        = string
  default     = null
}

variable "logging_bucket_name" {
  description = "Destination bucket for S3 access logs"
  type        = string
  default     = null
}

variable "enable_eventbridge" {
  description = "Enable S3 EventBridge notifications"
  type        = bool
  default     = false
}

########### Logging bucket configuration ###########

variable "expiration_days" {
  description = "Number of days before current objects expire"
  type        = number
  default     = null
}

# variable "log_source_bucket_arns" {
#   description = "ARNs of buckets permitted to deliver access logs"
#   type        = list(string)
#   default     = []
# }

variable "log_source_bucket_prefixes" {
  description = "Mapping of source bucket ARNs to permitted logging destination prefixes"
  type        = map(string)
  default     = {}
}

variable "logging_target_prefix" {
  description = "Prefix for S3 access logs"
  type        = string
  default     = "terraform-state/"
}

variable "lifecycle_rule_id" {
  description = "Identifier for the S3 lifecycle rule"
  type        = string
  default     = "terraform-state-retention"
}

