from typing import Annotated

from fastapi import APIRouter, Depends, Response, status

from app.database import Database, get_database

router = APIRouter(prefix="/health", tags=["health"])


@router.get("")
def health() -> dict[str, str]:
    return {"status": "ok"}


@router.get("/db")
def database_health(
    response: Response,
    database: Annotated[Database, Depends(get_database)],
) -> dict[str, str]:
    if database.is_available():
        return {"status": "ok", "database": "connected"}
    response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
    return {"status": "error", "database": "unavailable"}
