from fastapi import FastAPI

from app.errors import register_exception_handlers
from app.routers import health


def create_app() -> FastAPI:
    application = FastAPI(title="MarineGo API", version="0.1.0")
    register_exception_handlers(application)
    application.include_router(health.router)
    return application


app = create_app()
