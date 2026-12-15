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

: "${HEALTH_ENDPOINT_URL:?HEALTH_ENDPOINT_URL is required}"
: "${API_KEY_ID:?API_KEY_ID is required}"
: "${AWS_DEFAULT_REGION:?AWS_DEFAULT_REGION is required}"

if [[ "$ENVIRONMENT" == "staging" ]]; then
  : "${DYNAMODB_TABLE_NAME:?DYNAMODB_TABLE_NAME is required}"
  : "${RUNNER_TEMP:?RUNNER_TEMP is required}"
fi

API_KEY=$(aws apigateway get-api-key \
  --api-key "$API_KEY_ID" \
  --include-value \
  --query value \
  --output text)

if [[ -z "$API_KEY" || "$API_KEY" == "None" || "$API_KEY" == "null" ]]; then
  echo "ERROR: Unable to retrieve $ENVIRONMENT API key."
  exit 1
fi

echo "::add-mask::$API_KEY"
export API_KEY

case "$ENVIRONMENT" in
  staging)
    echo "Running staging integration tests..."

    python -m pytest tests/integration/ -v \
      --tb=short \
      --junitxml="$RUNNER_TEMP/staging-integration-results.xml"
    ;;

  prod)
    echo "Running production smoke test..."

    bash scripts/smoke_test.sh
    ;;
esac
