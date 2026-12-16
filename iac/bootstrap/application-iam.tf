data "aws_iam_policy_document" "dynamodb_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "ManageEnvironmentDynamoDBTable"
    effect = "Allow"

    actions = [
      "dynamodb:CreateTable",
      "dynamodb:DeleteTable",
      "dynamodb:DescribeTable",
      "dynamodb:UpdateTable",
      "dynamodb:DescribeContinuousBackups",
      "dynamodb:UpdateContinuousBackups",
      "dynamodb:DescribeTimeToLive",
      "dynamodb:ListTagsOfResource",
      "dynamodb:TagResource",
      "dynamodb:UntagResource"
    ]

    resources = [
      "arn:aws:dynamodb:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:table/${module.deployment_labels[each.key].id}-requests-db"
    ]
  }

  statement {
    sid    = "VerifyPersistedHealthCheckRequest"
    effect = "Allow"

    actions = [
      "dynamodb:GetItem"
    ]

    resources = [
      "arn:aws:dynamodb:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:table/${module.deployment_labels[each.key].id}-requests-db"
    ]
  }
}

resource "aws_iam_policy" "dynamodb_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-dynamodb-deploy-policy"
  description = "Permissions to manage the environment DynamoDB table"
  policy      = data.aws_iam_policy_document.dynamodb_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-dynamodb-deploy-policy"
    Purpose = "dynamodb-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "dynamodb_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.dynamodb_deployment[each.key].arn
}

data "aws_iam_policy_document" "kms_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "CreateEnvironmentKMSKey"
    effect = "Allow"

    actions = [
      "kms:CreateKey"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }

    condition {
      test     = "BoolIfExists"
      variable = "kms:BypassPolicyLockoutSafetyCheck"
      values   = ["false"]
    }
  }

  statement {
    sid    = "ManageEnvironmentKMSKey"
    effect = "Allow"

    actions = [
      "kms:DescribeKey",
      "kms:GetKeyPolicy",
      "kms:UpdateKeyDescription",
      "kms:EnableKey",
      "kms:EnableKeyRotation",
      "kms:GetKeyRotationStatus",
      "kms:ListResourceTags"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }
  }

  statement {
    sid    = "UpdateEnvironmentKMSKeyPolicy"
    effect = "Allow"

    actions = [
      "kms:PutKeyPolicy"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "BoolIfExists"
      variable = "kms:BypassPolicyLockoutSafetyCheck"
      values   = ["false"]
    }
  }

  # Match ownership in both contexts; do not allow claiming untagged keys.
  statement {
    sid    = "TagNewApplicationKMSKey"
    effect = "Allow"

    actions = [
      "kms:TagResource"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "ForAllValues:StringEquals"
      variable = "aws:TagKeys"
      values   = distinct(concat(keys(module.deployment_labels[each.key].tags), ["Name", "Purpose", "DataClassification"]))
    }
  }

  statement {
    sid    = "ManageEnvironmentKMSKeyTags"
    effect = "Allow"

    actions = [
      "kms:TagResource",
      "kms:UntagResource"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "ForAllValues:StringNotEqualsIgnoreCase"
      variable = "aws:TagKeys"
      values   = ["Environment", "Application", "Purpose"]
    }
  }

  statement {
    sid    = "ManageEnvironmentKMSAlias"
    effect = "Allow"

    actions = [
      "kms:CreateAlias",
      "kms:UpdateAlias",
      "kms:DeleteAlias"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:alias/${module.deployment_labels[each.key].id}-application"
    ]
  }

  statement {
    sid    = "AssociateEnvironmentKMSAlias"
    effect = "Allow"

    actions = [
      "kms:CreateAlias",
      "kms:UpdateAlias",
      "kms:DeleteAlias"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }
  }

  statement {
    sid    = "ListKMSAliases"
    effect = "Allow"

    actions = [
      "kms:ListAliases"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }

  statement {
    sid    = "UseEnvironmentKMSKeyThroughAWSService"
    effect = "Allow"

    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:GenerateDataKey*",
      "kms:ReEncrypt*"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values = [
        "dynamodb.${var.resource_vars.region}.amazonaws.com",
        "lambda.${var.resource_vars.region}.amazonaws.com"
      ]
    }
  }

  statement {
    sid    = "CreateEnvironmentKMSGrants"
    effect = "Allow"

    actions = [
      "kms:CreateGrant"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["application-encryption"]
    }

    condition {
      test     = "Bool"
      variable = "kms:GrantIsForAWSResource"
      values   = ["true"]
    }
  }

  statement {
    sid    = "DenyDestructiveKMSOperations"
    effect = "Deny"

    actions = [
      "kms:DisableKey",
      "kms:DisableKeyRotation",
      "kms:ScheduleKeyDeletion"
    ]

    resources = [
      "arn:aws:kms:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:key/*"
    ]
  }
}

