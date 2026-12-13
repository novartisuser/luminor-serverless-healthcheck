provider "aws" {
  region = var.resource_vars.region

  default_tags {
    tags = module.labels.tags
  }
}