# MarineGo

**MarineGo** is a university graduation project (CPIT499) at King Abdulaziz University. It is a cross-platform platform for browsing and booking marine trips in Saudi Arabia.

## Project status

CPIT498 planning and system design are completed. CPIT499 implementation is in progress. The development environment is set up: a Flutter application shell, a FastAPI service with health endpoints, and PostgreSQL connection configuration.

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
├── mobile/       # Flutter application
├── backend/      # Python FastAPI service
├── ml/           # Local AI weather-risk service (model weights are kept outside Git)
├── database/     # Database setup, schema and migrations
├── docs/         # Project documentation
└── .gitignore
```

## Getting started

1. Clone the repository: `git clone https://github.com/WaelALSULAMI1/MarineGo.git`.
2. Open the folder in VS Code.
3. Install the prerequisites: Python 3.12, Flutter SDK 3.50+, and PostgreSQL 16+.
4. Set up each part by following its guide:
   - [database/README.md](database/README.md): create the local database
   - [backend/README.md](backend/README.md): configure `.env` and run the API
   - [mobile/README.md](mobile/README.md): generate platform folders and run the app
5. Copy example files such as `backend/.env.example` to `.env` for local settings; do not commit real secrets.

See the [GitHub Issues](https://github.com/WaelALSULAMI1/MarineGo/issues) for the implementation roadmap.

## Scope note

The payment-protection flow is a **prototype only**. Document review does not imply official governmental verification. Weather recommendations are advisory and do not replace official warnings.

## Contributors

- Wael Al-sulami
- Mohammed Ba-hassn
