#!/usr/bin/env bash

set -euo pipefail

: "${TF_STATE_BUCKET:?TF_STATE_BUCKET is required}"

ENVIRONMENT="${1:-}"

case "$ENVIRONMENT" in
  staging)
    DENIED_PREFIXES=("prod/" "bootstrap/")
    ;;
  prod)
    DENIED_PREFIXES=("staging/" "bootstrap/")
    ;;
  *)
    echo "ERROR: Environment must be staging or prod."
    exit 1
    ;;
esac

echo "Verifying Terraform state access for $ENVIRONMENT..."

aws s3api list-objects-v2 \
  --bucket "$TF_STATE_BUCKET" \
  --prefix "$ENVIRONMENT/" \
  --max-keys 1

for prefix in "${DENIED_PREFIXES[@]}"; do
  echo "Verifying access is denied for $prefix"

  if output=$(aws s3api list-objects-v2 \
    --bucket "$TF_STATE_BUCKET" \
    --prefix "$prefix" \
    --max-keys 1 2>&1); then

    echo "ERROR: Unexpected access to $prefix"
    exit 1

  elif [[ "$output" == *"AccessDenied"* ]]; then

    echo "Access correctly denied for $prefix"

  else

    echo "$output"
    exit 1

  fi
done

echo "Terraform state access and isolation verified."
