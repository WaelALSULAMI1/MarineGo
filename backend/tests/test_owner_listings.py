"""Boat owner listing management against a real PostgreSQL schema, with real signed Firebase-style tokens."""

from collections.abc import Iterator
from decimal import Decimal
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.documents import REQUIRED_DOCUMENT_TYPES
from app.migrations import DEMO_SEED_FILE, SHOWCASE_SEED_FILE, load_seed
from tests.test_auth import (  # noqa: F401  (trusted_certificates is an autouse fixture)
    CUSTOMER_UID,
    OWNER_UID,
    auth_settings,
    bearer,
    build_client,
    make_token,
    register_customer,
    register_owner,
    trusted_certificates,
)

OTHER_OWNER_UID = "ownerUid0002"
OWNER = bearer(make_token(OWNER_UID, "owner.test@example.com"))
OTHER_OWNER = bearer(make_token(OTHER_OWNER_UID, "owner.two@example.com"))
CUSTOMER = bearer(make_token(CUSTOMER_UID, "customer.test@example.com"))
SHOWCASE_OWNER = bearer(make_token("showcase-owner-001", "showcase.owner.one@example.com"))
RED_SEA_MARINA_ID = 1  # Registry rows are inserted by migration 0009 in a fixed order.
RED_SEA_MARINA = ("مرسى البحر الأحمر، أبحر الشمالية، جدة", "Red Sea Marina, North Obhur, Jeddah",
                  "https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8")


def valid_body(**overrides: Any) -> dict[str, Any]:
    body: dict[str, Any] = {
        "title": "Sunset family cruise",
        "title_en": None,
        "description": "A calm two hour cruise along the Jeddah coast at sunset.",
        "description_en": None,
        "boat_details": "12 m motor yacht with shade, life jackets and a toilet.",
        "trip_type": "leisure_cruise",
        "booking_type": "shared",
        "price_sar": "175.50",
        "capacity": 10,
        "marina_id": RED_SEA_MARINA_ID,
        "start_time": "17:00",
        "end_time": "19:00",
        "cover_image": "leisure_sunset_sailboat.jpg",
    }
    return body | overrides


@pytest.fixture
def client(db: psycopg.Connection) -> Iterator[TestClient]:
    with build_client(db, auth_settings()) as test_client:
        register_owner(test_client)
        yield test_client


def create(client: TestClient, headers: dict[str, str] = OWNER, **overrides: Any) -> dict[str, Any]:
    response = client.post("/owner/listings", headers=headers, json=valid_body(**overrides))
    assert response.status_code == 201, response.text
    return response.json()


def set_status(db: psycopg.Connection, listing_id: int, status: str) -> None:
    """Stands in for the administrator review of Issue #7."""
    db.execute("UPDATE trip_listings SET status = %s WHERE listing_id = %s", (status, listing_id))


def add_required_documents(db: psycopg.Connection, listing_id: int) -> None:
    """Document rows as an upload creates them (test_documents.py covers real uploads and files)."""
    for index, document_type in enumerate(REQUIRED_DOCUMENT_TYPES):
        db.execute(
            """
            INSERT INTO documents (listing_id, document_type, storage_key, file_name, content_type, size_bytes)
            VALUES (%s, %s, %s, 'scan.pdf', 'application/pdf', 100)
            """,
            (listing_id, document_type, f"{listing_id:016x}{index:016x}"),
        )


def listing_count(db: psycopg.Connection) -> int:
    return db.execute("SELECT count(*) FROM trip_listings").fetchone()[0]


ENDPOINTS = [
    ("get", "/owner/listings"),
    ("post", "/owner/listings"),
    ("get", "/owner/listings/1"),
    ("put", "/owner/listings/1"),
    ("delete", "/owner/listings/1"),
    ("post", "/owner/listings/1/submit"),
    ("post", "/owner/listings/1/withdraw"),
    ("post", "/owner/listings/1/archive"),
    ("post", "/owner/listings/1/restore"),
]


# --- Access control ------------------------------------------------------------------------------


@pytest.mark.parametrize(("method", "path"), ENDPOINTS)
def test_unauthenticated_requests_are_rejected(client: TestClient, method: str, path: str) -> None:
    response = client.request(method, path, json=valid_body())

    assert response.status_code == 401


