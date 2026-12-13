from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.errors import register_exception_handlers
from app.routers import admin, bookings, documents, health, me, owner, trips

LOCAL_DEVELOPMENT_ORIGINS = r"^http://(localhost|127\.0\.0\.1)(:\d+)?$"


def create_app() -> FastAPI:
    application = FastAPI(title="MarineGo API", version="0.1.0")
    register_exception_handlers(application)
    application.include_router(health.router)
    application.include_router(trips.router)
    application.include_router(me.router)
    application.include_router(owner.router)
    application.include_router(documents.router)
    application.include_router(admin.router)
    application.include_router(bookings.router)
    # Added with add_middleware, CORS would not cover the 500 of an unhandled error, which Starlette sends from outside
    # it. The browser would then hide the response, and the app would report a lost connection instead.
    application.middleware_stack = CORSMiddleware(
        application.build_middleware_stack(),
        allow_origin_regex=LOCAL_DEVELOPMENT_ORIGINS,
        allow_methods=["GET", "POST", "PUT", "DELETE"],
        allow_headers=["Authorization", "Content-Type", "X-Document-Name"],
    )
    return application


app = create_app()
