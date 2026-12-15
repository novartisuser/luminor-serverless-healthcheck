#!/usr/bin/env bash

set -euo pipefail

: "${ARTIFACT_BUCKET_NAME:?ARTIFACT_BUCKET_NAME is required}"
: "${ARTIFACT_KMS_KEY_ARN:?ARTIFACT_KMS_KEY_ARN is required}"
: "${SIGNING_PROFILE_NAME:?SIGNING_PROFILE_NAME is required}"
: "${SIGNING_PROFILE_VERSION_ARN:?SIGNING_PROFILE_VERSION_ARN is required}"
: "${AWS_DEFAULT_REGION:?AWS_DEFAULT_REGION is required}"
: "${GITHUB_RUN_ID:?GITHUB_RUN_ID is required}"
: "${GITHUB_RUN_ATTEMPT:?GITHUB_RUN_ATTEMPT is required}"
: "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$PROJECT_ROOT/dist"

BUILD_DIR="$(mktemp -d)"

trap 'rm -rf "$BUILD_DIR"' EXIT

PACKAGE_FILE="$DIST_DIR/lambda.zip"
SIGNED_PACKAGE_FILE="$BUILD_DIR/signed-lambda.zip"

RELEASE_ID="${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"

UNSIGNED_KEY="unsigned/${RELEASE_ID}/lambda.zip"
SIGNED_PREFIX="signed/${RELEASE_ID}/"

echo "Verifying unsigned Lambda package..."

(
  cd "$DIST_DIR"
  sha256sum --check lambda.zip.sha256
)

unzip -tq "$PACKAGE_FILE"

echo "Verifying AWS Signer profile..."

PROFILE_VERSION_ARN=$(aws signer get-signing-profile \
  --profile-name "$SIGNING_PROFILE_NAME" \
  --query profileVersionArn \
  --output text)

if [[ "$PROFILE_VERSION_ARN" != "$SIGNING_PROFILE_VERSION_ARN" ]]; then
  echo "ERROR: Unexpected signing profile version."
  exit 1
fi

echo "Uploading unsigned Lambda package to S3..."

UNSIGNED_VERSION=$(aws s3api put-object \
  --bucket "$ARTIFACT_BUCKET_NAME" \
  --key "$UNSIGNED_KEY" \
  --body "$PACKAGE_FILE" \
  --server-side-encryption aws:kms \
  --ssekms-key-id "$ARTIFACT_KMS_KEY_ARN" \
  --query VersionId \
  --output text)

if [[ -z "$UNSIGNED_VERSION" || "$UNSIGNED_VERSION" == "None" || "$UNSIGNED_VERSION" == "null" ]]; then
  echo "ERROR: Unsigned artifact object version is missing."
  exit 1
fi

echo "Verifying unsigned artifact encryption..."

UNSIGNED_METADATA=$(aws s3api head-object \
  --bucket "$ARTIFACT_BUCKET_NAME" \
  --key "$UNSIGNED_KEY" \
  --version-id "$UNSIGNED_VERSION" \
  --output json)

UNSIGNED_ENCRYPTION=$(jq -er '.ServerSideEncryption' <<< "$UNSIGNED_METADATA")
UNSIGNED_KMS_KEY=$(jq -er '.SSEKMSKeyId' <<< "$UNSIGNED_METADATA")

if [[ "$UNSIGNED_ENCRYPTION" != "aws:kms" ]]; then
  echo "ERROR: Unsigned artifact is not encrypted using SSE-KMS."
  exit 1
fi

if [[ "$UNSIGNED_KMS_KEY" != "$ARTIFACT_KMS_KEY_ARN" ]]; then
  echo "ERROR: Unsigned artifact uses an unexpected KMS key."
  exit 1
fi

echo "Unsigned artifact encryption key verified."

echo "Starting AWS Signer job..."

SIGNING_JOB_ID=$(aws signer start-signing-job \
  --source "s3={bucketName=$ARTIFACT_BUCKET_NAME,key=$UNSIGNED_KEY,version=$UNSIGNED_VERSION}" \
  --destination "s3={bucketName=$ARTIFACT_BUCKET_NAME,prefix=$SIGNED_PREFIX}" \
  --profile-name "$SIGNING_PROFILE_NAME" \
  --query jobId \
  --output text)

