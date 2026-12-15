
import base64
import importlib
import json
import logging
import sys
import uuid
from decimal import Decimal
from pathlib import Path
from unittest.mock import MagicMock, patch

import pytest
from botocore.exceptions import ClientError, EndpointConnectionError

LAMBDA_DIR = Path(__file__).resolve().parents[2] / "lambda"

@pytest.fixture
def application(monkeypatch):
    monkeypatch.syspath_prepend(str(LAMBDA_DIR))
    monkeypatch.setenv(
        "DYNAMODB_TABLE_NAME",
        "test-health-check-requests-db",
    )

    mock_table = MagicMock()

    with patch("boto3.resource") as mock_resource:
        mock_resource.return_value.Table.return_value = mock_table

        monkeypatch.delitem(sys.modules, "handler", raising=False)
        handler = importlib.import_module("handler")

        mock_resource.assert_called_once_with("dynamodb")
        mock_resource.return_value.Table.assert_called_once_with(
            "test-health-check-requests-db"
        )

        yield handler, mock_table

        sys.modules.pop("handler", None)

def make_event(body, encoded=False):
    return {
        "httpMethod": "POST",
        "resource": "/health",
        "path": "/health",
        "headers": {
            "Content-Type": "application/json",
            "x-api-key": "test-secret-api-key",
            "Authorization": "test-secret-token",
            "Cookie": "test-secret-cookie",
        },
        "requestContext": {
            "requestId": "test-api-gateway-request-id",
        },
        "body": body,
        "isBase64Encoded": encoded,
    }

def test_successful_request(application):
    handler, table = application

    payload = {"service": "payments", "status": "operational"}
    event = make_event(json.dumps({"payload": payload}))

    result = handler.lambda_handler(event, None)

    assert result["statusCode"] == 200
    assert json.loads(result["body"]) == {
        "status": "healthy",
        "message": "Request processed and saved.",
    }

    assert result["headers"]["Content-Type"] == "application/json"
    assert result["headers"]["Cache-Control"] == "no-store"

    request_id = result["headers"]["X-Request-Id"]
    assert str(uuid.UUID(request_id)) == request_id

    table.put_item.assert_called_once()

    arguments = table.put_item.call_args.kwargs
    item = arguments["Item"]

    assert item["request_id"] == request_id
    assert item["payload"] == payload
    assert item["http_method"] == "POST"
    assert item["path"] == "/health"
    assert item["api_gateway_request_id"] == (
        "test-api-gateway-request-id"
    )
    assert item["timestamp"].endswith("+00:00")

    assert arguments["ConditionExpression"] == (
        "attribute_not_exists(request_id)"
    )

@pytest.mark.parametrize(
    "body",
    [
        None,
        "",
        "   ",
        "{invalid-json}",
        "{}",
        '{"message": "hello"}',
        "[]",
        '"hello"',
        "123",
        "null",
        "true",
        '{"payload": NaN}',
        '{"payload": Infinity}',
        '{"payload": -Infinity}',
        {"payload": "invalid-event-body"},
    ],
)
def test_invalid_requests(application, body):
    handler, table = application

    result = handler.lambda_handler(make_event(body), None)

    assert result["statusCode"] == 400
    assert json.loads(result["body"])["status"] == "error"

    table.put_item.assert_not_called()

def test_missing_body(application):
    handler, table = application

    event = make_event(None)
    del event["body"]

    result = handler.lambda_handler(event, None)

    assert result["statusCode"] == 400
    table.put_item.assert_not_called()

@pytest.mark.parametrize(
    "payload",
    [
        "hello",
        "",
        123,
        0,
        True,
        False,
        None,
        [],
        {},
        [1, 2, 3],
        {"service": "payments"},
    ],
)
def test_valid_payload_types(application, payload):
    handler, table = application

    event = make_event(json.dumps({"payload": payload}))
    result = handler.lambda_handler(event, None)

    assert result["statusCode"] == 200

    item = table.put_item.call_args.kwargs["Item"]
    assert item["payload"] == payload

