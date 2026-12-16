##### Tagging #####
variable "resource_tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}

##### Key Configuration #####
variable "key_name" {
  description = "Name of the KMS key"
  type        = string
}

variable "description" {
  description = "Description of the KMS key"
  type        = string
}

variable "key_policy" {
  description = "IAM policy document for the KMS key"
  type        = string
}
