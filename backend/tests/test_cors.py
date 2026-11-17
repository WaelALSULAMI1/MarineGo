from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient

from app.main import create_app

ALLOW_ORIGIN = "access-control-allow-origin"


@pytest.fixture
def client() -> Iterator[TestClient]:
    with TestClient(create_app()) as test_client:
        yield test_client


@pytest.mark.parametrize("origin", ["http://localhost:53124", "http://127.0.0.1:8080", "http://localhost"])
def test_local_development_origins_are_allowed(client: TestClient, origin: str) -> None:
    response = client.get("/health", headers={"Origin": origin})

    assert response.status_code == 200
    assert response.headers[ALLOW_ORIGIN] == origin


@pytest.mark.parametrize(
    "origin",
    ["https://example.com", "http://localhost.example.com", "https://localhost:3000"],
)
def test_other_origins_are_not_allowed(client: TestClient, origin: str) -> None:
    response = client.get("/health", headers={"Origin": origin})

    assert ALLOW_ORIGIN not in response.headers


def test_preflight_only_allows_get(client: TestClient) -> None:
    response = client.options(
        "/health",
        headers={"Origin": "http://localhost:5000", "Access-Control-Request-Method": "POST"},
    )

    assert response.status_code == 400