resource "aws_iam_policy" "kms_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-kms-deploy-policy"
  description = "Permissions to manage the environment application KMS key"
  policy      = data.aws_iam_policy_document.kms_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-kms-deploy-policy"
    Purpose = "kms-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "kms_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.kms_deployment[each.key].arn
}

data "aws_iam_policy_document" "vpc_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "DescribeNetworkResources"
    effect = "Allow"

    actions = [
      "ec2:DescribeVpcs",
      "ec2:DescribeVpcAttribute",
      "ec2:DescribeSubnets",
      "ec2:DescribeRouteTables",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeSecurityGroupRules",
      "ec2:DescribeVpcEndpoints",
      "ec2:DescribeVpcEndpointServices",
      "ec2:DescribeAvailabilityZones",
      "ec2:DescribePrefixLists",
      "ec2:DescribeManagedPrefixLists",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeFlowLogs",
      "ec2:DescribeTags",
      "ec2:DescribeAccountAttributes"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }

  statement {
    sid    = "CreateEnvironmentVPC"
    effect = "Allow"

    actions = [
      "ec2:CreateVpc"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:vpc/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "CreateEnvironmentNetworkResources"
    effect = "Allow"

    actions = [
      "ec2:CreateSubnet",
      "ec2:CreateRouteTable",
      "ec2:CreateSecurityGroup",
      "ec2:CreateFlowLogs"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:subnet/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:route-table/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:security-group/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "CreateDynamoDBVPCEndpoint"
    effect = "Allow"

    actions = [
      "ec2:CreateVpcEndpoint"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:vpc-endpoint/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "ec2:VpceServiceName"
      values   = ["com.amazonaws.${var.resource_vars.region}.dynamodb"]
    }
  }

  statement {
    sid    = "UseExistingEnvironmentNetworkResources"
    effect = "Allow"

    actions = [
      "ec2:CreateSubnet",
      "ec2:CreateRouteTable",
      "ec2:CreateSecurityGroup",
      "ec2:CreateVpcEndpoint",
      "ec2:CreateFlowLogs"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:vpc/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:route-table/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "ManageEnvironmentNetworkResources"
    effect = "Allow"

    actions = [
      "ec2:ModifyVpcAttribute",
      "ec2:DeleteVpc",
      "ec2:ModifySubnetAttribute",
      "ec2:DeleteSubnet",
      "ec2:DeleteRouteTable",
      "ec2:AssociateRouteTable",
      "ec2:DisassociateRouteTable",
      "ec2:ReplaceRouteTableAssociation",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:AuthorizeSecurityGroupEgress",
      "ec2:RevokeSecurityGroupIngress",
      "ec2:RevokeSecurityGroupEgress",
      "ec2:ModifySecurityGroupRules",
      "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
      "ec2:UpdateSecurityGroupRuleDescriptionsEgress",
      "ec2:DeleteSecurityGroup",
      "ec2:ModifyVpcEndpoint",
      "ec2:DeleteVpcEndpoints",
      "ec2:DeleteFlowLogs"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:vpc/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:subnet/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:route-table/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:security-group/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:vpc-endpoint/*",
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "CreateEnvironmentSecurityGroupRules"
    effect = "Allow"

    actions = [
      "ec2:AuthorizeSecurityGroupEgress"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:security-group-rule/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "ModifyEnvironmentSecurityGroupRules"
    effect = "Allow"

    actions = [
      "ec2:ModifySecurityGroupRules"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:security-group-rule/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "TagNetworkResourcesOnCreation"
    effect = "Allow"

    actions = [
      "ec2:CreateTags"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "ec2:CreateAction"

      values = [
        "CreateVpc",
        "CreateSubnet",
        "CreateRouteTable",
        "CreateSecurityGroup",
        "CreateVpcEndpoint",
        "CreateFlowLogs",
        "AuthorizeSecurityGroupEgress"
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "ManageEnvironmentNetworkTags"
    effect = "Allow"

    actions = [
      "ec2:CreateTags",
      "ec2:DeleteTags"
    ]

    resources = [
      "arn:aws:ec2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "ForAllValues:StringNotEqualsIgnoreCase"
      variable = "aws:TagKeys"
      values   = ["Environment", "Application"]
    }
  }
}

resource "aws_iam_policy" "vpc_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-vpc-deploy-policy"
  description = "Permissions to manage environment networking infrastructure"
  policy      = data.aws_iam_policy_document.vpc_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-vpc-deploy-policy"
    Purpose = "vpc-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "vpc_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.vpc_deployment[each.key].arn
}

data "aws_iam_policy_document" "cloudwatch_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "DescribeCloudWatchLogGroups"
    effect = "Allow"

    actions = [
      "logs:DescribeLogGroups"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }

  statement {
    sid    = "CreateEnvironmentLogGroups"
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:TagResource",
      "logs:TagLogGroup"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-api-gateway-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.deployment_labels[each.key].id}",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${each.key}",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-api-gateway-logs:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.deployment_labels[each.key].id}:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${each.key}:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  # Read tags by environment-specific log group ARN without relying on tag
  # context immediately after creation. Mutation still requires ownership.
  statement {
    sid    = "ReadEnvironmentLogGroupTags"
    effect = "Allow"

    actions = [
      "logs:ListTagsForResource"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-api-gateway-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.deployment_labels[each.key].id}",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${each.key}"
    ]
  }

  statement {
    sid    = "ManageEnvironmentLogGroups"
    effect = "Allow"

    actions = [
      "logs:DeleteLogGroup",
      "logs:PutRetentionPolicy",
      "logs:AssociateKmsKey",
      "logs:ListTagsLogGroup"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-api-gateway-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.deployment_labels[each.key].id}",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${each.key}",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-api-gateway-logs:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.deployment_labels[each.key].id}:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${each.key}:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "ManageEnvironmentLogGroupTags"
    effect = "Allow"

    actions = [
      "logs:TagResource",
      "logs:UntagResource",
      "logs:TagLogGroup",
      "logs:UntagLogGroup"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-api-gateway-logs",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.deployment_labels[each.key].id}",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${each.key}",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${module.deployment_labels[each.key].id}-lambda:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-vpc-flow-logs:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:${module.deployment_labels[each.key].id}-api-gateway-logs:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:aws-waf-logs-${module.deployment_labels[each.key].id}:*",
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:API-Gateway-Execution-Logs_*/${each.key}:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "ForAllValues:StringNotEqualsIgnoreCase"
      variable = "aws:TagKeys"
      values   = ["Environment", "Application"]
    }
  }

  statement {
    sid    = "DenyRemovingLogGroupEncryption"
    effect = "Deny"

    actions = [
      "logs:DisassociateKmsKey"
    ]

    resources = [
      "arn:aws:logs:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:log-group:*"
    ]
  }
}

resource "aws_iam_policy" "cloudwatch_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-cloudwatch-deploy-policy"
  description = "Permissions to manage environment CloudWatch log groups"
  policy      = data.aws_iam_policy_document.cloudwatch_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-cloudwatch-deploy-policy"
    Purpose = "cloudwatch-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "cloudwatch_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.cloudwatch_deployment[each.key].arn
}

data "aws_iam_policy_document" "lambda_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "CreateEnvironmentLambdaFunction"
    effect = "Allow"

    actions = [
      "lambda:CreateFunction"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "ArnLike"
      variable = "lambda:CodeSigningConfigArn"

      values = [
        "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:code-signing-config:*"
      ]
    }
  }

  statement {
    sid    = "ManageEnvironmentLambdaFunction"
    effect = "Allow"

    actions = [
      "lambda:DeleteFunction",
      "lambda:GetFunction",
      "lambda:GetFunctionConfiguration",
      "lambda:UpdateFunctionCode",
      "lambda:UpdateFunctionConfiguration",
      "lambda:PublishVersion",
      "lambda:ListVersionsByFunction",
      "lambda:GetFunctionConcurrency",
      "lambda:PutFunctionConcurrency",
      "lambda:DeleteFunctionConcurrency",
      "lambda:GetFunctionCodeSigningConfig",
      "lambda:ListTags",
      "lambda:TagResource",
      "lambda:UntagResource",
      "lambda:GetPolicy",
      "lambda:GetRuntimeManagementConfig"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda",
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda:*"
    ]
  }

  statement {
    sid    = "ManageEnvironmentLambdaAlias"
    effect = "Allow"

    actions = [
      "lambda:CreateAlias",
      "lambda:GetAlias",
      "lambda:UpdateAlias",
      "lambda:DeleteAlias",
      "lambda:ListAliases"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda",
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda:live"
    ]
  }

  statement {
    sid    = "AllowAPIGatewayInvocationPermission"
    effect = "Allow"

    actions = [
      "lambda:AddPermission"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda:live"
    ]

    condition {
      test     = "StringEquals"
      variable = "lambda:Principal"
      values   = ["apigateway.amazonaws.com"]
    }
  }

  statement {
    sid    = "RemoveAPIGatewayInvocationPermission"
    effect = "Allow"

    actions = [
      "lambda:RemovePermission"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda:live"
    ]
  }

  statement {
    sid    = "CreateLambdaCodeSigningConfig"
    effect = "Allow"

    actions = [
      "lambda:CreateCodeSigningConfig"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Purpose"
      values   = ["lambda-code-signing"]
    }
  }

  # Creation-time tag authorization can include the requested ownership
  # tags as resource context; require matching values in both contexts.
  statement {
    sid    = "TagNewLambdaCodeSigningConfig"
    effect = "Allow"

    actions = [
      "lambda:TagResource"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:code-signing-config:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Purpose"
      values   = ["lambda-code-signing"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["lambda-code-signing"]
    }

    condition {
      test     = "ForAllValues:StringEquals"
      variable = "aws:TagKeys"
      values   = distinct(concat(keys(module.deployment_labels[each.key].tags), ["Name", "Purpose", "DataClassification"]))
    }
  }

  statement {
    sid    = "ManageLambdaCodeSigningConfig"
    effect = "Allow"

    actions = [
      "lambda:GetCodeSigningConfig",
      "lambda:UpdateCodeSigningConfig",
      "lambda:DeleteCodeSigningConfig",
      "lambda:ListFunctionsByCodeSigningConfig",
      "lambda:ListTags"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:code-signing-config:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["lambda-code-signing"]
    }
  }

  statement {
    sid    = "ManageLambdaCodeSigningConfigTags"
    effect = "Allow"

    actions = [
      "lambda:TagResource",
      "lambda:UntagResource"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:code-signing-config:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["lambda-code-signing"]
    }

    condition {
      test     = "ForAllValues:StringNotEqualsIgnoreCase"
      variable = "aws:TagKeys"

      values = [
        "Environment",
        "Application",
        "Purpose"
      ]
    }
  }

  statement {
    sid    = "AssociateEnvironmentLambdaCodeSigningConfig"
    effect = "Allow"

    actions = [
      "lambda:PutFunctionCodeSigningConfig"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:code-signing-config:*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Purpose"
      values   = ["lambda-code-signing"]
    }
  }

  statement {
    sid    = "UpdateEnvironmentFunctionSigningAssociation"
    effect = "Allow"

    actions = [
      "lambda:PutFunctionCodeSigningConfig"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda"
    ]
  }

  statement {
    sid    = "DenyRemovingLambdaCodeSigningConfig"
    effect = "Deny"

    actions = [
      "lambda:DeleteFunctionCodeSigningConfig"
    ]

    resources = [
      "arn:aws:lambda:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:function:${module.deployment_labels[each.key].id}-lambda"
    ]
  }
}

