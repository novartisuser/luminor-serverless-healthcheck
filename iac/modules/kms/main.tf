resource "aws_kms_key" "this" {
  description              = var.description
  deletion_window_in_days  = 30
  enable_key_rotation      = true
  key_usage                = "ENCRYPT_DECRYPT"
  customer_master_key_spec = "SYMMETRIC_DEFAULT"

  policy = var.key_policy

  lifecycle {
    prevent_destroy = true
  }

  tags = merge(var.resource_tags, {
    Name = var.key_name
  })
}

resource "aws_kms_alias" "this" {
  name          = "alias/${var.key_name}"
  target_key_id = aws_kms_key.this.key_id
}