@pytest.mark.parametrize(("method", "path"), ENDPOINTS)
def test_customers_are_denied_owner_operations(
    client: TestClient, db: psycopg.Connection, method: str, path: str
) -> None:
    create(client)
    register_customer(client)

    response = client.request(method, path, headers=CUSTOMER, json=valid_body())

    assert response.status_code == 403
    assert listing_count(db) == 1


def test_signed_in_user_without_profile_is_denied(client: TestClient, db: psycopg.Connection) -> None:
    response = client.post("/owner/listings", headers=bearer(make_token("noProfileUid1")), json=valid_body())

    assert response.status_code == 403
    assert listing_count(db) == 0


# --- Creating ------------------------------------------------------------------------------------


def test_owner_creates_a_private_draft(client: TestClient, db: psycopg.Connection) -> None:
    listing = create(client)

    assert listing["status"] == "draft"
    assert listing["is_showcase"] is False
    assert listing["price_sar"] == "175.50"
    assert listing["duration_minutes"] == 120
    # Submitting waits for the required documents.
    assert listing["allowed_actions"] == ["edit", "archive", "delete"]
    assert listing["missing_documents"] == ["owner_id", "captain_license", "boat_license", "boat_registration"]
    row = db.execute(
        """
        SELECT u.firebase_uid, l.title, l.booking_type, l.price, l.capacity, l.start_time::text, l.status,
               l.is_showcase, l.boat_details
        FROM trip_listings l JOIN boat_owners o USING (owner_id) JOIN users u USING (user_id)
        WHERE l.listing_id = %s
        """,
        (listing["id"],),
    ).fetchone()
    assert row[0] == OWNER_UID
    assert row[1:] == (
        "Sunset family cruise", "shared", Decimal("175.50"), 10, "17:00:00", "draft",
        False, "12 m motor yacht with shade, life jackets and a toilet.",
    )
    assert client.get("/trips").json() == []
    assert client.get(f"/trips/{listing['id']}").status_code == 404


def test_response_hides_internal_identifiers(client: TestClient) -> None:
    created = client.post("/owner/listings", headers=OWNER, json=valid_body())
    listed = client.get("/owner/listings", headers=OWNER)
    text = created.text + listed.text

    # "owner_id" is also the name of a document type, so the field names are checked rather than the text.
    assert not {"owner_id", "user_id", "usable_document_types"} & (created.json().keys() | listed.json()[0].keys())
    for private_value in [OWNER_UID, "user_id", "firebase", "owner.test@example.com"]:
        assert private_value not in text


def test_text_is_normalized_and_arabic_is_accepted(client: TestClient) -> None:
    listing = create(
        client,
        title="  رحلة   صيد  صباحية ",
        title_en="  Morning   fishing ",
        description="  رحلة صيد ممتعة مع طاقم ذي خبرة.  \n\n\n\n  المعدات متوفرة.  ",
        boat_details="",
        price_sar=900,
    )

    assert listing["title"] == "رحلة صيد صباحية"
    assert listing["title_en"] == "Morning fishing"
    assert listing["description"] == "رحلة صيد ممتعة مع طاقم ذي خبرة.\n\nالمعدات متوفرة."
    assert listing["boat_details"] is None
    assert listing["price_sar"] == "900.00"


