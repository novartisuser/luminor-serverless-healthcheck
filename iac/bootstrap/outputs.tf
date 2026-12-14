output "tfstate_bucket_name" {
  description = "Terraform state bucket name"
  value       = module.new_tfstate_bucket.bucket_name
}

output "github_oidc_provider_arn" {
  description = "GitHub OIDC provider ARN"
  value       = aws_iam_openid_connect_provider.github.arn
}

output "github_deployment_role_arns" {
  description = "GitHub deployment role ARNs by environment"
  value = {
    for environment, role in aws_iam_role.new_github_deploy :
    environment => role.arn
  }
}

output "tfstate_kms_key_arn" {
  description = "KMS key ARN for Terraform state encryption"
  value       = module.kms.key_arn
}