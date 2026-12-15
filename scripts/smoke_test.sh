
#!/usr/bin/env bash

set -euo pipefail

: "${HEALTH_ENDPOINT_URL:?HEALTH_ENDPOINT_URL is required}"
: "${API_KEY:?API_KEY is required}"

response_file=$(mktemp)
headers_file=$(mktemp)

trap 'rm -f "$response_file" "$headers_file"' EXIT

echo "Running health check smoke test..."

status_code=$(curl \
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
    --write-out "%{http_code}")

if [[ "$status_code" != "200" ]]; then
    echo "Smoke test failed: HTTP $status_code" >&2
    exit 1
fi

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