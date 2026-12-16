#!/usr/bin/env bash

set -euo pipefail

: "${HEALTH_ENDPOINT_URL:?HEALTH_ENDPOINT_URL is required}"
: "${API_KEY:?API_KEY is required}"

response_file=$(mktemp)
headers_file=$(mktemp)

trap 'rm -f "$response_file" "$headers_file"' EXIT

max_attempts=6
retry_delay_seconds=30

echo "Running health check smoke test..."

for ((attempt = 1; attempt <= max_attempts; attempt++)); do
    echo "Smoke test attempt $attempt/$max_attempts"

    if ! status_code=$(curl \
        --silent \
        --show-error \
        --connect-timeout 10 \
        --max-time 30 \
        --request POST \
        --url "$HEALTH_ENDPOINT_URL" \
        --header "Content-Type: application/json" \
        --header "x-api-key: $API_KEY" \
        --data '{"payload":{"source":"smoke-test"}}' \
        --dump-header "$headers_file" \
        --output "$response_file" \
        --write-out "%{http_code}"); then
        echo "Smoke test failed: request could not be completed" >&2
        exit 1
    fi

    if [[ "$status_code" == "200" ]]; then
        break
    fi

    # A newly associated API key may not be effective immediately.
    # Retry only HTTP 403; other failures must remain visible.
    if [[ "$status_code" == "403" && "$attempt" -lt "$max_attempts" ]]; then
        echo "HTTP 403 received; retrying in ${retry_delay_seconds}s to allow API Gateway propagation."
        sleep "$retry_delay_seconds"
        continue
    fi

    echo "Smoke test failed: HTTP $status_code" >&2
    exit 1
done

if ! jq -e \
    '. == {
        "status": "healthy",
        "message": "Request processed and saved."
    }' "$response_file" > /dev/null; then
    echo "Smoke test failed: unexpected response body" >&2
    exit 1
fi

if ! grep -Eiq \
    '^x-request-id:[[:space:]]*[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}[[:space:]]*$' \
    "$headers_file"; then
    echo "Smoke test failed: missing or invalid request ID" >&2
    exit 1
fi

echo "Smoke test passed: HTTP 200, valid response and request ID."