echo "Signing job ID: $SIGNING_JOB_ID"

echo "Waiting for AWS Signer job to complete..."

if ! aws signer wait successful-signing-job \
  --job-id "$SIGNING_JOB_ID"; then

  aws signer describe-signing-job \
    --job-id "$SIGNING_JOB_ID"

  echo "ERROR: Lambda signing job failed."
  exit 1
fi

SIGNING_JOB=$(aws signer describe-signing-job \
  --job-id "$SIGNING_JOB_ID" \
  --output json)

SIGNED_BUCKET=$(jq -er '.signedObject.s3.bucketName' <<< "$SIGNING_JOB")
SIGNED_KEY=$(jq -er '.signedObject.s3.key' <<< "$SIGNING_JOB")
SIGNED_PROFILE_VERSION=$(jq -er '.profileVersion' <<< "$SIGNING_JOB")

if [[ "$SIGNED_BUCKET" != "$ARTIFACT_BUCKET_NAME" ]]; then
  echo "ERROR: Unexpected signed artifact bucket."
  exit 1
fi

if [[ "$SIGNED_KEY" != "$SIGNED_PREFIX"* ]]; then
  echo "ERROR: Unexpected signed artifact key."
  exit 1
fi

if [[ "${SIGNING_PROFILE_VERSION_ARN##*/}" != "$SIGNED_PROFILE_VERSION" ]]; then
  echo "ERROR: Unexpected signing job profile version."
  exit 1
fi

echo "Retrieving signed artifact metadata..."

SIGNED_METADATA=$(aws s3api head-object \
  --bucket "$SIGNED_BUCKET" \
  --key "$SIGNED_KEY" \
  --output json)

SIGNED_VERSION=$(jq -er '.VersionId' <<< "$SIGNED_METADATA")
SIGNED_ENCRYPTION=$(jq -er '.ServerSideEncryption' <<< "$SIGNED_METADATA")
SIGNED_KMS_KEY=$(jq -er '.SSEKMSKeyId' <<< "$SIGNED_METADATA")

if [[ -z "$SIGNED_VERSION" || "$SIGNED_VERSION" == "null" ]]; then
  echo "ERROR: Signed artifact object version is missing."
  exit 1
fi

if [[ "$SIGNED_ENCRYPTION" != "aws:kms" ]]; then
  echo "ERROR: Signed artifact is not encrypted using SSE-KMS."
  exit 1
fi

if [[ "$SIGNED_KMS_KEY" != "$ARTIFACT_KMS_KEY_ARN" ]]; then
  echo "ERROR: Signed artifact uses an unexpected KMS key."
  exit 1
fi

echo "Signed artifact encryption key verified."

echo "Downloading exact signed artifact version..."

aws s3api get-object \
  --bucket "$SIGNED_BUCKET" \
  --key "$SIGNED_KEY" \
  --version-id "$SIGNED_VERSION" \
  "$SIGNED_PACKAGE_FILE" > /dev/null

echo "Validating signed Lambda ZIP..."

unzip -tq "$SIGNED_PACKAGE_FILE"

echo "Calculating signed artifact SHA-256 hash..."

SIGNED_HASH=$(openssl dgst -sha256 -binary "$SIGNED_PACKAGE_FILE" \
  | openssl base64 -A)

echo "Exporting signed artifact metadata..."

{
  echo "package_bucket=$SIGNED_BUCKET"
  echo "package_key=$SIGNED_KEY"
  echo "package_version=$SIGNED_VERSION"
  echo "package_hash=$SIGNED_HASH"
} >> "$GITHUB_OUTPUT"

echo "Lambda artifact signing completed successfully."
echo "Signed artifact bucket: $SIGNED_BUCKET"
echo "Signed artifact key: $SIGNED_KEY"
echo "Signed artifact version: $SIGNED_VERSION"
echo "Signed artifact hash: $SIGNED_HASH"