@pytest.mark.parametrize(
    "overrides",
    [
        pytest.param({"title": "   "}, id="blank-title"),
        pytest.param({"title": "ab"}, id="title-too-short"),
        pytest.param({"title": "a" * 121}, id="title-too-long"),
        pytest.param({"title": "12345"}, id="title-without-letters"),
        pytest.param({"title": "Trip\x00name"}, id="title-control-character"),
        pytest.param({"title": "Trip " + chr(0x202E) + "name"}, id="title-bidi-override"),
        pytest.param({"title_en": "!!"}, id="english-title-invalid"),
        pytest.param({"description": "Too short"}, id="description-too-short"),
        pytest.param({"description": "a" * 2001}, id="description-too-long"),
        pytest.param({"boat_details": "x" * 501}, id="boat-details-too-long"),
        pytest.param({"marina_id": 0}, id="marina-id-zero"),
        pytest.param({"marina_id": "1"}, id="marina-id-string"),
        pytest.param({"marina_id": None}, id="marina-id-null"),
        pytest.param({"marina_name": "My own marina"}, id="typed-marina"),
        pytest.param({"marina_maps_url": "https://maps.app.goo.gl/MQQBzPQXJHTsX6Jx8"}, id="typed-maps-url"),
        pytest.param({"price_sar": "0"}, id="price-zero"),
        pytest.param({"price_sar": "-10"}, id="price-negative"),
        pytest.param({"price_sar": "10.555"}, id="price-three-decimals"),
        pytest.param({"price_sar": "100000.01"}, id="price-too-high"),
        pytest.param({"price_sar": "abc"}, id="price-not-a-number"),
        pytest.param({"price_sar": "NaN"}, id="price-nan"),
        pytest.param({"price_sar": "Infinity"}, id="price-infinity"),
        pytest.param({"capacity": 0}, id="capacity-zero"),
        pytest.param({"capacity": 501}, id="capacity-too-high"),
        pytest.param({"capacity": 2.5}, id="capacity-fraction"),
        pytest.param({"capacity": "5"}, id="capacity-string"),
        pytest.param({"capacity": True}, id="capacity-boolean"),
        pytest.param({"trip_type": "party"}, id="unknown-trip-type"),
        pytest.param({"booking_type": "per_hour"}, id="unknown-booking-type"),
        pytest.param({"start_time": "19:00", "end_time": "17:00"}, id="ends-before-start"),
        pytest.param({"start_time": "17:00", "end_time": "17:00"}, id="no-duration"),
        pytest.param({"start_time": "17:00", "end_time": "17:15"}, id="duration-too-short"),
        pytest.param({"start_time": "06:00", "end_time": "18:30"}, id="duration-too-long"),
        pytest.param({"start_time": "17:00:30"}, id="time-with-seconds"),
        pytest.param({"start_time": "25:00"}, id="time-invalid"),
        pytest.param({"start_time": "17:00+03:00"}, id="time-with-zone"),
        pytest.param({"cover_image": "../../secret.jpg"}, id="cover-image-path"),
        pytest.param({"cover_image": "https://example.com/a.jpg"}, id="cover-image-url"),
        pytest.param({"status": "approved"}, id="self-approval"),
        pytest.param({"is_showcase": True}, id="showcase-flag"),
        pytest.param({"owner_id": 1}, id="owner-id"),
    ],
)
def test_invalid_listing_is_rejected_and_nothing_is_stored(
    client: TestClient, db: psycopg.Connection, overrides: dict[str, Any]
) -> None:
    response = client.post("/owner/listings", headers=OWNER, json=valid_body(**overrides))

    assert response.status_code == 422
    assert response.json()["detail"] == "Request validation failed"
    assert listing_count(db) == 0


@pytest.mark.parametrize("field", ["title", "description", "trip_type", "booking_type", "price_sar", "capacity",
                                   "marina_id", "start_time", "end_time"])
def test_required_fields_cannot_be_missing(client: TestClient, field: str) -> None:
    body = valid_body()
    del body[field]

    response = client.post("/owner/listings", headers=OWNER, json=body)

    assert response.status_code == 422


def test_marina_details_come_from_the_registry(client: TestClient, db: psycopg.Connection) -> None:
    listing = create(client)

    assert listing["marina_id"] == RED_SEA_MARINA_ID
    assert (listing["marina_name"], listing["marina_name_en"], listing["marina_maps_url"]) == RED_SEA_MARINA
    stored = db.execute(
        "SELECT marina_id, marina_location, marina_location_en, marina_maps_url FROM trip_listings"
    ).fetchone()
    assert stored == (RED_SEA_MARINA_ID, None, None, None)


@pytest.mark.parametrize("marina_id", [999, "inactive"])
def test_only_active_registered_marinas_can_be_chosen(
    client: TestClient, db: psycopg.Connection, marina_id: int | str
) -> None:
    listing = create(client)
    if marina_id == "inactive":
        db.execute("UPDATE marinas SET is_active = false WHERE marina_id = 2")
        marina_id = 2

    created = client.post("/owner/listings", headers=OWNER, json=valid_body(marina_id=marina_id))
    edited = client.put(f"/owner/listings/{listing['id']}", headers=OWNER, json=valid_body(marina_id=marina_id))

    for response in (created, edited):
        assert response.status_code == 422
        assert response.json() == {"detail": "Choose one of the registered marinas"}
    assert listing_count(db) == 1
    assert client.get(f"/owner/listings/{listing['id']}", headers=OWNER).json()["marina_id"] == RED_SEA_MARINA_ID


