data "aws_iam_policy_document" "tfstate_kms" {
  statement {
    sid    = "EnableIAMPermissions"
    effect = "Allow"

    principals {
      type = "AWS"
      identifiers = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
      ]
    }

    actions   = ["kms:*"]
    resources = ["*"]
  }
}

module "kms" {
  source = "../modules/kms"

  key_name    = "${module.labels.id}-tfstate"
  description = "KMS key for Terraform state encryption"
  key_policy  = data.aws_iam_policy_document.tfstate_kms.json

  resource_tags = {
    Purpose            = "terraform-state-encryption"
    DataClassification = "confidential"
  }
}