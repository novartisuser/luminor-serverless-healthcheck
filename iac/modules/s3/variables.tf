variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

variable "resource_tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}

variable "kms_key_arn" {
  description = "KMS key ARN for S3 encryption"
  type        = string
}