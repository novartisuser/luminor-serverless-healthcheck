module "signer" {
  source   = "../modules/signer"
  for_each = var.environments

  resource_name           = module.deployment_labels[each.key].id
  signature_validity_days = 365
  resource_tags           = module.deployment_labels[each.key].tags
}