def test_decimal_payload(application):
    handler, table = application

    event = make_event(
        '{"payload": {"amount": 123.45, "quantity": 2}}'
    )

    result = handler.lambda_handler(event, None)

    assert result["statusCode"] == 200

    payload = table.put_item.call_args.kwargs["Item"]["payload"]

    assert isinstance(payload["amount"], Decimal)
    assert payload["amount"] == Decimal("123.45")

    assert isinstance(payload["quantity"], Decimal)
    assert payload["quantity"] == Decimal("2")

def test_valid_base64_body(application):
    handler, table = application

    body = json.dumps({"payload": "base64-test"})
    encoded_body = base64.b64encode(
        body.encode("utf-8")
    ).decode("ascii")

    result = handler.lambda_handler(
        make_event(encoded_body, encoded=True),
        None,
    )

    assert result["statusCode"] == 200

    item = table.put_item.call_args.kwargs["Item"]
    assert item["payload"] == "base64-test"

@pytest.mark.parametrize(
    "body",
    [
        "invalid-base64!!!",
        "/w==",
    ],
)
def test_invalid_base64_body(application, body):
    handler, table = application

    result = handler.lambda_handler(
        make_event(body, encoded=True),
        None,
    )

    assert result["statusCode"] == 400
    table.put_item.assert_not_called()

def test_dynamodb_service_failure(application):
    handler, table = application

    table.put_item.side_effect = ClientError(
        {
            "Error": {
                "Code": "AccessDeniedException",
                "Message": "Sensitive internal AWS error",
            }
        },
        "PutItem",
    )

    result = handler.lambda_handler(
        make_event('{"payload": "test"}'),
        None,
    )

    assert result["statusCode"] == 500
    assert json.loads(result["body"]) == {
        "status": "error",
        "message": "Internal server error.",
    }

    assert "AccessDeniedException" not in result["body"]
    assert "Sensitive internal AWS error" not in result["body"]

def test_dynamodb_connection_failure(application):
    handler, table = application

    table.put_item.side_effect = EndpointConnectionError(
        endpoint_url="https://dynamodb.example.com"
    )

    result = handler.lambda_handler(
        make_event('{"payload": "test"}'),
        None,
    )

    assert result["statusCode"] == 500
    assert "dynamodb.example.com" not in result["body"]

def test_unexpected_persistence_failure(application):
    handler, table = application

    table.put_item.side_effect = RuntimeError(
        "Sensitive internal error"
    )

    result = handler.lambda_handler(
        make_event('{"payload": "test"}'),
        None,
    )

    assert result["statusCode"] == 500
    assert json.loads(result["body"])["message"] == (
        "Internal server error."
    )

def test_unique_request_ids(application):
    handler, table = application

    event = make_event('{"payload": "test"}')

    first = handler.lambda_handler(event, None)
    second = handler.lambda_handler(event, None)

    assert first["statusCode"] == 200
    assert second["statusCode"] == 200

    assert first["headers"]["X-Request-Id"] != (
        second["headers"]["X-Request-Id"]
    )

    assert table.put_item.call_count == 2

def test_sensitive_data_not_logged(application, caplog):
    handler, table = application

    event = make_event(
        '{"payload": "sensitive-payload-content"}'
    )

    with caplog.at_level(logging.INFO):
        result = handler.lambda_handler(event, None)

    assert result["statusCode"] == 200

    logged_data = repr(
        [record.__dict__ for record in caplog.records]
    )

    for sensitive_value in [
        "test-secret-api-key",
        "test-secret-token",
        "test-secret-cookie",
        "sensitive-payload-content",
    ]:
        assert sensitive_value not in logged_data

    assert "Incoming request received" in caplog.text
    assert "Request successfully persisted" in caplog.text

    request_id = result["headers"]["X-Request-Id"]

    assert any(
        getattr(record, "request_id", None) == request_id
        for record in caplog.records
    )

    item = table.put_item.call_args.kwargs["Item"]
    assert "headers" not in item
    assert "Authorization" not in item
    assert "x-api-key" not in item