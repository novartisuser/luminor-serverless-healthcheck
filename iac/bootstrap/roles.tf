module "deployment_labels" {
  source   = "../modules/labels"
  for_each = var.environments

  enabled     = true
  appname     = var.resource_vars.appname
  region      = var.resource_vars.region
  attributes  = var.resource_vars.attributes
  environment = each.key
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
      values   = ["repo:${var.github_repository}:environment:${each.key}"]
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