resource "aws_iam_policy" "lambda_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-lambda-deploy-policy"
  description = "Permissions to deploy and manage the environment Lambda function"
  policy      = data.aws_iam_policy_document.lambda_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-lambda-deploy-policy"
    Purpose = "lambda-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "lambda_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.lambda_deployment[each.key].arn
}

data "aws_iam_policy_document" "api_gateway_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "CreateEnvironmentAPIGatewayResources"
    effect = "Allow"

    actions = [
      "apigateway:POST"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/restapis",
      "arn:aws:apigateway:${var.resource_vars.region}::/apikeys",
      "arn:aws:apigateway:${var.resource_vars.region}::/usageplans"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  # Permit matching ownership during dependent tag authorization.
  # Fail closed when resource ownership context is missing.
  statement {
    sid    = "TagAPIGatewayResourcesOnCreation"
    effect = "Allow"

    actions = [
      "apigateway:PUT"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/tags/arn%3Aaws%3Aapigateway%3A${var.resource_vars.region}%3A%3A%2Frestapis%2F*",
      "arn:aws:apigateway:${var.resource_vars.region}::/tags/arn%3Aaws%3Aapigateway%3A${var.resource_vars.region}%3A%3A%2Fapikeys%2F*",
      "arn:aws:apigateway:${var.resource_vars.region}::/tags/arn%3Aaws%3Aapigateway%3A${var.resource_vars.region}%3A%3A%2Fusageplans%2F*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "ForAllValues:StringEquals"
      variable = "aws:TagKeys"
      values   = distinct(concat(keys(module.deployment_labels[each.key].tags), ["Name", "Purpose", "DataClassification"]))
    }
  }

  statement {
    sid    = "ManageEnvironmentAPIGatewayResources"
    effect = "Allow"

    actions = [
      "apigateway:GET",
      "apigateway:POST",
      "apigateway:PUT",
      "apigateway:PATCH",
      "apigateway:DELETE"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/restapis/*",
      "arn:aws:apigateway:${var.resource_vars.region}::/apikeys/*",
      "arn:aws:apigateway:${var.resource_vars.region}::/usageplans/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "ReadAPIGatewayAccountConfiguration"
    effect = "Allow"

    actions = [
      "apigateway:GET"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/account"
    ]
  }

  statement {
    sid    = "ManageEnvironmentAPIGatewayTags"
    effect = "Allow"

    actions = [
      "apigateway:PUT",
      "apigateway:DELETE"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/tags/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "ForAllValues:StringNotEqualsIgnoreCase"
      variable = "aws:TagKeys"
      values   = ["Environment", "Application"]
    }
  }

  statement {
    sid    = "DenyIncorrectAPIGatewayEnvironmentTag"
    effect = "Deny"

    actions = [
      "apigateway:PUT"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/tags/*"
    ]

    condition {
      test     = "StringNotEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "Null"
      variable = "aws:RequestTag/Environment"
      values   = ["false"]
    }
  }

  statement {
    sid    = "DenyIncorrectAPIGatewayApplicationTag"
    effect = "Deny"

    actions = [
      "apigateway:PUT"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/tags/*"
    ]

    condition {
      test     = "StringNotEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "Null"
      variable = "aws:RequestTag/Application"
      values   = ["false"]
    }
  }

  statement {
    sid    = "DenyEnvironmentTagDeletion"
    effect = "Deny"

    actions = [
      "apigateway:DELETE"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/tags/*"
    ]

    condition {
      test     = "ForAnyValue:StringEqualsIgnoreCase"
      variable = "aws:TagKeys"
      values   = ["Environment", "Application"]
    }
  }

  statement {
    sid    = "DenyAPIGatewayAccountModification"
    effect = "Deny"

    actions = [
      "apigateway:POST",
      "apigateway:PUT",
      "apigateway:PATCH",
      "apigateway:DELETE"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/account"
    ]
  }

  statement {
    sid    = "CreateAPIGatewayServiceLinkedRole"
    effect = "Allow"

    actions = [
      "iam:CreateServiceLinkedRole"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/ops.apigateway.amazonaws.com/AWSServiceRoleForAPIGateway"
    ]

    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["ops.apigateway.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "api_gateway_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-api-gateway-deploy-policy"
  description = "Permissions to manage environment API Gateway resources"
  policy      = data.aws_iam_policy_document.api_gateway_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-api-gateway-deploy-policy"
    Purpose = "api-gateway-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "api_gateway_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.api_gateway_deployment[each.key].arn
}

data "aws_iam_policy_document" "waf_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "CreateEnvironmentWebACL"
    effect = "Allow"

    actions = [
      "wafv2:CreateWebACL"
    ]

    resources = [
      "arn:aws:wafv2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:regional/webacl/${module.deployment_labels[each.key].id}-waf/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "UseManagedRuleSetsInWebACL"
    effect = "Allow"

    actions = [
      "wafv2:CreateWebACL",
      "wafv2:UpdateWebACL"
    ]

    resources = [
      "arn:aws:wafv2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:regional/managedruleset/*/*"
    ]
  }

  statement {
    sid    = "ManageEnvironmentWebACL"
    effect = "Allow"

    actions = [
      "wafv2:GetWebACL",
      "wafv2:UpdateWebACL",
      "wafv2:DeleteWebACL",
      "wafv2:ListTagsForResource",
      "wafv2:PutLoggingConfiguration",
      "wafv2:GetLoggingConfiguration",
      "wafv2:DeleteLoggingConfiguration",
      "wafv2:AssociateWebACL",
      "wafv2:ListResourcesForWebACL"
    ]

    resources = [
      "arn:aws:wafv2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:regional/webacl/${module.deployment_labels[each.key].id}-waf/*"
    ]
  }

  # The Web ACL ARN restricts tagging to the environment-specific name, including during creation.
  statement {
    sid    = "TagEnvironmentWebACLOnCreation"
    effect = "Allow"

    actions = [
      "wafv2:TagResource"
    ]

    resources = [
      "arn:aws:wafv2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:regional/webacl/${module.deployment_labels[each.key].id}-waf/*"
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }

    condition {
      test     = "ForAllValues:StringEquals"
      variable = "aws:TagKeys"
      values   = distinct(concat(keys(module.deployment_labels[each.key].tags), ["Name", "Purpose", "DataClassification"]))
    }
  }

  statement {
    sid    = "ManageEnvironmentWAFTags"
    effect = "Allow"

    actions = [
      "wafv2:TagResource",
      "wafv2:UntagResource"
    ]

    resources = [
      "arn:aws:wafv2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:regional/webacl/${module.deployment_labels[each.key].id}-waf/*"
    ]

    condition {
      test     = "ForAllValues:StringNotEqualsIgnoreCase"
      variable = "aws:TagKeys"
      values   = ["Environment", "Application"]
    }
  }

  statement {
    sid    = "ReadWAFConfiguration"
    effect = "Allow"

    actions = [
      "wafv2:ListWebACLs",
      "wafv2:ListAvailableManagedRuleGroups",
      "wafv2:DescribeManagedRuleGroup",
      "wafv2:CheckCapacity"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }

  # Association lookups are authorized against a wildcard Web ACL ARN.
  # GetWebACL itself remains restricted to the environment-specific Web ACL.
  statement {
    sid    = "ReadWebACLAssociation"
    effect = "Allow"

    actions = [
      "wafv2:GetWebACLForResource"
    ]

    resources = [
      "arn:aws:wafv2:${var.resource_vars.region}:${data.aws_caller_identity.current.account_id}:regional/webacl/*/*"
    ]
  }

  statement {
    sid    = "ManageAPIGatewayWAFAssociation"
    effect = "Allow"

    actions = [
      "apigateway:SetWebACL"
    ]

    resources = [
      "arn:aws:apigateway:${var.resource_vars.region}::/restapis/*/stages/${each.key}"
    ]

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:ResourceTag/Application"
      values   = [var.resource_vars.appname]
    }
  }

  statement {
    sid    = "ConfigureWAFLogDelivery"
    effect = "Allow"

    actions = [
      "logs:CreateLogDelivery",
      "logs:GetLogDelivery",
      "logs:UpdateLogDelivery",
      "logs:DeleteLogDelivery",
      "logs:ListLogDeliveries",
      "logs:PutResourcePolicy",
      "logs:DescribeResourcePolicies",
      "logs:DescribeLogGroups"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.resource_vars.region]
    }
  }
}

