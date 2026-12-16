##### Tagging #####
variable "resource_name" {
  description = "Prefix used for resource naming"
  type        = string
}

variable "resource_tags" {
  description = "Tags applied to DynamoDB resources"
  type        = map(string)
  default     = {}
}

##### Encryption #####
variable "kms_key_arn" {
  description = "ARN of the customer-managed KMS key"
  type        = string
}

##### Deletion Protection #####
variable "deletion_protection_enabled" {
  description = "Enable DynamoDB table deletion protection"
  type        = bool
  default     = true
}
