from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient

from app.database import get_database
from app.main import create_app


class StubDatabase:
    def __init__(self, available: bool) -> None:
        self._available = available

    def is_available(self) -> bool:
        return self._available


def make_client(database_available: bool) -> TestClient:
    application = create_app()
    application.dependency_overrides[get_database] = lambda: StubDatabase(database_available)
    return TestClient(application)


@pytest.fixture
def client() -> Iterator[TestClient]:
    with make_client(database_available=True) as test_client:
        yield test_client


def test_health_returns_ok(client: TestClient) -> None:
    response = client.get("/health")

    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_database_health_when_connected(client: TestClient) -> None:
    response = client.get("/health/db")

    assert response.status_code == 200
    assert response.json() == {"status": "ok", "database": "connected"}


def test_database_health_when_unavailable() -> None:
    with make_client(database_available=False) as test_client:
        response = test_client.get("/health/db")

    assert response.status_code == 503
    assert response.json() == {"status": "error", "database": "unavailable"}


def test_database_health_with_real_postgresql(database_url: str) -> None:
    with TestClient(create_app()) as test_client:
        response = test_client.get("/health/db")

    assert response.status_code == 200
    assert response.json() == {"status": "ok", "database": "connected"}


def test_openapi_documents_health_endpoints(client: TestClient) -> None:
    response = client.get("/openapi.json")

    assert response.status_code == 200
    paths = response.json()["paths"]
    assert set(paths) >= {"/health", "/health/db"}
    assert {"200", "503"} <= set(paths["/health/db"]["get"]["responses"])


def test_swagger_ui_is_served(client: TestClient) -> None:
    response = client.get("/docs")

    assert response.status_code == 200
    assert "text/html" in response.headers["content-type"]
