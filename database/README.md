# Database

PostgreSQL 16 or later. This folder holds the database bootstrap script, versioned schema migrations and demo seed data. See [schema.md](schema.md) for the table design, booking rules and differences from the CPIT498 ERD.

Do not store real passenger identification details in the repository.

```text
database/
├── create_database.sql   # One-time bootstrap: role and database (needs a superuser)
├── migrations/           # Versioned schema changes, applied in order
├── seeds/                # Development-only data, safe to load repeatedly
│   ├── demo_seed.sql       # Booking, payment and review fixtures
│   └── showcase_trips.sql  # Six showcase trips shown by the app
└── schema.md             # Schema documentation
```

## 1. Bootstrap (once per machine)

Skip this step if the `marinego` role and database already exist. The script fails on existing objects rather than changing them.

```powershell
psql -U postgres -v db_password='your-password' -f create_database.sql
```

Then set the matching `DATABASE_URL` in `backend/.env`:

```text
DATABASE_URL=postgresql://marinego:your-password@localhost:5432/marinego
```

## 2. Migrate and seed

Run from `backend/` with the virtual environment active:

```powershell
python -m app.migrations status    # list pending migrations
python -m app.migrations upgrade   # apply pending migrations
python -m app.migrations seed      # load development data (requires an up-to-date schema)
```

`seed` runs only when `APP_ENV=development` is set in `backend/.env` (or the environment). It is never run automatically, so production databases contain no demo or showcase data.

`upgrade` applies all pending migrations in one transaction, so a failure leaves the database unchanged. Applied versions and checksums are recorded in `schema_migrations`. A migration that was edited after being applied is reported as an error.

## Adding a migration

1. Create `migrations/NNNN_short_description.sql` with the next four-digit number.
2. Write plain SQL without `BEGIN`/`COMMIT`; the runner wraps it in a transaction.
3. Never edit a migration that has been applied; add a new one instead.

Migrations are forward-only. Statements that cannot run inside a transaction, such as `CREATE INDEX CONCURRENTLY`, are not supported.

## Demo data

The seed creates one administrator, two boat owners, three customers, three listings, four bookings covering every booking type and status, and related passengers, documents, weather checks, mock payments, a review and notifications. All names are invented. Emails use the reserved `example.com` domain, passenger IDs use a `DEMO` prefix, and Firebase UIDs are placeholders. The seed does nothing if the demo administrator already exists. Its listings have no schedule, so the app does not show them.

The showcase seed creates two example operators (Horizon Sail and Coral Depths) and the six trips shown by the app, with photos, Arabic and English text, schedules and verified marina links. They are approved for display, marked `is_showcase`, and cannot be booked. The seed only inserts rows and does nothing if the showcase operators already exist, so it never changes listings created by other owners.
