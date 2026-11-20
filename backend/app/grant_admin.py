"""Trusted, server-side way to make an existing customer an administrator.

The app never lets users choose the administrator role. Whoever runs this command needs
the database credentials from backend/.env, which only the project team has.

    python -m app.grant_admin someone@example.com
"""

import argparse
import sys
from collections.abc import Sequence

import psycopg
from pydantic import ValidationError

from app.config import get_settings


class GrantAdminError(Exception):
    pass


def grant_admin(connection: psycopg.Connection, email: str) -> None:
    with connection.transaction():
        row = connection.execute(
            "SELECT user_id, role FROM users WHERE lower(email) = lower(%s) FOR UPDATE",
            (email.strip(),),
        ).fetchone()
        if row is None:
            raise GrantAdminError("No MarineGo profile uses this email. The person must sign up in the app first.")
        user_id, role = row
        if role == "administrator":
            raise GrantAdminError("This account is already an administrator.")
        if role == "boat_owner":
            raise GrantAdminError("Boat owner accounts cannot become administrators. Use a separate customer account.")
        connection.execute("UPDATE users SET role = 'administrator' WHERE user_id = %s", (user_id,))
        connection.execute("INSERT INTO administrators (user_id) VALUES (%s)", (user_id,))


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="python -m app.grant_admin",
        description="Give the administrator role to an existing MarineGo customer account.",
    )
    parser.add_argument("email", help="email of a registered customer account")
    args = parser.parse_args(argv)

    try:
        settings = get_settings()
        with psycopg.connect(
            str(settings.database_url), autocommit=True, connect_timeout=settings.database_connect_timeout
        ) as connection:
            grant_admin(connection, args.email)
    except (GrantAdminError, ValidationError, psycopg.Error) as error:
        print(f"Error: {error}", file=sys.stderr)
        return 1
    print("Administrator role granted. The user sees it the next time the app loads their profile.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
