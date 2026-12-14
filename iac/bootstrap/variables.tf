variable "resource_vars" {
  description = "Map of tags to pass to labels module"

  type = object({
    appname     = string
    region      = string
    attributes  = list(string)
    environment = string
    label_order = list(string)
  })
}

variable "github_repository" {
  description = "GitHub repository in owner/repository format"
  type        = string
}

variable "environments" {
  description = "Deployment environments"
  type        = set(string)
}