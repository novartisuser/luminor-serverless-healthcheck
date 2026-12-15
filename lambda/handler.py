
import base64
import binascii
import json
import logging
import os
import uuid
from datetime import datetime, timezone
from decimal import Decimal

import boto3
from botocore.exceptions import BotoCoreError, ClientError


logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

dynamodb = boto3.resource("dynamodb")
table = dynamodb.Table(os.environ["DYNAMODB_TABLE_NAME"])


def response(status_code, body, request_id):
    return {
        "statusCode": status_code,
        "headers": {
            "Content-Type": "application/json",
            "X-Request-Id": request_id,
            "Cache-Control": "no-store",
        },
        "body": json.dumps(body),
    }


def reject_invalid_constant(value):
    raise ValueError("Invalid JSON numeric constant")


def parse_request(event):
    body = event.get("body")

    if not isinstance(body, str) or not body.strip():
        raise ValueError("Request body is required.")

    if event.get("isBase64Encoded", False):
        try:
            body = base64.b64decode(
                body, validate=True
            ).decode("utf-8")
        except (binascii.Error, UnicodeError, ValueError) as error:
            raise ValueError("Invalid request body encoding.") from error

    try:
        request_body = json.loads(
            body,
            parse_float=Decimal,
            parse_int=Decimal,
            parse_constant=reject_invalid_constant,
        )
    except (ValueError, RecursionError) as error:
        raise ValueError("Request body must contain valid JSON.") from error

    if not isinstance(request_body, dict):
        raise ValueError("Request body must be a JSON object.")

    if "payload" not in request_body:
        raise ValueError("Request body must contain a payload field.")

    return request_body


def lambda_handler(event, context):
    request_id = str(uuid.uuid4())
    timestamp = datetime.now(timezone.utc).isoformat()

    request_metadata = {
        "request_id": request_id,
        "http_method": event.get("httpMethod", "UNKNOWN"),
        "path": event.get("resource", "/health"),
        "api_gateway_request_id": event.get(
            "requestContext", {}
        ).get("requestId", ""),
    }

    logger.info(
        "Incoming request received",
        extra=request_metadata,
    )

    try:
        request_body = parse_request(event)
    except ValueError as error:
        logger.warning(
            "Request validation failed",
            extra={
                **request_metadata,
                "status_code": 400,
            },
        )

        return response(
            400,
            {
                "status": "error",
                "message": str(error),
            },
            request_id,
        )

    try:
        table.put_item(
            Item={
                **request_metadata,
                "timestamp": timestamp,
                "payload": request_body["payload"],
            },
            ConditionExpression="attribute_not_exists(request_id)",
        )

    except (ClientError, BotoCoreError) as error:
        logger.error(
            "DynamoDB request persistence failed",
            extra={
                **request_metadata,
                "error_type": type(error).__name__,
                "status_code": 500,
            },
        )

        return response(
            500,
            {
                "status": "error",
                "message": "Internal server error.",
            },
            request_id,
        )

    except Exception as error:
        logger.error(
            "Unexpected request processing error",
            extra={
                **request_metadata,
                "error_type": type(error).__name__,
                "status_code": 500,
            },
        )

        return response(
            500,
            {
                "status": "error",
                "message": "Internal server error.",
            },
            request_id,
        )

    logger.info(
        "Request successfully persisted",
        extra={
            **request_metadata,
            "status_code": 200,
        },
    )

    return response(
        200,
        {
            "status": "healthy",
            "message": "Request processed and saved.",
        },
        request_id,
    )
