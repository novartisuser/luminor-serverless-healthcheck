##### Tagging #####
variable "enabled" {
  description = "Enable labels module"
  type        = bool
  default     = true
}

variable "appname" {
  description = "Application name"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "attributes" {
  description = "Additional resource attributes"
  type        = list(string)
  default     = []
}

variable "label_order" {
  description = "Order of resource labels"
  type        = list(string)
}
