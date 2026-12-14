data "aws_caller_identity" "current" {}

########### Access logging bucket ###########

module "access_logs_bucket" {
  #checkov:skip=CKV_AWS_145: SSE-S3 is used for S3 server access log delivery.
  source = "../modules/s3"

  bucket_name = "${module.labels.id}-access-logs-${data.aws_caller_identity.current.account_id}"

  sse_algorithm           = "AES256"
  enable_access_logging   = false
  enable_eventbridge      = false
  expiration_days         = 90
  noncurrent_version_days = 30

  log_source_bucket_arn = "arn:aws:s3:::${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}"

  resource_tags = {
    Purpose            = "s3-access-logging"
    DataClassification = "confidential"
  }
}

########### Terraform state bucket ###########

module "tfstate_bucket" {
  source = "../modules/s3"

  bucket_name = "${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}"

  sse_algorithm           = "aws:kms"
  kms_key_arn             = module.kms.key_arn
  enable_access_logging   = false
  logging_bucket_name     = module.access_logs_bucket.bucket_name
  enable_eventbridge      = true
  noncurrent_version_days = 365

  resource_tags = {
    Purpose            = "terraform-state"
    DataClassification = "confidential"
  }

  depends_on = [
    module.access_logs_bucket
  ]
}

########### New access logging bucket ###########

module "new_access_logs_bucket" {
  #checkov:skip=CKV_AWS_145: SSE-S3 is used for S3 server access log delivery.
  source = "../modules/s3"

  bucket_name = "shared-health-check-access-logs-${data.aws_caller_identity.current.account_id}"

  sse_algorithm           = "AES256"
  enable_access_logging   = false
  enable_eventbridge      = false
  expiration_days         = 90
  noncurrent_version_days = 30

  log_source_bucket_arn = "arn:aws:s3:::shared-health-check-tfstate-${data.aws_caller_identity.current.account_id}"

  resource_tags = {
    Purpose            = "s3-access-logging"
    DataClassification = "confidential"
  }
}

########### New Terraform state bucket ###########

module "new_tfstate_bucket" {
  source = "../modules/s3"

  bucket_name = "shared-health-check-tfstate-${data.aws_caller_identity.current.account_id}"

  sse_algorithm           = "aws:kms"
  kms_key_arn             = module.kms.key_arn
  enable_access_logging   = true
  logging_bucket_name     = module.new_access_logs_bucket.bucket_name
  enable_eventbridge      = true
  noncurrent_version_days = 365

  resource_tags = {
    Purpose            = "terraform-state"
    DataClassification = "confidential"
  }

  depends_on = [
    module.new_access_logs_bucket
  ]
}