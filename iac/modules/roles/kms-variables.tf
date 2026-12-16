##### Encryption #####
variable "application_kms_key_arn" {
  description = "ARN of the environment application KMS key used by DynamoDB"
  type        = string
}
