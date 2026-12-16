##### Tagging #####
variable "resource_vars" {
  description = "Common resource naming configuration"

  type = object({
    appname     = string
    region      = string
    environment = string
    attributes  = list(string)
    label_order = list(string)
  })
}

##### Networking #####
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "private_subnets" {
  description = "Private subnet CIDRs by availability zone"
  type        = map(string)
}

##### CloudWatch #####
variable "log_retention_days" {
  description = "CloudWatch log retention period"
  type        = number
  default     = 365
}

##### DynamoDB #####
variable "deletion_protection_enabled" {
  description = "Enable DynamoDB deletion protection"
  type        = bool
  default     = true
}

##### Lambda Configuration #####
variable "lambda_memory_size" {
  description = "Lambda memory allocation in MB"
  type        = number
}

variable "lambda_timeout" {
  description = "Lambda execution timeout in seconds"
  type        = number
}

variable "lambda_reserved_concurrency" {
  description = "Maximum concurrent Lambda executions"
  type        = number
}

##### Lambda Deployment Artifact #####
# Supplied by the deployment workflow.
variable "lambda_package_bucket" {
  description = "S3 bucket containing the signed Lambda package"
  type        = string
}

variable "lambda_package_key" {
  description = "S3 object key of the signed Lambda package"
  type        = string
}

variable "lambda_package_version" {
  description = "S3 object version of the signed Lambda package"
  type        = string
}

variable "lambda_package_hash" {
  description = "Base64-encoded SHA256 hash of the Lambda package"
  type        = string
}

variable "signing_profile_version_arn" {
  description = "Trusted Lambda signing profile version ARN"
  type        = string
}

##### API Gateway #####
variable "api_throttling_rate_limit" {
  description = "Steady-state API request rate per second"
  type        = number
}

variable "api_throttling_burst_limit" {
  description = "Maximum API request burst capacity"
  type        = number
}

##### WAF #####
variable "waf_rate_limit" {
  description = "WAF request rate limit per IP address over five minutes"
  type        = number
}
