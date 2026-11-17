from collections.abc import Iterator
from typing import Annotated

import psycopg
from fastapi import Depends

from app.config import Settings, get_settings


class Database:
    def __init__(self, url: str, connect_timeout: int) -> None:
        self._url = url
        self._connect_timeout = connect_timeout

    def is_available(self) -> bool:
        try:
            with psycopg.connect(self._url, connect_timeout=self._connect_timeout) as connection:
                connection.execute("SELECT 1")
        except psycopg.Error:
            return False
        return True


def get_database(settings: Annotated[Settings, Depends(get_settings)]) -> Database:
    return Database(str(settings.database_url), settings.database_connect_timeout)


def get_connection(settings: Annotated[Settings, Depends(get_settings)]) -> Iterator[psycopg.Connection]:
    with psycopg.connect(
        str(settings.database_url),
        connect_timeout=settings.database_connect_timeout,
        autocommit=True,
    ) as connection:
        yield connection
