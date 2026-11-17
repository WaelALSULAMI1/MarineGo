from collections.abc import Iterator

from typing import Any

import pytest
from fastapi import APIRouter
from fastapi.testclient import TestClient
from pydantic import BaseModel, Field

from app.config import Settings, get_settings
from app.errors import VALIDATION_ERROR_RESPONSES
from app.main import create_app


class SampleRequest(BaseModel):
    national_id: str = Field(pattern=r"^[A-Z0-9]{5,20}$")
    seat_count: int = Field(gt=0)


@pytest.fixture
def client() -> Iterator[TestClient]:
    application = create_app()
    router = APIRouter(responses=VALIDATION_ERROR_RESPONSES)

    @router.post("/sample")
    def sample(body: SampleRequest) -> SampleRequest:
        return body

    application.include_router(router)

    @application.get("/failure")
    def failure() -> None:
        raise RuntimeError("password=test-only-secret")

    with TestClient(application, raise_server_exceptions=False) as test_client:
        yield test_client


def test_valid_request_is_accepted(client: TestClient) -> None:
    response = client.post("/sample", json={"national_id": "DEMO000001", "seat_count": 2})

    assert response.status_code == 200
    assert response.json() == {"national_id": "DEMO000001", "seat_count": 2}


def test_validation_error_lists_fields_without_echoing_input(client: TestClient) -> None:
    response = client.post("/sample", json={"national_id": "demo-secret-id", "seat_count": 0})

    assert response.status_code == 422
    body = response.json()
    assert body["detail"] == "Request validation failed"
    assert {error["field"] for error in body["errors"]} == {"body.national_id", "body.seat_count"}
    assert "demo-secret-id" not in response.text


def resolve(openapi: dict[str, Any], schema: dict[str, Any]) -> dict[str, Any]:
    name = schema["$ref"].removeprefix("#/components/schemas/")
    return openapi["components"]["schemas"][name]


def test_documented_validation_schema_matches_response(client: TestClient) -> None:
    openapi = client.get("/openapi.json").json()
    documented = openapi["paths"]["/sample"]["post"]["responses"]["422"]
    body_schema = resolve(openapi, documented["content"]["application/json"]["schema"])
    error_schema = resolve(openapi, body_schema["properties"]["errors"]["items"])

    body = client.post("/sample", json={"seat_count": "many"}).json()

    assert "HTTPValidationError" not in openapi["components"]["schemas"]
    assert set(body) == set(body_schema["properties"]) == set(body_schema["required"])
    assert isinstance(body["detail"], str)
    assert body["errors"]
    for error in body["errors"]:
        assert set(error) == set(error_schema["properties"]) == set(error_schema["required"])
        assert all(isinstance(value, str) for value in error.values())


def test_application_does_not_document_default_validation_schema() -> None:
    schemas = create_app().openapi().get("components", {}).get("schemas", {})

    assert "HTTPValidationError" not in schemas


def test_malformed_json_is_a_validation_error(client: TestClient) -> None:
    response = client.post("/sample", content="{", headers={"Content-Type": "application/json"})

    assert response.status_code == 422
    assert response.json()["detail"] == "Request validation failed"


def test_unknown_route_returns_json_404(client: TestClient) -> None:
    response = client.get("/does-not-exist")

    assert response.status_code == 404
    assert response.json() == {"detail": "Not Found"}


def test_wrong_method_returns_json_405(client: TestClient) -> None:
    response = client.post("/health")

    assert response.status_code == 405
    assert response.json() == {"detail": "Method Not Allowed"}


def test_unhandled_exception_hides_details(client: TestClient) -> None:
    response = client.get("/failure")

    assert response.status_code == 500
    assert response.json() == {"detail": "Internal server error"}
    assert "test-only-secret" not in response.text


def test_missing_configuration_hides_details(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("DATABASE_URL", raising=False)
    application = create_app()
    application.dependency_overrides[get_settings] = lambda: Settings(_env_file=None)

    with TestClient(application, raise_server_exceptions=False) as test_client:
        response = test_client.get("/health/db")

    assert response.status_code == 500
    assert response.json() == {"detail": "Internal server error"}
