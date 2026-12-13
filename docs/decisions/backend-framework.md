# Decision: Python FastAPI instead of Node.js for the backend

**Status:** Accepted for CPIT499 implementation (Issue #3)

## Context

The CPIT498 design proposed a Node.js backend. The backend's role is unchanged: one shared REST API that the Flutter clients use for trip listings, bookings, passenger details, document review, weather recommendations, mock payment protection, ratings and notifications, backed by PostgreSQL and using Firebase Authentication.

## Decision

Implement the backend in Python 3.12 with FastAPI.

## Reasons

- **Validation built in:** request and response bodies are declared as Pydantic models, so invalid input is rejected with a `422` before reaching application code.
- **API documentation generated automatically:** the OpenAPI specification (`/openapi.json`) and interactive docs (`/docs`) come from the same code, so they stay in sync with the Flutter client's needs.
- **One language for API and data logic:** the weather recommendation rules and data checks can be written in Python, next to the API code.
- **Testing:** pytest and FastAPI's `TestClient` test endpoints without starting a server, and dependencies such as the database can be replaced in tests.
- **Mature, open-source stack:** FastAPI, Pydantic, Uvicorn and psycopg are widely used and freely licensed (see [backend/README.md](../../backend/README.md)).

## What does not change

- System scope, functional requirements, use cases and the ERD from CPIT498.
- Flutter frontend, PostgreSQL database and Firebase Authentication.
- The REST API style between the clients and the backend.
- Payment protection remains a prototype, and weather recommendations remain advisory.

## Consequences

- Backend code, setup and tests follow Python tooling (`venv`, `pip`, `pytest`) instead of `npm`.
- Report chapters that name Node.js should refer to this decision in the CPIT499 documentation.

## Later change

Weather recommendations were first planned as rules written in Python. Since Issue #10 the risk level and the recommendation come from a local AI service (`ml/marine_ai_service.py`), and the backend only calls it; see [ai-evaluation.md](../ai-evaluation.md). Python still serves both the API and the AI service.