def test_owner_form_lists_the_active_registered_marinas(client: TestClient, db: psycopg.Connection) -> None:
    db.execute("UPDATE marinas SET is_active = false WHERE name_en LIKE 'Samaco%'")

    response = client.get("/owner/marinas", headers=OWNER)

    assert response.status_code == 200
    marinas = response.json()
    assert [marina["name_en"] for marina in marinas] == [
        "Al Ahlam Marina, South Obhur, Jeddah",
        "Al Budai Marina, South Corniche, Jeddah",
        "Al Lulua Marina, South Obhur, Jeddah",
        "Jeddah Municipality Marina, Obhur, Jeddah",
        "Jeddah Yacht Club & Marina, Obhur, Jeddah",
        "Red Sea Marina, North Obhur, Jeddah",
    ]
    assert set(marinas[0]) == {"id", "name", "name_en", "maps_url"}
    assert client.get("/owner/marinas").status_code == 401


def test_customers_cannot_list_owner_marinas(client: TestClient) -> None:
    register_customer(client)

    assert client.get("/owner/marinas", headers=CUSTOMER).status_code == 403


def test_validation_error_names_the_field(client: TestClient) -> None:
    response = client.post("/owner/listings", headers=OWNER, json=valid_body(capacity=0))

    assert [error["field"] for error in response.json()["errors"]] == ["body.capacity"]


# --- Listing, reading and ownership --------------------------------------------------------------


def test_owners_only_see_their_own_listings(client: TestClient) -> None:
    register_owner(client, OTHER_OWNER_UID, "owner.two@example.com")
    mine = create(client, title="My first trip")
    theirs = create(client, OTHER_OWNER, title="Their trip")

    assert [item["id"] for item in client.get("/owner/listings", headers=OWNER).json()] == [mine["id"]]
    assert [item["id"] for item in client.get("/owner/listings", headers=OTHER_OWNER).json()] == [theirs["id"]]
    assert client.get(f"/owner/listings/{mine['id']}", headers=OWNER).json()["title"] == "My first trip"


@pytest.mark.parametrize(
    ("method", "suffix"),
    [("get", ""), ("put", ""), ("delete", ""), ("post", "/submit"), ("post", "/archive")],
)
def test_another_owners_listing_cannot_be_read_or_changed(
    client: TestClient, db: psycopg.Connection, method: str, suffix: str
) -> None:
    register_owner(client, OTHER_OWNER_UID, "owner.two@example.com")
    theirs = create(client, OTHER_OWNER, title="Their trip")
    before = db.execute("SELECT * FROM trip_listings").fetchall()

    response = client.request(
        method, f"/owner/listings/{theirs['id']}{suffix}", headers=OWNER, json=valid_body(title="Hijacked")
    )

    assert response.status_code == 404
    assert response.json() == {"detail": "Listing not found"}
    assert db.execute("SELECT * FROM trip_listings").fetchall() == before


def test_unknown_listing_returns_404(client: TestClient) -> None:
    assert client.get("/owner/listings/999999", headers=OWNER).status_code == 404


@pytest.mark.parametrize("listing_id", ["0", "-1", "abc", "9223372036854775808"])
def test_invalid_listing_id_is_rejected(client: TestClient, listing_id: str) -> None:
    response = client.get(f"/owner/listings/{listing_id}", headers=OWNER)

    assert response.status_code == 422


# --- Editing -------------------------------------------------------------------------------------


def test_owner_edits_own_draft(client: TestClient, db: psycopg.Connection) -> None:
    listing = create(client)

    response = client.put(
        f"/owner/listings/{listing['id']}",
        headers=OWNER,
        json=valid_body(title="Updated cruise", booking_type="full_charter", price_sar="1200", capacity=8),
    )

    assert response.status_code == 200
    updated = response.json()
    assert (updated["title"], updated["booking_type"], updated["price_sar"], updated["capacity"]) == (
        "Updated cruise", "full_charter", "1200.00", 8,
    )
    assert updated["status"] == "draft"
    assert updated["updated_at"] > listing["updated_at"]
    assert db.execute("SELECT title, price FROM trip_listings").fetchone()[0] == "Updated cruise"


