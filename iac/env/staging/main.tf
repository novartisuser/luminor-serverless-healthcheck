data "aws_caller_identity" "current" {}

############ Labels Module ############
module "labels" {
  source = "../../modules/labels"

  enabled     = true
  appname     = var.resource_vars.appname
  region      = var.resource_vars.region
  environment = var.resource_vars.environment
  attributes  = var.resource_vars.attributes
  label_order = var.resource_vars.label_order
}

locals {
  lambda_function_arn = "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.labels.id}-lambda"

  log_group_arns = [
    "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.labels.id}-lambda",
    "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.labels.id}-vpc-flow-logs",
    "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.labels.id}-api-gateway-logs",
    "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.labels.id}"
  ]
}

data "aws_iam_policy_document" "application_kms" {
  #checkov:skip=CKV_AWS_109: KMS key policy enables account-level IAM delegation.
  #checkov:skip=CKV_AWS_111: KMS key policy applies only to its associated key.
  #checkov:skip=CKV_AWS_356: KMS key policies require wildcard resource for the associated key.

  statement {
    sid    = "EnableIAMPermissions"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions = [
      "kms:DescribeKey",
      "kms:GetKeyPolicy",
      "kms:PutKeyPolicy",
      "kms:UpdateKeyDescription",
      "kms:EnableKey",
      "kms:DisableKey",
      "kms:EnableKeyRotation",
      "kms:DisableKeyRotation",
      "kms:GetKeyRotationStatus",
      "kms:ScheduleKeyDeletion",
      "kms:CancelKeyDeletion",
      "kms:TagResource",
      "kms:UntagResource",
      "kms:ListResourceTags",
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:CreateGrant",
      "kms:ListGrants",
      "kms:RevokeGrant",
      "kms:CreateAlias",
      "kms:UpdateAlias",
      "kms:DeleteAlias"
    ]

    resources = ["*"]
  }

  statement {
    sid    = "AllowCloudWatchLogsEncryption"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logs.${var.resource_vars.region}.amazonaws.com"]
    }

    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]

    resources = ["*"]

    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = local.log_group_arns
    }
  }

  statement {
    sid    = "AllowAPIGatewayExecutionLogsEncryption"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["logs.${var.resource_vars.region}.amazonaws.com"]
    }

    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]

    resources = ["*"]

    condition {
      test     = "ArnLike"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values = [
        "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${var.resource_vars.environment}"
      ]
    }
  }
}

############ KMS Module ############
module "kms" {
  source = "../../modules/kms"

  key_name    = "${module.labels.id}-application"
  description = "KMS key for application resource encryption"
  key_policy  = data.aws_iam_policy_document.application_kms.json

  resource_tags = merge(module.labels.tags, {
    Purpose            = "application-encryption"
    DataClassification = "confidential"
  })
}

############ DynamoDB Module ############
module "dynamodb" {
  source = "../../modules/dynamodb"

  resource_name               = module.labels.id
  kms_key_arn                 = module.kms.key_arn
  deletion_protection_enabled = var.deletion_protection_enabled
  resource_tags               = module.labels.tags
}

############ CloudWatch Module ############
module "cloudwatch" {
  source = "../../modules/cloudwatch"

  resource_name     = module.labels.id
  retention_in_days = var.log_retention_days
  kms_key_arn       = module.kms.key_arn
  resource_tags     = module.labels.tags
}

############ IAM Roles Module ############
module "roles" {
  source = "../../modules/roles"

  resource_name           = module.labels.id
  dynamodb_table_arn      = module.dynamodb.table_arn
  application_kms_key_arn = module.kms.key_arn
  lambda_log_group_arn    = module.cloudwatch.lambda_log_group_arn
  flow_log_group_arn      = module.cloudwatch.flow_log_group_arn
  lambda_function_arn     = local.lambda_function_arn

  lambda_permissions_boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${module.labels.id}-lambda-boundary"

  flow_logs_permissions_boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${module.labels.id}-flow-log-boundary"

  resource_tags = module.labels.tags
}

############ VPC Module ############
module "vpc" {
  source = "../../modules/vpc"

  resource_name             = module.labels.id
  vpc_cidr                  = var.vpc_cidr
  private_subnets           = var.private_subnets
  dynamodb_table_arn        = module.dynamodb.table_arn
  flow_log_group_arn        = module.cloudwatch.flow_log_group_arn
  flow_log_role_arn         = module.roles.flow_log_role_arn
  lambda_execution_role_arn = module.roles.lambda_execution_role_arn
  resource_tags             = module.labels.tags
}

############ Lambda Module ############
module "lambda" {
  source = "../../modules/lambda"

  resource_name                  = module.labels.id
  execution_role_arn             = module.roles.lambda_execution_role_arn
  package_bucket                 = var.lambda_package_bucket
  package_key                    = var.lambda_package_key
  package_version                = var.lambda_package_version
  package_hash                   = var.lambda_package_hash
  signing_profile_version_arn    = var.signing_profile_version_arn
  memory_size                    = var.lambda_memory_size
  timeout                        = var.lambda_timeout
  reserved_concurrent_executions = var.lambda_reserved_concurrency
  kms_key_arn                    = module.kms.key_arn
  dynamodb_table_name            = module.dynamodb.table_name
  subnet_ids                     = module.vpc.private_subnet_ids
  security_group_ids             = [module.vpc.lambda_security_group_id]
  log_group_name                 = module.cloudwatch.lambda_log_group_name
  resource_tags                  = module.labels.tags

  depends_on = [module.vpc]
}

############ API Gateway Module ############
module "api_gateway" {
  source = "../../modules/api-gateway"

  resource_name          = module.labels.id
  environment            = var.resource_vars.environment
  lambda_function_name   = module.lambda.function_name
  lambda_alias_name      = module.lambda.alias_name
  lambda_invoke_arn      = module.lambda.invoke_arn
  access_log_group_arn   = module.cloudwatch.api_gateway_log_group_arn
  throttling_rate_limit  = var.api_throttling_rate_limit
  throttling_burst_limit = var.api_throttling_burst_limit
  kms_key_arn            = module.kms.key_arn
  log_retention_days     = var.log_retention_days
  resource_tags          = module.labels.tags
}

############ WAF Module ############
module "waf" {
  source = "../../modules/waf"

  resource_name = module.labels.id
  rate_limit    = var.waf_rate_limit
  log_group_arn = module.cloudwatch.waf_log_group_arn
  resource_tags = module.labels.tags
}

resource "aws_wafv2_web_acl_association" "this" {
  resource_arn = module.api_gateway.stage_arn
  web_acl_arn  = module.waf.web_acl_arn
}