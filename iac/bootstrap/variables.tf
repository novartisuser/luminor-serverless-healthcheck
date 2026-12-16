##### Tagging #####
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

##### GitHub Configuration #####
variable "github_repository" {
  description = "GitHub repository in owner/repository format"
  type        = string
}

variable "github_owner_id" {
  description = "Immutable GitHub repository owner ID"
  type        = string
}

variable "github_repository_id" {
  description = "Immutable GitHub repository ID"
  type        = string
}

##### Deployment Environments #####
variable "environments" {
  description = "Deployment environments"
  type        = set(string)
}
