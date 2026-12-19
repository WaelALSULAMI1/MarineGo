# MarineGo

[![Release v1.0.0](https://img.shields.io/badge/Release-v1.0.0-007EC6?style=flat)](https://github.com/WaelALSULAMI1/MarineGo/releases/tag/v1.0.0)
[![Python 3.12](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)](backend/README.md)
[![FastAPI 0.163.1](https://img.shields.io/badge/FastAPI-0.163.1-009688?style=flat&logo=fastapi&logoColor=white)](backend/requirements.txt)
[![Flutter 3.50+](https://img.shields.io/badge/Flutter-3.50%2B-027DFD?style=flat&logo=flutter&logoColor=white)](mobile/README.md)
[![PostgreSQL 16+](https://img.shields.io/badge/PostgreSQL-16%2B-4169E1?style=flat&logo=postgresql&logoColor=white)](database/README.md)
[![Tests 1,366 Passed](https://img.shields.io/badge/Tests-1%2C366%20Passed-4C1?style=flat)](docs/system-testing.md)
[![AI Qwen3-8B](https://img.shields.io/badge/AI-Qwen3--8B-7557C8?style=flat)](docs/ai-evaluation.md)

**MarineGo** is a university graduation project (CPIT499) at King Abdulaziz University. It is a cross-platform platform for browsing and booking marine trips in Saudi Arabia.

## Project status

CPIT498 planning and system design are completed. The CPIT499 features (Issues #1–#13) are implemented: trip search and booking, passenger details, boat owner verification and listings, administrator review, a simulated payment-protection flow, ratings, in-app notifications and an AI weather assessment. Issue #14 (testing, bug fixing and demo preparation) is in progress.

## Stack

- **Frontend:** Flutter (Dart), mobile-first; developed for the web and Android, and tested on the web in Chrome (Android and Windows platform files are included, but no Android or Windows build has been tested)
- **Backend:** Python + FastAPI (changed from the CPIT498 Node.js plan; see [docs/decisions/backend-framework.md](docs/decisions/backend-framework.md))
- **Database:** PostgreSQL
- **Authentication:** Firebase Authentication (email and password)
- **Notifications:** in-app notifications stored in PostgreSQL; no push notifications
- **Weather:** Open-Meteo marine and weather forecasts, with a risk level and recommendation from a local AI service (Qwen3-8B with a QLoRA adapter); see [docs/ai-evaluation.md](docs/ai-evaluation.md)

## Repository layout

```text
MarineGo/
├── mobile/       # Flutter application
├── backend/      # Python FastAPI service
├── ml/           # Local AI weather-risk service (model weights, adapter and training data are kept outside Git)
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
   - [mobile/README.md](mobile/README.md): run the app
5. Copy example files such as `backend/.env.example` to `.env` for local settings; do not commit real secrets.

See the [GitHub Issues](https://github.com/WaelALSULAMI1/MarineGo/issues) for the implementation roadmap.

## Scope note

The payment-protection flow is a **prototype only**: no money is charged, held or paid out. Document review does not imply official governmental verification. Weather recommendations are advisory and do not replace official warnings.

## Contributors

- Wael Al-sulami
- Mohammed Ba-hassn
