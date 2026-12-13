resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  tags = {
    Name    = "${module.labels.id}-github-oidc"
    Purpose = "github-actions-authentication"
  }
}