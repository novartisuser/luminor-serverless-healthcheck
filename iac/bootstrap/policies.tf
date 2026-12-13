data "aws_iam_policy_document" "terraform_state" {
  for_each = var.environments

  statement {
    sid     = "ListStateBucket"
    effect  = "Allow"
    actions = ["s3:ListBucket"]

    resources = [
      module.tfstate_bucket.bucket_arn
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