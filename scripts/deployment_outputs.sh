#!/usr/bin/env bash

set -euo pipefail

ENVIRONMENT="${1:-}"

case "$ENVIRONMENT" in
  staging|prod)
    ;;
  *)
    echo "ERROR: Environment must be staging or prod."
    exit 1
    ;;
esac

: "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
: "${GITHUB_STEP_SUMMARY:?GITHUB_STEP_SUMMARY is required}"

HEALTH_ENDPOINT_URL=$(terraform output -raw health_endpoint_url)
API_KEY_ID=$(terraform output -raw api_key_id)
DYNAMODB_TABLE_NAME=$(terraform output -raw dynamodb_table_name)
LAMBDA_FUNCTION_NAME=$(terraform output -raw lambda_function_name)
LAMBDA_FUNCTION_VERSION=$(terraform output -raw lambda_function_version)

{
  echo "health_endpoint_url=$HEALTH_ENDPOINT_URL"
  echo "api_key_id=$API_KEY_ID"
  echo "dynamodb_table_name=$DYNAMODB_TABLE_NAME"
  echo "lambda_function_name=$LAMBDA_FUNCTION_NAME"
  echo "lambda_function_version=$LAMBDA_FUNCTION_VERSION"
} >> "$GITHUB_OUTPUT"

{
  echo "## Deployment Summary"
  echo ""
  echo "| Resource | Value |"
  echo "| --- | --- |"
  echo "| Environment | $ENVIRONMENT |"
  echo "| Health endpoint | $HEALTH_ENDPOINT_URL |"
  echo "| DynamoDB table | $DYNAMODB_TABLE_NAME |"
  echo "| Lambda function | $LAMBDA_FUNCTION_NAME |"
  echo "| Lambda version | $LAMBDA_FUNCTION_VERSION |"
} >> "$GITHUB_STEP_SUMMARY"
