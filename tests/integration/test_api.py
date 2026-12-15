
import json
import os
import uuid
from decimal import Decimal
from urllib.error import HTTPError
from urllib.request import Request, urlopen

import boto3
import pytest

@pytest.fixture(scope="module")
def configuration():
    return {
        "endpoint": os.environ["HEALTH_ENDPOINT_URL"],
        "api_key": os.environ["API_KEY"],
        "table_name": os.environ["DYNAMODB_TABLE_NAME"],
        "region": os.environ["AWS_DEFAULT_REGION"],
    }

@pytest.fixture(scope="module")
def table(configuration):
    dynamodb = boto3.resource(
        "dynamodb",
        region_name=configuration["region"],
    )

    return dynamodb.Table(configuration["table_name"])

def send_request(endpoint, body, api_key=None):
    headers = {
        "Content-Type": "application/json",
    }

    if api_key is not None:
        headers["x-api-key"] = api_key

    request = Request(
        endpoint,
        data=body.encode("utf-8"),
        headers=headers,
        method="POST",
    )

    try:
        with urlopen(request, timeout=30) as result:
            return (
                result.status,
                result.headers,
                json.loads(result.read().decode("utf-8")),
            )

    except HTTPError as error:
        with error:
            return (
                error.code,
                error.headers,
                json.loads(error.read().decode("utf-8")),
            )

def test_successful_request_and_persistence(
    configuration, table
):
    payload = {
        "service": "health-check",
        "source": "integration-test",
        "test_id": str(uuid.uuid4()),
    }

    status, headers, body = send_request(
        configuration["endpoint"],
        json.dumps({"payload": payload}),
        configuration["api_key"],
    )

    assert status == 200

    assert body == {
        "status": "healthy",
        "message": "Request processed and saved.",
    }

    request_id = headers.get("X-Request-Id")

    assert request_id is not None
    assert str(uuid.UUID(request_id)) == request_id

    result = table.get_item(
        Key={"request_id": request_id},
        ConsistentRead=True,
    )

    assert "Item" in result

    item = result["Item"]

    assert item["request_id"] == request_id
    assert item["payload"] == payload
    assert item["http_method"] == "POST"
    assert item["path"] == "/health"
    assert item["timestamp"].endswith("+00:00")
    assert item["api_gateway_request_id"]

    assert "headers" not in item
    assert "x-api-key" not in item
    assert "Authorization" not in item

def test_missing_api_key(configuration):
    status, headers, _ = send_request(
        configuration["endpoint"],
        '{"payload": "integration-test"}',
    )

    assert status == 403
    assert headers.get("X-Request-Id") is None

def test_invalid_api_key(configuration):
    status, headers, _ = send_request(
        configuration["endpoint"],
        '{"payload": "integration-test"}',
        "invalid-" + uuid.uuid4().hex,
    )

    assert status == 403
    assert headers.get("X-Request-Id") is None

@pytest.mark.parametrize(
    "body",
    [
        '{"message": "missing-payload"}',
        "{}",
        '{"payload":',
        "[]",
        "",
    ],
)
def test_invalid_request_body(configuration, body):
    status, headers, _ = send_request(
        configuration["endpoint"],
        body,
        configuration["api_key"],
    )

    assert status == 400
    assert headers.get("X-Request-Id") is None

def test_decimal_payload_persistence(configuration, table):
    status, headers, _ = send_request(
        configuration["endpoint"],
        '{"payload": {"amount": 123.45, "quantity": 2}}',
        configuration["api_key"],
    )

    assert status == 200

    request_id = headers.get("X-Request-Id")
    assert request_id is not None

    result = table.get_item(
        Key={"request_id": request_id},
        ConsistentRead=True,
    )

    assert "Item" in result

    payload = result["Item"]["payload"]

    assert payload["amount"] == Decimal("123.45")
    assert payload["quantity"] == Decimal("2")

def test_unique_request_ids(configuration, table):
    request_ids = set()

    for _ in range(2):
        status, headers, _ = send_request(
            configuration["endpoint"],
            '{"payload": "unique-request-test"}',
            configuration["api_key"],
        )

        assert status == 200

        request_id = headers.get("X-Request-Id")
        assert request_id is not None

        request_ids.add(request_id)

        result = table.get_item(
            Key={"request_id": request_id},
            ConsistentRead=True,
        )

        assert "Item" in result
        assert result["Item"]["request_id"] == request_id

    assert len(request_ids) == 2