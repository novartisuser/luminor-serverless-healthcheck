resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  tags = {
    Name    = "${module.labels.id}-github-oidc"
    Purpose = "github-actions-authentication"
  }
}

module "deployment_labels" {
  source   = "../modules/labels"
  for_each = var.environments

  ##### Tagging #####
  enabled     = true
  appname     = var.resource_vars.appname
  region      = var.resource_vars.region
  environment = each.key
  attributes  = var.resource_vars.attributes
  label_order = var.resource_vars.label_order
}

data "aws_iam_policy_document" "github_assume_role" {
  for_each = var.environments

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${split("/", var.github_repository)[0]}@${var.github_owner_id}/${split("/", var.github_repository)[1]}@${var.github_repository_id}:environment:${each.key}"]
    }
  }
}

resource "aws_iam_role" "github_deploy" {
  for_each = var.environments

  name               = "${module.deployment_labels[each.key].id}-deploy-role"
  assume_role_policy = data.aws_iam_policy_document.github_assume_role[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-deploy-role"
    Purpose = "github-actions-deployment"
  })
}

data "aws_iam_policy_document" "terraform_state" {
  for_each = var.environments

  statement {
    sid     = "ListStateBucket"
    effect  = "Allow"
    actions = ["s3:ListBucket"]

    resources = [module.tfstate_bucket.bucket_arn]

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
      "${module.tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate"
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
      "${module.tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate.tflock"
    ]
  }

  statement {
    sid    = "UseTerraformStateKMSKey"
    effect = "Allow"

    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]

    resources = [module.kms.key_arn]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["s3.${var.resource_vars.region}.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:EncryptionContext:aws:s3:arn"

      values = [
        "${module.tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate",
        "${module.tfstate_bucket.bucket_arn}/${each.key}/terraform.tfstate.tflock"
      ]
    }
  }
}

resource "aws_iam_policy" "terraform_state" {
  for_each = var.environments

  name        = "${module.deployment_labels[each.key].id}-tfstate-policy"
  description = "Terraform state access for ${each.key}"
  policy      = data.aws_iam_policy_document.terraform_state[each.key].json

  tags = module.deployment_labels[each.key].tags
}

resource "aws_iam_role_policy_attachment" "terraform_state" {
  for_each = var.environments

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.terraform_state[each.key].arn
}


data "aws_iam_policy_document" "lambda_artifacts" {
  for_each = var.environments

  statement {
    sid    = "InspectArtifactBucket"
    effect = "Allow"

    actions = [
      "s3:GetBucketLocation",
      "s3:GetBucketVersioning",
      "s3:ListBucket"
    ]

    resources = [
      module.artifact_bucket[each.key].bucket_arn
    ]
  }

  statement {
    sid    = "ManageUnsignedArtifacts"
    effect = "Allow"

    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:GetObjectVersion"
    ]

    resources = [
      "${module.artifact_bucket[each.key].bucket_arn}/unsigned/*"
    ]
  }

  statement {
    sid    = "AccessSignedArtifacts"
    effect = "Allow"

    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:GetObjectVersion"
    ]

    resources = [
      "${module.artifact_bucket[each.key].bucket_arn}/signed/*"
    ]
  }

  statement {
    sid    = "StartSigningJob"
    effect = "Allow"

    actions = [
      "signer:StartSigningJob",
      "signer:GetSigningProfile"
    ]

    resources = [
      module.signer[each.key].profile_arn
    ]
  }

  statement {
    sid    = "DescribeSigningJob"
    effect = "Allow"

    actions = [
      "signer:DescribeSigningJob"
    ]

    resources = [
      "arn:aws:signer:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:/signing-jobs/*"
    ]
  }

  statement {
    sid    = "UseArtifactKMSKey"
    effect = "Allow"

    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]

    resources = [
      module.artifact_kms[each.key].key_arn
    ]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"

      values = [
        "s3.${var.resource_vars.region}.amazonaws.com"
      ]
    }

    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:s3:arn"

      values = [
        "${module.artifact_bucket[each.key].bucket_arn}/unsigned/*",
        "${module.artifact_bucket[each.key].bucket_arn}/signed/*"
      ]
    }
  }
}

resource "aws_iam_policy" "lambda_artifacts" {
  for_each = var.environments

  name        = "${module.deployment_labels[each.key].id}-artifacts-policy"
  description = "Permissions for Lambda artifact storage and code signing"
  policy      = data.aws_iam_policy_document.lambda_artifacts[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Purpose = "lambda-artifact-management"
  })
}

resource "aws_iam_role_policy_attachment" "lambda_artifacts" {
  for_each = var.environments

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.lambda_artifacts[each.key].arn
}
