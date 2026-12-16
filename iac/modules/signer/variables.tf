##### Tagging #####
variable "resource_name" {
  description = "Base name for the signing profile"
  type        = string
}

variable "resource_tags" {
  description = "Tags to apply to the signing profile"
  type        = map(string)
  default     = {}
}

##### Code Signing #####
variable "signature_validity_days" {
  description = "Validity period of the code signature in days"
  type        = number
  default     = 365
}
