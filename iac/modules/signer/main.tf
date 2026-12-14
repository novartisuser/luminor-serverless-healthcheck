resource "aws_signer_signing_profile" "this" {
  name        = replace("${var.resource_name}-signer", "-", "_")
  platform_id = "AWSLambda-SHA384-ECDSA"

  signature_validity_period {
    value = var.signature_validity_days
    type  = "DAYS"
  }

  tags = merge(var.resource_tags, {
    Name    = "${var.resource_name}-signer"
    Purpose = "lambda-code-signing"
  })
}