resource "aws_iam_policy" "waf_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-waf-deploy-policy"
  description = "Permissions to manage environment WAF protection and logging"
  policy      = data.aws_iam_policy_document.waf_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-waf-deploy-policy"
    Purpose = "waf-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "waf_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.waf_deployment[each.key].arn
}

data "aws_iam_policy_document" "iam_deployment" {
  for_each = toset(var.environments)

  statement {
    sid    = "CreateLambdaExecutionRole"
    effect = "Allow"

    actions = [
      "iam:CreateRole"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-lambda-role"
    ]

    condition {
      test     = "ArnEquals"
      variable = "iam:PermissionsBoundary"
      values   = [aws_iam_policy.lambda_boundary[each.key].arn]
    }
  }

  statement {
    sid    = "CreateFlowLogsExecutionRole"
    effect = "Allow"

    actions = [
      "iam:CreateRole"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-flow-log-role"
    ]

    condition {
      test     = "ArnEquals"
      variable = "iam:PermissionsBoundary"
      values   = [aws_iam_policy.flow_logs_boundary[each.key].arn]
    }
  }

  statement {
    sid    = "ManageEnvironmentExecutionRoles"
    effect = "Allow"

    actions = [
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:UpdateRole",
      "iam:UpdateRoleDescription",
      "iam:UpdateAssumeRolePolicy",
      "iam:ListRoleTags",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:ListAttachedRolePolicies",
      "iam:ListRolePolicies",
      "iam:ListInstanceProfilesForRole"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-lambda-role",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-flow-log-role"
    ]
  }

  statement {
    sid    = "ManageEnvironmentExecutionPolicies"
    effect = "Allow"

    actions = [
      "iam:CreatePolicy",
      "iam:DeletePolicy",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:ListPolicyVersions",
      "iam:ListPolicyTags",
      "iam:ListEntitiesForPolicy",
      "iam:TagPolicy",
      "iam:UntagPolicy"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${module.deployment_labels[each.key].id}-lambda-policy",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${module.deployment_labels[each.key].id}-flow-log-policy"
    ]
  }

  statement {
    sid    = "AttachLambdaExecutionPolicy"
    effect = "Allow"

    actions = [
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-lambda-role"
    ]

    condition {
      test     = "ArnEquals"
      variable = "iam:PolicyARN"

      values = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${module.deployment_labels[each.key].id}-lambda-policy"
      ]
    }
  }

  statement {
    sid    = "AttachFlowLogsExecutionPolicy"
    effect = "Allow"

    actions = [
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-flow-log-role"
    ]

    condition {
      test     = "ArnEquals"
      variable = "iam:PolicyARN"

      values = [
        "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${module.deployment_labels[each.key].id}-flow-log-policy"
      ]
    }
  }

  statement {
    sid    = "PassLambdaExecutionRole"
    effect = "Allow"

    actions = [
      "iam:PassRole"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-lambda-role"
    ]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["lambda.amazonaws.com"]
    }
  }

  statement {
    sid    = "PassFlowLogsExecutionRole"
    effect = "Allow"

    actions = [
      "iam:PassRole"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-flow-log-role"
    ]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["vpc-flow-logs.amazonaws.com"]
    }
  }

  statement {
    sid    = "DenyExecutionRoleBoundaryModification"
    effect = "Deny"

    actions = [
      "iam:PutRolePermissionsBoundary",
      "iam:DeleteRolePermissionsBoundary"
    ]

    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-lambda-role",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${module.deployment_labels[each.key].id}-flow-log-role"
    ]
  }

  statement {
    sid    = "DenyPermissionsBoundaryPolicyModification"
    effect = "Deny"

    actions = [
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:DeletePolicy",
      "iam:TagPolicy",
      "iam:UntagPolicy"
    ]

    resources = [
      aws_iam_policy.lambda_boundary[each.key].arn,
      aws_iam_policy.flow_logs_boundary[each.key].arn
    ]
  }
}

resource "aws_iam_policy" "iam_deployment" {
  for_each = toset(var.environments)

  name        = "${module.deployment_labels[each.key].id}-iam-deploy-policy"
  description = "Permissions to manage environment application execution roles"
  policy      = data.aws_iam_policy_document.iam_deployment[each.key].json

  tags = merge(module.deployment_labels[each.key].tags, {
    Name    = "${module.deployment_labels[each.key].id}-iam-deploy-policy"
    Purpose = "iam-deployment"
  })
}

resource "aws_iam_role_policy_attachment" "iam_deployment" {
  for_each = toset(var.environments)

  role       = aws_iam_role.github_deploy[each.key].name
  policy_arn = aws_iam_policy.iam_deployment[each.key].arn
}
