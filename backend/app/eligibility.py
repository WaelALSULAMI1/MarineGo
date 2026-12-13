"""Verification states and the eligibility rule shared by publishing, public search and booking.

The states are computed in SQL from the documents, boats and captains, so no stored flag can disagree with
them. A document counts while it is approved and not expired (Saudi date). Verification is MarineGo's own
check of the uploaded documents, not a government certification.
"""

from typing import Literal

import psycopg

DocumentState = Literal["verified", "pending", "expired", "rejected", "missing"]
OwnerStatus = Literal["unverified", "pending", "verified", "expired", "rejected", "suspended"]
BoatStatus = Literal["verified", "pending", "rejected", "incomplete", "suspended", "archived"]
CaptainStatus = Literal["verified", "pending", "expired", "rejected", "missing", "archived"]
Blocker = Literal[
    "owner_not_verified",
    "owner_suspended",
    "boat_missing",
    "boat_not_verified",
    "capacity_exceeds_boat",
    "captain_missing",
    "captain_not_verified",
    "marina_missing",
    "details_incomplete",
]

TODAY = "(now() AT TIME ZONE 'Asia/Riyadh')::date"


def document_state(document_type: str, subject: str) -> str:
    """SQL for the state of one document of a subject, e.g. subject `d.boat_id = b.boat_id`."""
    return f"""(
        SELECT CASE
            WHEN bool_or(d.validation_status = 'approved' AND (d.expiry_date IS NULL OR d.expiry_date >= {TODAY}))
                THEN 'verified'
            WHEN bool_or(d.validation_status = 'pending_review') THEN 'pending'
            WHEN bool_or(d.validation_status = 'approved') THEN 'expired'
            WHEN bool_or(d.validation_status IN ('rejected', 'revoked')) THEN 'rejected'
            ELSE 'missing'
        END
        FROM documents d
        WHERE d.listing_id IS NULL AND d.document_type = '{document_type}' AND {subject}
    )"""


IDENTITY_STATE = document_state("owner_id", "d.owner_id = o.owner_id")
OWNER_STATUS = f"""
    CASE WHEN o.suspended_at IS NOT NULL THEN 'suspended'
        ELSE replace({IDENTITY_STATE}, 'missing', 'unverified')
    END
"""

BOAT_LICENSE_STATE = document_state("boat_license", "d.boat_id = b.boat_id")
BOAT_REGISTRATION_STATE = document_state("boat_registration", "d.boat_id = b.boat_id")
BOAT_STATUS = f"""
    CASE
        WHEN b.is_archived THEN 'archived'
        WHEN b.suspended_at IS NOT NULL THEN 'suspended'
        WHEN b.review_status = 'rejected' THEN 'rejected'
        WHEN b.review_status = 'approved' AND {BOAT_LICENSE_STATE} = 'verified'
            AND {BOAT_REGISTRATION_STATE} = 'verified' THEN 'verified'
        WHEN b.review_status = 'pending_review' OR 'pending' IN ({BOAT_LICENSE_STATE}, {BOAT_REGISTRATION_STATE})
            THEN 'pending'
        ELSE 'incomplete'
    END
"""

CAPTAIN_LICENSE_STATE = document_state("captain_license", "d.captain_id = c.captain_id")
CAPTAIN_STATUS = f"CASE WHEN c.is_archived THEN 'archived' ELSE {CAPTAIN_LICENSE_STATE} END"

LISTING_BLOCKERS = f"""
    array_remove(ARRAY[
        CASE {OWNER_STATUS} WHEN 'verified' THEN NULL WHEN 'suspended' THEN 'owner_suspended'
            ELSE 'owner_not_verified' END,
        CASE WHEN l.boat_id IS NULL THEN 'boat_missing'
            WHEN {BOAT_STATUS} <> 'verified' THEN 'boat_not_verified'
            WHEN l.capacity > b.capacity THEN 'capacity_exceeds_boat' END,
        CASE WHEN l.captain_id IS NULL THEN 'captain_missing'
            WHEN {CAPTAIN_STATUS} <> 'verified' THEN 'captain_not_verified' END,
        CASE WHEN l.marina_id IS NULL THEN 'marina_missing' END,
        CASE WHEN l.description IS NULL OR l.booking_type IS NULL OR l.start_time IS NULL
            THEN 'details_incomplete' END
    ], NULL)
"""

# Adds `eligibility.blockers` to a query over `trip_listings l`: empty when the listing may be published and booked.
ELIGIBILITY = f"""
    CROSS JOIN LATERAL (
        SELECT {LISTING_BLOCKERS} AS blockers
        FROM boat_owners o
        LEFT JOIN boats b ON b.boat_id = l.boat_id
        LEFT JOIN captains c ON c.captain_id = l.captain_id
        WHERE o.owner_id = l.owner_id
    ) eligibility
"""

PUBLIC_LISTINGS = f"trip_listings l JOIN listing_marinas lm ON lm.listing_id = l.listing_id {ELIGIBILITY}"
# Customers see published listings whose requirements still hold. Showcase listings are display content and are
# never bookable (bookings_reject_showcase), so they are shown without verification.
VISIBLE_TO_CUSTOMERS = (
    "l.status = 'published' AND l.start_time IS NOT NULL AND (l.is_showcase OR cardinality(eligibility.blockers) = 0)"
)


# Listing `l`, its owner or its boat is suspended by an administrator. While it is, a trip that took place cannot be
# confirmed and its simulated payment stays held (app/escrow.py). Expired or revoked documents do not count here: a
# document can expire after the trip, and that must not hold back a trip that was eligible when it took place. Nor do
# draft and archived listings, whose past trips can still be completed.
TRIP_SUSPENDED = """(
    l.status = 'suspended'
    OR EXISTS (SELECT 1 FROM boat_owners so WHERE so.owner_id = l.owner_id AND so.suspended_at IS NOT NULL)
    OR EXISTS (SELECT 1 FROM boats sb WHERE sb.boat_id = l.boat_id AND sb.suspended_at IS NOT NULL)
)"""


def lock_listings(
    connection: psycopg.Connection, column: Literal["owner_id", "boat_id", "captain_id"], value: int
) -> None:
    """Locks the listings a verification change affects, as bookings do: a booking in progress finishes first,
    and a later one sees the change."""
    connection.execute(f"SELECT 1 FROM trip_listings WHERE {column} = %s FOR NO KEY UPDATE", (value,))
