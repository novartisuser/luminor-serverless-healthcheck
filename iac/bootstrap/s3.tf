data "aws_caller_identity" "current" {}

module "tfstate_bucket" {
  source = "../modules/s3"

  bucket_name         = "${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}"
  kms_key_arn         = module.kms.key_arn
  logging_bucket_name = aws_s3_bucket.access_logs.id

  resource_tags = {
    Purpose            = "terraform-state"
    DataClassification = "confidential"
  }

  depends_on = [
    aws_s3_bucket_policy.access_logs,
    aws_s3_bucket_ownership_controls.access_logs,
    aws_s3_bucket_server_side_encryption_configuration.access_logs
  ]
}