@pytest.mark.parametrize("status", ["pending_review", "approved", "archived"])
def test_listings_outside_draft_or_rejected_cannot_be_edited(
    client: TestClient, db: psycopg.Connection, status: str
) -> None:
    listing = create(client)
    set_status(db, listing["id"], status)

    response = client.put(f"/owner/listings/{listing['id']}", headers=OWNER, json=valid_body(title="Changed"))

    assert response.status_code == 409
    assert response.json() == {"detail": "This action is not allowed for the listing's current status"}
    assert db.execute("SELECT title, status FROM trip_listings").fetchone() == ("Sunset family cruise", status)


def test_editing_a_rejected_listing_returns_it_to_draft(client: TestClient, db: psycopg.Connection) -> None:
    listing = create(client)
    set_status(db, listing["id"], "rejected")

    response = client.put(f"/owner/listings/{listing['id']}", headers=OWNER, json=valid_body(title="Fixed trip"))

    assert response.status_code == 200
    assert response.json()["status"] == "draft"


def test_invalid_edit_changes_nothing(client: TestClient, db: psycopg.Connection) -> None:
    listing = create(client)
    before = db.execute("SELECT * FROM trip_listings").fetchall()

    response = client.put(f"/owner/listings/{listing['id']}", headers=OWNER, json=valid_body(price_sar="-1"))

    assert response.status_code == 422
    assert db.execute("SELECT * FROM trip_listings").fetchall() == before


# --- Lifecycle -----------------------------------------------------------------------------------


def test_review_lifecycle_and_public_visibility(client: TestClient, db: psycopg.Connection) -> None:
    listing_id = create(client)["id"]
    add_required_documents(db, listing_id)
    path = f"/owner/listings/{listing_id}"

    submitted = client.post(f"{path}/submit", headers=OWNER).json()
    assert submitted["status"] == "pending_review"
    assert submitted["allowed_actions"] == ["withdraw", "archive"]
    assert client.get("/trips").json() == []

    assert client.post(f"{path}/withdraw", headers=OWNER).json()["status"] == "draft"
    assert client.post(f"{path}/submit", headers=OWNER).json()["status"] == "pending_review"

    set_status(db, listing_id, "approved")
    owner_view = client.get(path, headers=OWNER).json()
    assert owner_view["allowed_actions"] == ["archive"]
    public = client.get(f"/trips/{listing_id}").json()
    assert public["booking_type"] == "shared"
    assert public["boat_details"] == "12 m motor yacht with shade, life jackets and a toilet."
    assert public["is_showcase"] is False
    assert client.get("/me", headers=OWNER).json()["verified_operator"] is True

    archived = client.post(f"{path}/archive", headers=OWNER).json()
    assert archived["status"] == "archived"
    assert archived["allowed_actions"] == ["restore"]
    assert client.get(f"/trips/{listing_id}").status_code == 404

    restored = client.post(f"{path}/restore", headers=OWNER).json()
    assert restored["status"] == "draft"
    assert client.get("/trips").json() == []


@pytest.mark.parametrize(
    ("status", "action"),
    [
        ("pending_review", "submit"),
        ("approved", "submit"),
        ("archived", "submit"),
        ("draft", "withdraw"),
        ("approved", "withdraw"),
        ("archived", "archive"),
        ("draft", "restore"),
        ("approved", "restore"),
    ],
)
def test_transitions_not_allowed_from_the_current_status_return_409(
    client: TestClient, db: psycopg.Connection, status: str, action: str
) -> None:
    listing = create(client)
    set_status(db, listing["id"], status)

    response = client.post(f"/owner/listings/{listing['id']}/{action}", headers=OWNER)

    assert response.status_code == 409
    assert db.execute("SELECT status FROM trip_listings").fetchone() == (status,)


def test_rejected_listing_can_be_resubmitted(client: TestClient, db: psycopg.Connection) -> None:
    listing = create(client)
    add_required_documents(db, listing["id"])
    set_status(db, listing["id"], "rejected")

    response = client.post(f"/owner/listings/{listing['id']}/submit", headers=OWNER)

    assert response.json()["status"] == "pending_review"


