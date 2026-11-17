from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.errors import register_exception_handlers
from app.routers import health, trips

LOCAL_DEVELOPMENT_ORIGINS = r"^http://(localhost|127\.0\.0\.1)(:\d+)?$"


def create_app() -> FastAPI:
    application = FastAPI(title="MarineGo API", version="0.1.0")
    application.add_middleware(
        CORSMiddleware,
        allow_origin_regex=LOCAL_DEVELOPMENT_ORIGINS,
        allow_methods=["GET"],
    )
    register_exception_handlers(application)
    application.include_router(health.router)
    application.include_router(trips.router)
    return application


app = create_app()
