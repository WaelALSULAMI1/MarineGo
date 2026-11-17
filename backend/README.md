# MarineGo Backend

Python FastAPI service for MarineGo. See [docs/decisions/backend-framework.md](../docs/decisions/backend-framework.md) for why FastAPI replaces the Node.js backend proposed in CPIT498.

## Requirements

- Python 3.12
- PostgreSQL 16 or later (see [database/README.md](../database/README.md))

## Setup

```powershell
cd backend
py -3.12 -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
Copy-Item .env.example .env
```

Edit `.env` and set `DATABASE_URL` to your local PostgreSQL credentials. `.env` is ignored by Git.

Create the schema and optional demo data:

```powershell
python -m app.migrations upgrade
python -m app.migrations seed
```

See [database/README.md](../database/README.md) for details.

## Run

```powershell
uvicorn app.main:app --reload
```

| Endpoint | Purpose | Success |
|---|---|---|
| `GET /health` | Service is running | `200 {"status": "ok"}` |
| `GET /health/db` | PostgreSQL connection works | `200 {"status": "ok", "database": "connected"}`, otherwise `503` |

Interactive API docs are served at `http://127.0.0.1:8000/docs` and the OpenAPI specification at `/openapi.json`.

Errors are always JSON with a `detail` message. Validation errors (`422`) also list each invalid `field` and `message`, without repeating the submitted values. Routers whose endpoints accept input pass `responses=VALIDATION_ERROR_RESPONSES` from `app/errors.py`, so OpenAPI documents this format instead of FastAPI's default. Unexpected errors return `500 {"detail": "Internal server error"}`; the traceback appears only in the server log.

## Test

```powershell
pytest
```

API tests replace the database dependency with a stub, except one `/health/db` test that uses the real database. Schema and migration tests run against the PostgreSQL server in `DATABASE_URL`. Each test creates its own temporary schema and drops it afterwards, so existing data is not touched. If PostgreSQL is unreachable, these tests are skipped.

## Structure

```text
backend/
├── app/
│   ├── main.py        # Application factory and router registration
│   ├── config.py      # Settings loaded and validated from environment / backend/.env
│   ├── database.py    # PostgreSQL connectivity check
│   ├── errors.py      # JSON error handlers
│   ├── migrations.py  # Migration runner and seed loader (python -m app.migrations)
│   └── routers/
│       └── health.py  # Health endpoints
└── tests/
```

## Dependencies

| Package | Purpose | License |
|---|---|---|
| fastapi | Web framework | MIT |
| uvicorn | ASGI server | BSD-3-Clause |
| pydantic-settings | Typed configuration from environment variables | MIT |
| psycopg (v3) | PostgreSQL driver | LGPL-3.0 |
| pytest (dev) | Test runner | MIT |
| httpx (dev) | HTTP client used by FastAPI's `TestClient` | BSD-3-Clause |

All are free and open source. psycopg is LGPL-licensed; it is used unmodified as a library, which LGPL permits, but confirm it is acceptable under university policy.
