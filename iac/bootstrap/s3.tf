data "aws_caller_identity" "current" {}

module "access_logs_bucket" {
  #checkov:skip=CKV_AWS_145: S3 server access logging destination requires SSE-S3 encryption.

  source = "../modules/s3"

  bucket_name = "${module.labels.id}-access-logs-${data.aws_caller_identity.current.account_id}"

  sse_algorithm           = "AES256"
  enable_access_logging   = false
  enable_eventbridge      = false
  expiration_days         = 90
  noncurrent_version_days = 30

  log_source_bucket_prefixes = merge(
    {
      "arn:aws:s3:::${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}" = "terraform-state/"
    },
    {
      for env in var.environments :
      "arn:aws:s3:::${module.deployment_labels[env].id}-artifacts-${data.aws_caller_identity.current.account_id}" => "lambda-artifacts/${env}/"
    }
  )

  resource_tags = merge(module.labels.tags, {
    Purpose            = "s3-access-logging"
    DataClassification = "confidential"
  })
}

module "tfstate_bucket" {
  source = "../modules/s3"

  bucket_name = "${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}"

  sse_algorithm           = "aws:kms"
  kms_key_arn             = module.kms.key_arn
  enable_access_logging   = true
  logging_bucket_name     = module.access_logs_bucket.bucket_name
  logging_target_prefix   = "terraform-state/"
  lifecycle_rule_id       = "terraform-state-retention"
  enable_eventbridge      = true
  noncurrent_version_days = 365

  resource_tags = merge(module.labels.tags, {
    Purpose            = "terraform-state"
    DataClassification = "confidential"
  })

  depends_on = [module.access_logs_bucket]
}

module "artifact_bucket" {
  source   = "../modules/s3"
  for_each = var.environments

  bucket_name = "${module.deployment_labels[each.key].id}-artifacts-${data.aws_caller_identity.current.account_id}"

  sse_algorithm           = "aws:kms"
  kms_key_arn             = module.artifact_kms[each.key].key_arn
  enable_access_logging   = true
  logging_bucket_name     = module.access_logs_bucket.bucket_name
  logging_target_prefix   = "lambda-artifacts/${each.key}/"
  lifecycle_rule_id       = "lambda-artifact-retention"
  enable_eventbridge      = false
  noncurrent_version_days = 90

  resource_tags = merge(module.deployment_labels[each.key].tags, {
    Purpose            = "lambda-artifact-storage"
    DataClassification = "confidential"
  })

  depends_on = [module.access_logs_bucket]
}