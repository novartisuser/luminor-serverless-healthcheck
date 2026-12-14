output "tfstate_bucket_name" {
  description = "Terraform remote state bucket name"
  value       = module.tfstate_bucket.bucket_name
}

output "github_oidc_provider_arn" {
  description = "GitHub Actions OIDC provider ARN"
  value       = aws_iam_openid_connect_provider.github.arn
}

output "github_deployment_role_arns" {
  description = "GitHub Actions deployment role ARNs by environment"
  value = {
    for environment, role in aws_iam_role.github_deploy :
    environment => role.arn
  }
}

output "tfstate_kms_key_arn" {
  description = "KMS key ARN for Terraform state encryption"
  value       = module.kms.key_arn
}

output "signing_profile_names" {
  description = "Lambda signing profile names by environment"
  value = {
    for env, signer in module.signer :
    env => signer.profile_name
  }
}

output "signing_profile_arns" {
  description = "Lambda signing profile ARNs by environment"
  value = {
    for env, signer in module.signer :
    env => signer.profile_arn
  }
}

output "signing_profile_version_arns" {
  description = "Lambda signing profile version ARNs by environment"
  value = {
    for env, signer in module.signer :
    env => signer.profile_version_arn
  }
}

output "artifact_bucket_names" {
  description = "Lambda artifact bucket names by environment"
  value = {
    for env, bucket in module.artifact_bucket :
    env => bucket.bucket_name
  }
}

output "artifact_bucket_arns" {
  description = "Lambda artifact bucket ARNs by environment"
  value = {
    for env, bucket in module.artifact_bucket :
    env => bucket.bucket_arn
  }
}

output "artifact_kms_key_arns" {
  description = "Lambda artifact encryption KMS key ARNs by environment"
  value = {
    for env, kms in module.artifact_kms :
    env => kms.key_arn
  }
}