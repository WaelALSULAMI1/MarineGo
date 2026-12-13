"""Simulated payment protection (escrow) of a booking (Issue #11): its states and the rules for changing them.

Prototype only. No money is charged, held or paid out, and no card, bank or payment-provider data exists.

Lifecycle (stored in `payment_protections`, migration 0012):

    pending ──customer pays──▶ held ──owner confirms, then customer confirms──▶ released
    pending ──cancelled──▶ cancelled (nothing was held, so nothing is refunded)
    held ──cancelled before departure──▶ refunded (in full)

- Paying holds the payment and confirms the booking together; it needs every passenger's details first, within the
  booking's hold time (`app.bookings.hold_expired`). An unpaid booking whose hold has run out is cancelled.
- Release needs both confirmations, after the trip's scheduled end, no dispute, and a listing, owner and boat that
  are not suspended by an administrator while the confirmations are given (the payment then stays held until they
  are restored). The owner confirms first; the customer's confirmation then releases the payment and completes the
  booking. The owner can never release it.
- A customer who disputes the trip instead keeps the payment held for review. Nothing is released or refunded
  automatically, whether or not anyone responds.

These functions only decide; `app.bookings` applies the changes in a transaction and the database checks them
again (constraints, the `payment_protections_enforce_trip_end` trigger, which checks the trip's end with the
database's clock, and the `payment_protections_enforce_transitions` trigger).
"""

from dataclasses import dataclass
from datetime import datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, Field

PaymentStatus = Literal["pending", "held", "released", "refunded", "cancelled"]
Refusal = Literal[
    "no_payment",
    "not_pending",
    "departed",
    "passengers_incomplete",
    "trip_unavailable",
    "not_held",
    "disputed",
    "trip_not_ended",
    "awaiting_owner",
    "already_confirmed",
    "hold_expired",
    "trip_suspended",
]
REFUSALS: dict[Refusal, str] = {
    "no_payment": "This booking has no simulated payment",
    "not_pending": "Only a pending booking with an unpaid simulated payment can be paid",
    "departed": "This trip has already departed",
    "passengers_incomplete": "Add every passenger's details before paying",
    "trip_unavailable": "This trip can no longer be booked, so it cannot be paid",
    "not_held": "Only a confirmed booking whose simulated payment is held can be completed",
    "disputed": "The customer disputed this trip; the simulated payment stays held for review",
    "trip_not_ended": "The trip can be confirmed as completed only after its scheduled end",
    "awaiting_owner": "The boat owner has not confirmed the trip yet",
    "already_confirmed": "You already confirmed that this trip took place",
    "hold_expired": "The time to pay for this booking has run out and its seats were released",
    "trip_suspended": "This trip is on hold under MarineGo review, so it cannot be confirmed now; the simulated "
    "payment stays held",
}
DISPUTE_REASON_MAX_LENGTH = 500
CANCELLATION_REASON_MAX_LENGTH = 200


class EscrowRefused(Exception):
    """409: the booking or its payment is not in a state that allows this action."""

    def __init__(self, reason: Refusal) -> None:
        super().__init__(REFUSALS[reason])
        self.reason = reason


class Payment(BaseModel):
    """The simulated payment of a booking, as the customer and the boat owner see it."""

    simulated: Literal[True] = Field(default=True, description="Always true: no real money is involved.")
    status: PaymentStatus
    amount_sar: Decimal
    trip_ends_at: datetime | None = Field(description="Completion can be confirmed from this time on.")
    owner_confirmed_at: datetime | None
    customer_confirmed_at: datetime | None
    disputed_at: datetime | None
    dispute_reason: str | None


class OwnerPayment(BaseModel):
    """What the boat owner sees of a booking's simulated payment: its state, never the amount or the customer."""

    simulated: Literal[True] = Field(default=True, description="Always true: no real money is involved.")
    status: PaymentStatus
    trip_ends_at: datetime | None = Field(description="Completion can be confirmed from this time on.")
    owner_confirmed_at: datetime | None
    disputed: bool = Field(description="The trip was disputed; the payment stays held for review.")


@dataclass(frozen=True)
class Escrow:
    """One `payment_protections` row."""

    payment_status: Literal["pending", "held", "refunded", "cancelled"]
    release_status: Literal["not_released", "released"]
    amount: Decimal
    trip_ends_at: datetime | None
    owner_confirmed_at: datetime | None
    customer_confirmed_at: datetime | None
    disputed_at: datetime | None
    dispute_reason: str | None

    @property
    def status(self) -> PaymentStatus:
        return "released" if self.release_status == "released" else self.payment_status

    def view(self) -> Payment:
        return Payment(
            status=self.status,
            amount_sar=self.amount,
            trip_ends_at=self.trip_ends_at,
            owner_confirmed_at=self.owner_confirmed_at,
            customer_confirmed_at=self.customer_confirmed_at,
            disputed_at=self.disputed_at,
            dispute_reason=self.dispute_reason,
        )

    def owner_view(self) -> OwnerPayment:
        return OwnerPayment(
            status=self.status,
            trip_ends_at=self.trip_ends_at,
            owner_confirmed_at=self.owner_confirmed_at,
            disputed=self.disputed_at is not None,
        )


def pay_refusal(
    escrow: Escrow | None, booking_status: str, departure_at: datetime, passengers_complete: bool, now: datetime
) -> Refusal | None:
    if escrow is None:
        return "no_payment"
    if booking_status != "pending" or escrow.status != "pending":
        return "not_pending"
    if departure_at <= now:
        return "departed"
    if not passengers_complete:
        return "passengers_incomplete"
    return None


def owner_confirm_refusal(
    escrow: Escrow | None, booking_status: str, now: datetime, trip_suspended: bool = False
) -> Refusal | None:
    """What every completion step needs: a confirmed booking with a held payment, no dispute, a trip that has ended
    and, for the confirmations, a listing, owner and boat that are not suspended (`trip_suspended`). The
    customer's confirmation and a dispute add their own condition to it; a dispute stays possible meanwhile."""
    if escrow is None:
        return "no_payment"
    if booking_status != "confirmed" or escrow.status != "held":
        return "not_held"
    if escrow.disputed_at is not None:
        return "disputed"
    if trip_suspended:
        return "trip_suspended"
    if escrow.trip_ends_at is None or now < escrow.trip_ends_at:
        return "trip_not_ended"
    return None


def customer_confirm_refusal(
    escrow: Escrow | None, booking_status: str, now: datetime, trip_suspended: bool = False
) -> Refusal | None:
    refusal = owner_confirm_refusal(escrow, booking_status, now, trip_suspended)
    if refusal is None and escrow is not None and escrow.owner_confirmed_at is None:
        return "awaiting_owner"
    return refusal


def dispute_refusal(escrow: Escrow | None, booking_status: str, now: datetime) -> Refusal | None:
    refusal = owner_confirm_refusal(escrow, booking_status, now)
    if refusal is None and escrow is not None and escrow.customer_confirmed_at is not None:
        return "already_confirmed"
    return refusal


def status_after_cancellation(escrow: Escrow) -> Literal["cancelled", "refunded"]:
    """A cancellation before departure refunds a held payment in full; an unpaid one is simply cancelled.

    Bookings with a released payment are completed and can no longer be cancelled."""
    if escrow.status == "pending":
        return "cancelled"
    if escrow.status == "held":
        return "refunded"
    raise ValueError(f"A {escrow.status} payment cannot be cancelled")
