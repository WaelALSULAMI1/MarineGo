from functools import lru_cache
from pathlib import Path
from typing import Literal, Self

from pydantic import Field, PostgresDsn, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

ENV_FILE = Path(__file__).resolve().parents[1] / ".env"
# Private directory for uploaded listing documents. Not served by any route; ignored by Git.
DEFAULT_DOCUMENT_STORAGE_DIR = Path(__file__).resolve().parents[1] / "storage" / "documents"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=ENV_FILE, extra="ignore")

    database_url: PostgresDsn
    database_connect_timeout: int = Field(default=3, ge=1, le=30)
    app_env: Literal["development", "production"] = "production"
    firebase_project_id: str | None = Field(default=None, pattern=r"^[a-z0-9-]{4,40}$")
    firebase_auth_emulator_host: str | None = Field(default=None, pattern=r"^[A-Za-z0-9.-]+:\d{2,5}$")
    document_storage_dir: Path = DEFAULT_DOCUMENT_STORAGE_DIR
    max_document_bytes: int = Field(default=5 * 1024 * 1024, ge=1024, le=20 * 1024 * 1024)
    # Documents expiring within this many days are flagged for the reviewer. A project choice, not a regulation.
    document_expiry_warning_days: int = Field(default=30, ge=0, le=365)
    # How long an unpaid (pending) booking holds its seats. Expired holds are released on the next request that needs
    # them, so nothing runs in the background.
    booking_hold_minutes: int = Field(default=10, ge=1, le=1440)
    # Cache-aside TTL for weather forecasts. Expiry re-fetches on the next request; nothing refreshes on a timer.
    weather_cache_ttl_minutes: int = Field(default=180, ge=15, le=720)
    # The Open-Meteo Marine API serves at most 8 days.
    weather_forecast_days: int = Field(default=7, ge=1, le=8)
    weather_http_timeout_seconds: float = Field(default=8.0, gt=0, le=30)
    # Local MarineGo AI service (ml/marine_ai_service.py). Writing the recommendation takes a few seconds.
    marine_ai_url: str = Field(default="http://127.0.0.1:8765", pattern=r"^https?://[A-Za-z0-9.-]+(:\d{2,5})?$")
    marine_ai_timeout_seconds: float = Field(default=25.0, gt=0, le=120)

    @model_validator(mode="after")
    def emulator_only_in_development(self) -> Self:
        # The Admin SDK skips signature and expiry checks when the emulator is used.
        if self.firebase_auth_emulator_host and self.app_env != "development":
            raise ValueError("FIREBASE_AUTH_EMULATOR_HOST is only allowed when APP_ENV=development")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
