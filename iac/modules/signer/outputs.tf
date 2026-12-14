output "profile_name" {
  description = "Name of the signing profile"
  value       = aws_signer_signing_profile.this.name
}

output "profile_arn" {
  description = "ARN of the signing profile"
  value       = aws_signer_signing_profile.this.arn
}

output "profile_version_arn" {
  description = "Version ARN of the signing profile"
  value       = aws_signer_signing_profile.this.version_arn
}