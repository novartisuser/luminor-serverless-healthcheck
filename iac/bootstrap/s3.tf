data "aws_caller_identity" "current" {}

module "tfstate_bucket" {
  source = "../modules/s3"

  bucket_name = "${module.labels.id}-tfstate-${data.aws_caller_identity.current.account_id}"
  kms_key_arn = module.kms.key_arn

  resource_tags = {
    Purpose            = "terraform-state"
    DataClassification = "confidential"
  }
}