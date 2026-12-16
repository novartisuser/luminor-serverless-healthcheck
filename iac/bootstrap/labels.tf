module "labels" {
  source = "../modules/labels"

  ##### Tagging #####
  enabled     = true
  appname     = var.resource_vars.appname
  region      = var.resource_vars.region
  environment = var.resource_vars.environment
  attributes  = var.resource_vars.attributes
  label_order = var.resource_vars.label_order
}
