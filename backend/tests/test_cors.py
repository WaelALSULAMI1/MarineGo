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


def test_an_internal_error_can_be_read_by_the_app() -> None:
    """Without the CORS header the browser hides the 500, and the app would report a lost connection instead."""
    application = create_app()

    @application.get("/failure")
    def failure() -> None:
        raise RuntimeError("internal detail")

    with TestClient(application, raise_server_exceptions=False) as test_client:
        response = test_client.get("/failure", headers={"Origin": "http://localhost:5000"})

    assert (response.status_code, response.json()) == (500, {"detail": "Internal server error"})
    assert response.headers[ALLOW_ORIGIN] == "http://localhost:5000"


def test_preflight_allows_authenticated_post(client: TestClient) -> None:
    response = client.options(
        "/me",
        headers={
            "Origin": "http://localhost:5000",
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "authorization, content-type",
        },
    )

    assert response.status_code == 200
    assert response.headers[ALLOW_ORIGIN] == "http://localhost:5000"


@pytest.mark.parametrize("method", ["PUT", "DELETE"])
def test_preflight_allows_owner_listing_changes(client: TestClient, method: str) -> None:
    response = client.options(
        "/owner/listings/1",
        headers={
            "Origin": "http://localhost:5000",
            "Access-Control-Request-Method": method,
            "Access-Control-Request-Headers": "authorization, content-type",
        },
    )

    assert response.status_code == 200


@pytest.mark.parametrize("method", ["PATCH", "TRACE"])
def test_preflight_rejects_other_methods(client: TestClient, method: str) -> None:
    response = client.options(
        "/me",
        headers={"Origin": "http://localhost:5000", "Access-Control-Request-Method": method},
    )

    assert response.status_code == 400
