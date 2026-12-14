moved {
  from = module.new_access_logs_bucket
  to   = module.access_logs_bucket
}

moved {
  from = module.new_tfstate_bucket
  to   = module.tfstate_bucket
}

moved {
  from = aws_iam_role.new_github_deploy
  to   = aws_iam_role.github_deploy
}

moved {
  from = aws_iam_policy.new_terraform_state
  to   = aws_iam_policy.terraform_state
}

moved {
  from = aws_iam_role_policy_attachment.new_terraform_state
  to   = aws_iam_role_policy_attachment.terraform_state
}