data "aws_caller_identity" "current" {}

module "access_logs_bucket" {
  #checkov:skip=CKV_AWS_145: S3 server access logging destination requires SSE-S3 encryption.

  source = "../modules/s3"

  ##### Tagging #####
  bucket_name = "${module.labels.id}-access-logs-${data.aws_caller_identity.current.account_id}"
  resource_tags = merge(module.labels.tags, {
    Purpose            = "s3-access-logging"
    DataClassification = "confidential"
  })

  ##### Encryption #####
  sse_algorithm = "AES256"

  ##### Lifecycle #####
  noncurrent_version_days = 30
  expiration_days         = 90

  ##### Access Logging #####
  enable_access_logging = false
  log_source_bucket_prefixes = merge(
    {
      "arn:aws:s3:::${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}" = "terraform-state/"
    },
    {
      for env in var.environments :
      "arn:aws:s3:::${module.deployment_labels[env].id}-artifacts-${data.aws_caller_identity.current.account_id}" => "lambda-artifacts/${env}/"
    }
  )

  ##### EventBridge #####
  enable_eventbridge = false
}

module "tfstate_bucket" {
  source = "../modules/s3"

  ##### Tagging #####
  bucket_name = "${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}"
  resource_tags = merge(module.labels.tags, {
    Purpose            = "terraform-state"
    DataClassification = "confidential"
  })

  ##### Encryption #####
  sse_algorithm = "aws:kms"
  kms_key_arn   = module.kms.key_arn

  ##### Lifecycle #####
  lifecycle_rule_id       = "terraform-state-retention"
  noncurrent_version_days = 365

  ##### Access Logging #####
  enable_access_logging = true
  logging_bucket_name   = module.access_logs_bucket.bucket_name
  logging_target_prefix = "terraform-state/"

  ##### EventBridge #####
  enable_eventbridge = true

  depends_on = [module.access_logs_bucket]
}

module "artifact_bucket" {
  source   = "../modules/s3"
  for_each = var.environments

  ##### Tagging #####
  bucket_name = "${module.deployment_labels[each.key].id}-artifacts-${data.aws_caller_identity.current.account_id}"
  resource_tags = merge(module.deployment_labels[each.key].tags, {
    Purpose            = "lambda-artifact-storage"
    DataClassification = "confidential"
  })

  ##### Encryption #####
  sse_algorithm = "aws:kms"
  kms_key_arn   = module.artifact_kms[each.key].key_arn

  ##### Lifecycle #####
  lifecycle_rule_id       = "lambda-artifact-retention"
  noncurrent_version_days = 90

  ##### Access Logging #####
  enable_access_logging = true
  logging_bucket_name   = module.access_logs_bucket.bucket_name
  logging_target_prefix = "lambda-artifacts/${each.key}/"

  ##### EventBridge #####
  enable_eventbridge = false

  depends_on = [module.access_logs_bucket]
}
