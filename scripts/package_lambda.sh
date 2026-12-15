#!/usr/bin/env bash

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LAMBDA_DIR="$PROJECT_ROOT/lambda"
DIST_DIR="$PROJECT_ROOT/dist"

BUILD_DIR="$(mktemp -d)"

trap 'rm -rf "$BUILD_DIR"' EXIT

PACKAGE_FILE="$DIST_DIR/lambda.zip"

echo "Building Lambda deployment package..."

python -c 'import sys; assert sys.version_info[:2] == (3, 13), "Python 3.13 is required"'

mkdir -p "$DIST_DIR"

rm -f "$PACKAGE_FILE" "$PACKAGE_FILE.sha256"

echo "Installing Lambda runtime dependencies..."

python -m pip install \
  --requirement "$LAMBDA_DIR/requirements.txt" \
  --target "$BUILD_DIR" \
  --only-binary=:all: \
  --no-compile \
  --disable-pip-version-check

echo "Copying Lambda application source..."

cp "$LAMBDA_DIR/handler.py" "$BUILD_DIR/handler.py"

echo "Creating Lambda ZIP package..."

(
  cd "$BUILD_DIR"
  zip -q -r "$PACKAGE_FILE" .
)

echo "Validating Lambda ZIP package..."

unzip -tq "$PACKAGE_FILE"

unzip -Z1 "$PACKAGE_FILE" | grep -Fx "handler.py"

echo "Generating SHA-256 checksum..."

(
  cd "$DIST_DIR"
  sha256sum lambda.zip > lambda.zip.sha256
  sha256sum --check lambda.zip.sha256
)

echo "Lambda package created successfully."

du -h "$PACKAGE_FILE"

echo "Package: $PACKAGE_FILE"
echo "Checksum: $PACKAGE_FILE.sha256"