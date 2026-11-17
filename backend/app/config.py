from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, PostgresDsn
from pydantic_settings import BaseSettings, SettingsConfigDict

ENV_FILE = Path(__file__).resolve().parents[1] / ".env"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=ENV_FILE, extra="ignore")

    database_url: PostgresDsn
    database_connect_timeout: int = Field(default=3, ge=1, le=30)
    app_env: Literal["development", "production"] = "production"


@lru_cache
def get_settings() -> Settings:
    return Settings()
