resource "aws_dynamodb_table" "this" {
  name                        = "${var.resource_name}-requests-db"
  billing_mode                = "PAY_PER_REQUEST"
  hash_key                    = "request_id"
  deletion_protection_enabled = var.deletion_protection_enabled

  attribute {
    name = "request_id"
    type = "S"
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = var.kms_key_arn
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = merge(var.resource_tags, {
    Name               = "${var.resource_name}-requests-db"
    Purpose            = "request-storage"
    DataClassification = "confidential"
  })
}