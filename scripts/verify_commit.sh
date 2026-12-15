#!/usr/bin/env bash

set -euo pipefail

: "${GITHUB_SHA:?GITHUB_SHA is required}"

LATEST_SHA=$(git ls-remote origin refs/heads/main | cut -f1)

if [[ "$GITHUB_SHA" != "$LATEST_SHA" ]]; then
  echo "ERROR: Deployment commit is no longer the latest main commit."
  echo "Deployment commit: $GITHUB_SHA"
  echo "Latest main commit: $LATEST_SHA"
  exit 1
fi

echo "Deployment commit verified."
