module "signer" {
  source   = "../modules/signer"
  for_each = var.environments

  ##### Tagging #####
  resource_name = module.deployment_labels[each.key].id
  resource_tags = module.deployment_labels[each.key].tags

  ##### Code Signing #####
  signature_validity_days = 365
}
