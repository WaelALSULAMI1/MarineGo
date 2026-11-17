# MarineGo Backend

Python FastAPI service for MarineGo.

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

## Run

```powershell
uvicorn app.main:app --reload
```

| Endpoint | Purpose | Success |
|---|---|---|
| `GET /health` | Service is running | `200 {"status": "ok"}` |
| `GET /health/db` | PostgreSQL connection works | `200 {"status": "ok", "database": "connected"}`, otherwise `503` |

Interactive API docs are served at `http://127.0.0.1:8000/docs`.

## Test

```powershell
pytest
```

Tests replace the database dependency with a stub, so they run without PostgreSQL.

## Structure

```text
backend/
├── app/
│   ├── main.py        # Application factory and router registration
│   ├── config.py      # Settings loaded and validated from environment / .env
│   ├── database.py    # PostgreSQL connectivity check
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
