locals {
  labels = {
    appname     = var.appname
    region      = var.region
    attributes  = join("-", var.attributes)
    environment = var.environment
  }

  id = var.enabled ? lower(join("-", compact([
    for label in var.label_order : local.labels[label]
  ]))) : ""

  tags = var.enabled ? {
    Application = var.appname
    Environment = var.environment
    Region      = var.region
    ManagedBy   = "Terraform"
  } : {}
}