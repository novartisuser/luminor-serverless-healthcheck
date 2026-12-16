data "aws_iam_policy_document" "tfstate_kms" {
  #checkov:skip=CKV_AWS_111: KMS key policy applies only to the attached key.
  #checkov:skip=CKV_AWS_109: Account-level IAM delegation is required for key administration.
  #checkov:skip=CKV_AWS_356: KMS key policies require a wildcard resource representing the attached key.

  statement {
    sid    = "EnableIAMPermissions"
    effect = "Allow"

    principals {
      type = "AWS"
      identifiers = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
      ]
    }

    actions = [
      "kms:DescribeKey",
      "kms:GetKeyPolicy",
      "kms:PutKeyPolicy",
      "kms:UpdateKeyDescription",
      "kms:EnableKey",
      "kms:DisableKey",
      "kms:EnableKeyRotation",
      "kms:DisableKeyRotation",
      "kms:GetKeyRotationStatus",
      "kms:ScheduleKeyDeletion",
      "kms:CancelKeyDeletion",
      "kms:TagResource",
      "kms:UntagResource",
      "kms:ListResourceTags",
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:GenerateDataKey",
      "kms:CreateAlias",
      "kms:UpdateAlias",
      "kms:DeleteAlias"
    ]

    resources = ["*"]
  }
}

module "kms" {
  source = "../modules/kms"

  ##### Tagging #####
  resource_tags = {
    Purpose            = "terraform-state-encryption"
    DataClassification = "confidential"
  }

  ##### Key Configuration #####
  key_name    = "${module.labels.id}-tfstate"
  description = "KMS key for Terraform state encryption"
  key_policy  = data.aws_iam_policy_document.tfstate_kms.json
}

module "artifact_kms" {
  source   = "../modules/kms"
  for_each = var.environments

  ##### Tagging #####
  resource_tags = merge(module.deployment_labels[each.key].tags, {
    Purpose            = "lambda-artifact-encryption"
    DataClassification = "confidential"
  })

  ##### Key Configuration #####
  key_name    = "${module.deployment_labels[each.key].id}-artifacts"
  description = "KMS key for ${each.key} Lambda artifact encryption"
  key_policy  = data.aws_iam_policy_document.tfstate_kms.json
}