def test_owner_cannot_approve_or_reject_through_any_route(client: TestClient) -> None:
    listing = create(client)
    path = f"/owner/listings/{listing['id']}"

    for action in ["approve", "reject", "publish"]:
        assert client.post(f"{path}/{action}", headers=OWNER).status_code in (404, 405)
    assert client.put(path, headers=OWNER, json=valid_body(status="approved")).status_code == 422
    assert client.get(path, headers=OWNER).json()["status"] == "draft"


def test_incomplete_legacy_listing_cannot_be_submitted(client: TestClient, db: psycopg.Connection) -> None:
    owner_id = db.execute("SELECT owner_id FROM boat_owners").fetchone()[0]
    listing_id = db.execute(
        """
        INSERT INTO trip_listings (owner_id, title, trip_type, price, capacity, marina_location)
        VALUES (%s, 'Old listing', 'fishing', 100, 4, 'Old marina') RETURNING listing_id
        """,
        (owner_id,),
    ).fetchone()[0]

    listing = client.get(f"/owner/listings/{listing_id}", headers=OWNER).json()
    response = client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER)

    assert listing["duration_minutes"] is None
    assert "submit" not in listing["allowed_actions"]
    assert response.status_code == 409
    assert response.json() == {
        "detail": "Complete the listing details and upload every required document before submitting"
    }
    assert listing["marina_id"] is None and listing["marina_name"] == "Old marina"
    edited = client.put(f"/owner/listings/{listing_id}", headers=OWNER, json=valid_body())
    assert edited.status_code == 200
    assert (edited.json()["marina_id"], edited.json()["marina_name"]) == (RED_SEA_MARINA_ID, RED_SEA_MARINA[0])
    assert db.execute("SELECT marina_location FROM trip_listings WHERE listing_id = %s", (listing_id,)).fetchone() == (
        None,
    )
    assert client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER).status_code == 409
    add_required_documents(db, listing_id)
    assert client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER).status_code == 200


def test_legacy_listing_with_its_details_still_needs_a_registered_marina(
    client: TestClient, db: psycopg.Connection
) -> None:
    owner_id = db.execute("SELECT owner_id FROM boat_owners").fetchone()[0]
    listing_id = db.execute(
        """
        INSERT INTO trip_listings (owner_id, title, trip_type, booking_type, price, capacity, marina_location,
                                   description, start_time, end_time)
        VALUES (%s, 'Old listing', 'fishing', 'shared', 100, 4, 'Old marina', 'An older listing with details.',
                '09:00', '11:00')
        RETURNING listing_id
        """,
        (owner_id,),
    ).fetchone()[0]
    add_required_documents(db, listing_id)

    assert client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER).status_code == 409
    client.put(f"/owner/listings/{listing_id}", headers=OWNER, json=valid_body())
    assert client.post(f"/owner/listings/{listing_id}/submit", headers=OWNER).status_code == 200


def test_summary_counts_follow_the_owners_listings(client: TestClient, db: psycopg.Connection) -> None:
    first = create(client, title="First trip")
    add_required_documents(db, first["id"])
    create(client, title="Second trip")
    client.post(f"/owner/listings/{first['id']}/submit", headers=OWNER)

    counts = client.get("/owner/summary", headers=OWNER).json()["listing_counts"]

    assert counts == {"draft": 1, "pending_review": 1, "approved": 0, "rejected": 0, "archived": 0}


# --- Deleting ------------------------------------------------------------------------------------


def test_owner_deletes_own_draft(client: TestClient, db: psycopg.Connection) -> None:
    listing = create(client)

    response = client.delete(f"/owner/listings/{listing['id']}", headers=OWNER)

    assert response.status_code == 204
    assert listing_count(db) == 0
    assert client.get(f"/owner/listings/{listing['id']}", headers=OWNER).status_code == 404


@pytest.mark.parametrize("status", ["pending_review", "approved", "rejected", "archived"])
def test_only_drafts_can_be_deleted(client: TestClient, db: psycopg.Connection, status: str) -> None:
    listing = create(client)
    set_status(db, listing["id"], status)

    response = client.delete(f"/owner/listings/{listing['id']}", headers=OWNER)

    assert response.status_code == 409
    assert listing_count(db) == 1


