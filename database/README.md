# Database

PostgreSQL is the project database. Database schema, migrations, and safe demonstration data belong here.

Full schema implementation is tracked separately in [Issue #2](https://github.com/WaelALSULAMI1/MarineGo/issues/2). Do not store real passenger identification details in the repository.

## Local setup

1. Install PostgreSQL 16 or later and make sure `psql` is on your `PATH`.
2. Create the application role and database, choosing your own password:

   ```powershell
   psql -U postgres -v db_password='your-password' -f create_database.sql
   ```

3. Set the matching `DATABASE_URL` in `backend/.env`:

   ```text
   DATABASE_URL=postgresql://marinego:your-password@localhost:5432/marinego
   ```

4. Start the backend and check `GET /health/db` returns `200`.
