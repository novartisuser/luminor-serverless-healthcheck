module "new_deployment_labels" {
  source   = "../modules/labels"
  for_each = var.environments

  enabled     = true
  appname     = "health-check"
  region      = var.resource_vars.region
  attributes  = var.resource_vars.attributes
  environment = each.key
  label_order = ["environment", "appname"]
}

resource "aws_iam_role" "new_github_deploy" {
  for_each = var.environments

  name               = "${module.new_deployment_labels[each.key].id}-deploy-role"
  assume_role_policy = data.aws_iam_policy_document.github_assume_role[each.key].json

  tags = merge(module.new_deployment_labels[each.key].tags, {
    Name    = "${module.new_deployment_labels[each.key].id}-deploy-role"
    Purpose = "github-actions-deployment"
  })
}

data "aws_iam_policy_document" "new_terraform_state" {
  for_each = var.environments

  statement {
    sid     = "ListStateBucket"
    effect  = "Allow"
    actions = ["s3:ListBucket"]

    resources = [
      module.new_tfstate_bucket.bucket_arn
    ]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${each.key}/*"]
    }
  }

  statement {
    sid    = "ManageTerraformState"
    effect = "Allow"

    actions = [
      "s3:GetObject",
      "s3:PutObject"
    ]

    resources = [
      "${module.new_tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate"
    ]
  }

  statement {
    sid    = "ManageTerraformStateLock"
    effect = "Allow"

    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]

    resources = [
      "${module.new_tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate.tflock"
    ]
  }

  statement {
    sid    = "UseTerraformStateKMSKey"
    effect = "Allow"

    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]

    resources = [
      module.kms.key_arn
    ]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["s3.${var.resource_vars.region}.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:s3:arn"

      values = [
        "${module.new_tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate",
        "${module.new_tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate.tflock"
      ]
    }
  }
}

resource "aws_iam_policy" "new_terraform_state" {
  for_each = var.environments

  name        = "${module.new_deployment_labels[each.key].id}-tfstate-policy"
  description = "Terraform state access for ${each.key}"
  policy      = data.aws_iam_policy_document.new_terraform_state[each.key].json

  tags = module.new_deployment_labels[each.key].tags
}

resource "aws_iam_role_policy_attachment" "new_terraform_state" {
  for_each = var.environments

  role       = aws_iam_role.new_github_deploy[each.key].name
  policy_arn = aws_iam_policy.new_terraform_state[each.key].arn
}