# MarineGo

**MarineGo** is a university graduation project (CPIT499) at King Abdulaziz University. It is a cross-platform platform for browsing and booking marine trips in Saudi Arabia.

## Project status

CPIT498 planning and system design are completed. CPIT499 implementation is starting. This repository is an initial scaffold; application code has not been implemented yet.

## Planned stack

- **Frontend:** Flutter (Dart), mobile-first with cross-platform support
- **Backend:** Python + FastAPI (proposed implementation change from the CPIT498 Node.js plan)
- **Database:** PostgreSQL
- **Authentication:** Firebase Authentication
- **Notifications:** Firebase Cloud Messaging
- **Weather:** Marine weather API and weather-based recommendations

## Repository layout

```text
MarineGo/
├── mobile/       # Flutter application (to be initialized)
├── backend/      # Python FastAPI service (to be initialized)
├── database/     # Schema and migrations
├── docs/         # Project documentation
└── .gitignore
```

## Getting started

1. Clone the repository: `git clone https://github.com/WaelALSULAMI1/MarineGo.git`.
2. Open the folder in VS Code.
3. Complete [Issue #1: Setup Project Structure](https://github.com/WaelALSULAMI1/MarineGo/issues/1) to initialize Flutter, FastAPI, and PostgreSQL.
4. Add local environment settings using example files when provided; do not commit real secrets.

See the [GitHub Issues](https://github.com/WaelALSULAMI1/MarineGo/issues) for the implementation roadmap.

## Scope note

The payment-protection flow is a **prototype only**. Document review does not imply official governmental verification. Weather recommendations are advisory and do not replace official warnings.

## Contributors

- Wael Al-sulami
- Mohammed Bahsen
