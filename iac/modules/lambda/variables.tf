##### Tagging #####
variable "resource_name" {
  description = "Prefix used for resource naming"
  type        = string
}

variable "resource_tags" {
  description = "Tags applied to Lambda resources"
  type        = map(string)
  default     = {}
}

##### IAM #####
variable "execution_role_arn" {
  description = "ARN of the Lambda execution role"
  type        = string
}

##### Lambda Configuration #####
variable "runtime" {
  description = "Lambda runtime"
  type        = string
  default     = "python3.13"
}

variable "memory_size" {
  description = "Lambda memory allocation in MB"
  type        = number
  default     = 128
}

variable "timeout" {
  description = "Lambda execution timeout in seconds"
  type        = number
  default     = 10
}

variable "reserved_concurrent_executions" {
  description = "Maximum concurrent Lambda executions"
  type        = number
  default     = 10
}

##### Lambda Deployment Artifact #####
# variable "package_path" {
#   description = "Path to the Lambda deployment ZIP package"
#   type        = string
# }

variable "package_bucket" {
  description = "S3 bucket containing the signed Lambda package"
  type        = string
}

variable "package_key" {
  description = "S3 object key of the signed Lambda package"
  type        = string
}

variable "package_version" {
  description = "S3 object version of the signed Lambda package"
  type        = string
}

variable "package_hash" {
  description = "Base64-encoded SHA256 hash of the Lambda package"
  type        = string
}

variable "signing_profile_version_arn" {
  description = "Trusted AWS Signer profile version ARN"
  type        = string
}

##### Encryption #####
variable "kms_key_arn" {
  description = "ARN of the KMS key for Lambda environment encryption"
  type        = string
}

##### DynamoDB #####
variable "dynamodb_table_name" {
  description = "Name of the DynamoDB request table"
  type        = string
}

##### Networking #####
variable "subnet_ids" {
  description = "Private subnet IDs for Lambda VPC connectivity"
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security group IDs attached to Lambda"
  type        = list(string)
}

##### Logging #####
variable "log_group_name" {
  description = "Name of the CloudWatch log group"
  type        = string
}
