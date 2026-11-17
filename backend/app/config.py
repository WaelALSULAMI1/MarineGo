from functools import lru_cache

from pydantic import Field, PostgresDsn
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: PostgresDsn
    database_connect_timeout: int = Field(default=3, ge=1, le=30)


@lru_cache
def get_settings() -> Settings:
    return Settings()
