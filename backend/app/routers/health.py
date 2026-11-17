from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Response, status
from pydantic import BaseModel

from app.database import Database, get_database

router = APIRouter(prefix="/health", tags=["health"])


class HealthResponse(BaseModel):
    status: Literal["ok"]


class DatabaseHealthResponse(BaseModel):
    status: Literal["ok", "error"]
    database: Literal["connected", "unavailable"]


@router.get("")
def health() -> HealthResponse:
    return HealthResponse(status="ok")


@router.get(
    "/db",
    responses={
        status.HTTP_503_SERVICE_UNAVAILABLE: {
            "model": DatabaseHealthResponse,
            "description": "PostgreSQL is unreachable",
        }
    },
)
def database_health(
    response: Response,
    database: Annotated[Database, Depends(get_database)],
) -> DatabaseHealthResponse:
    if database.is_available():
        return DatabaseHealthResponse(status="ok", database="connected")
    response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
    return DatabaseHealthResponse(status="error", database="unavailable")