def test_listing_with_bookings_is_kept_when_deletion_is_attempted(
    client: TestClient, db: psycopg.Connection
) -> None:
    listing_id = create(client)["id"]
    register_customer(client)
    set_status(db, listing_id, "approved")
    customer_id = db.execute("SELECT user_id FROM users WHERE role = 'customer'").fetchone()[0]
    db.execute(
        """
        INSERT INTO bookings (user_id, listing_id, booking_type, departure_at, seat_count)
        VALUES (%s, %s, 'shared', '2030-01-01 17:00+03', 2)
        """,
        (customer_id, listing_id),
    )
    client.post(f"/owner/listings/{listing_id}/archive", headers=OWNER)
    client.post(f"/owner/listings/{listing_id}/restore", headers=OWNER)

    response = client.delete(f"/owner/listings/{listing_id}", headers=OWNER)

    assert response.status_code == 409
    assert response.json() == {"detail": "Listings with bookings cannot be deleted; archive it instead"}
    assert db.execute("SELECT count(*) FROM bookings").fetchone() == (1,)


# --- Showcase protection -------------------------------------------------------------------------


@pytest.fixture
def showcase(db: psycopg.Connection) -> psycopg.Connection:
    load_seed(db, DEMO_SEED_FILE)
    load_seed(db, SHOWCASE_SEED_FILE)
    return db


def test_owners_cannot_see_or_change_showcase_trips(client: TestClient, showcase: psycopg.Connection) -> None:
    showcase_id = showcase.execute("SELECT min(listing_id) FROM trip_listings WHERE is_showcase").fetchone()[0]

    assert client.get("/owner/listings", headers=OWNER).json() == []
    assert client.get(f"/owner/listings/{showcase_id}", headers=OWNER).status_code == 404
    assert client.put(f"/owner/listings/{showcase_id}", headers=OWNER, json=valid_body()).status_code == 404
    assert client.post(f"/owner/listings/{showcase_id}/archive", headers=OWNER).status_code == 404


def test_showcase_listings_are_read_only_even_for_their_operator(
    client: TestClient, showcase: psycopg.Connection
) -> None:
    before = showcase.execute("SELECT * FROM trip_listings WHERE is_showcase ORDER BY listing_id").fetchall()
    own = client.get("/owner/listings", headers=SHOWCASE_OWNER).json()
    listing_id = own[0]["id"]

    assert len(own) == 4
    assert all(item["is_showcase"] and item["allowed_actions"] == [] for item in own)
    for method, suffix in [("put", ""), ("delete", ""), ("post", "/archive"), ("post", "/submit")]:
        response = client.request(method, f"/owner/listings/{listing_id}{suffix}", headers=SHOWCASE_OWNER,
                                  json=valid_body())
        assert response.status_code == 409
        assert response.json() == {"detail": "Showcase listings cannot be changed"}
    assert showcase.execute("SELECT * FROM trip_listings WHERE is_showcase ORDER BY listing_id").fetchall() == before


def test_public_browsing_is_unchanged_by_owner_drafts(client: TestClient, showcase: psycopg.Connection) -> None:
    create(client)

    trips = client.get("/trips").json()

    assert len(trips) == 6
    assert all(trip["is_showcase"] and trip["booking_type"] is None for trip in trips)


# --- Schema (migration 0003) ---------------------------------------------------------------------


@pytest.mark.parametrize(
    "assignment",
    [
        "booking_type = 'per_hour'",
        "boat_details = '   '",
        "updated_at = created_at - interval '1 day'",
    ],
)
def test_database_rejects_invalid_listing_values(
    client: TestClient, db: psycopg.Connection, assignment: str
) -> None:
    create(client)

    with pytest.raises(psycopg.errors.CheckViolation):
        db.execute(f"UPDATE trip_listings SET {assignment}")


def test_seeded_listings_have_no_booking_type(showcase: psycopg.Connection) -> None:
    rows = showcase.execute(
        "SELECT count(*), count(booking_type), bool_and(updated_at = created_at) FROM trip_listings"
    ).fetchone()

    assert rows == (9, 0, True)
