import pytest
from pydantic import ValidationError

from app.config import Settings

VALID_URL = "postgresql://marinego:test-only@localhost:5432/marinego"


@pytest.fixture(autouse=True)
def clean_environment(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("DATABASE_URL", raising=False)
    monkeypatch.delenv("DATABASE_CONNECT_TIMEOUT", raising=False)


def load_settings() -> Settings:
    return Settings(_env_file=None)


def test_settings_read_from_environment(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("DATABASE_URL", VALID_URL)
    monkeypatch.setenv("DATABASE_CONNECT_TIMEOUT", "5")

    settings = load_settings()

    assert str(settings.database_url) == VALID_URL
    assert settings.database_connect_timeout == 5


def test_connect_timeout_has_default(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("DATABASE_URL", VALID_URL)

    assert load_settings().database_connect_timeout == 3


def test_database_url_is_required() -> None:
    with pytest.raises(ValidationError):
        load_settings()


def test_database_url_must_be_postgresql(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("DATABASE_URL", "mysql://marinego:test-only@localhost:3306/marinego")

    with pytest.raises(ValidationError):
        load_settings()


@pytest.mark.parametrize("timeout", ["0", "31", "fast"])
def test_connect_timeout_is_validated(monkeypatch: pytest.MonkeyPatch, timeout: str) -> None:
    monkeypatch.setenv("DATABASE_URL", VALID_URL)
    monkeypatch.setenv("DATABASE_CONNECT_TIMEOUT", timeout)

    with pytest.raises(ValidationError):
        load_settings()
