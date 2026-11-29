"""Booking rules that differ between the two ways a trip is sold (Strategy pattern).

A listing is sold either per seat (`shared`) or as the whole boat (`full_charter`). The two differ in exactly
three rules, and each strategy owns its version of them:

- how many people one booking may bring (party size),
- what the booking costs,
- whether a departure can still take the booking, given what is already reserved on it.

The booking service (`app.bookings`) picks the strategy from the listing's booking type and asks it these
questions; it never branches on the booking type itself. Adding a third way of selling a trip means adding one
strategy class, not editing `if` chains across the service.

This module knows nothing about HTTP, SQL or Flutter, so the rules can be tested in isolation. PostgreSQL still
enforces capacity and charter exclusivity independently (the `bookings_enforce_capacity` trigger).
"""

from dataclasses import dataclass
from decimal import Decimal
from typing import Literal, Protocol

BookingType = Literal["shared", "full_charter"]
PricingUnit = Literal["per_seat", "per_boat"]
UnavailableReason = Literal["sold_out", "not_enough_seats", "chartered", "has_shared_bookings"]

CENT = Decimal("0.01")


@dataclass(frozen=True)
class Occupancy:
    """What is already reserved on one departure, counting only bookings that hold seats (not cancelled)."""

    capacity: int
    reserved_seats: int
    has_full_charter: bool

    @property
    def free_seats(self) -> int:
        return 0 if self.has_full_charter else max(self.capacity - self.reserved_seats, 0)


@dataclass(frozen=True)
class Availability:
    available: bool
    remaining_seats: int
    """Seats another customer can still reserve on this departure."""
    max_party_size: int
    """The largest party one new booking may bring now; 0 when the departure cannot take a booking."""
    reason: UnavailableReason | None = None


class BookingRuleError(ValueError):
    """The request breaks a rule of the booking type, whatever is already booked (HTTP 422)."""


class DepartureUnavailable(Exception):
    """The departure cannot take this booking because of what is already reserved on it (HTTP 409)."""

    def __init__(self, availability: Availability) -> None:
        super().__init__(availability.reason)
        self.availability = availability


class BookingStrategy(Protocol):
    booking_type: BookingType
    pricing_unit: PricingUnit

    def availability(self, occupancy: Occupancy) -> Availability: ...

    def validate_party_size(self, seats: int, capacity: int) -> None: ...

    def total_price(self, unit_price: Decimal, seats: int) -> Decimal: ...


def _validate_positive(seats: int, capacity: int) -> None:
    if seats < 1:
        raise BookingRuleError("The number of passengers must be at least 1")
    if seats > capacity:
        raise BookingRuleError(f"This boat takes at most {capacity} passengers")


def check_booking(strategy: BookingStrategy, occupancy: Occupancy, seats: int) -> Availability:
    """Applies both rule sets for a new booking of `seats` people. Raises if it cannot be made."""
    strategy.validate_party_size(seats, occupancy.capacity)
    availability = strategy.availability(occupancy)
    if not availability.available or seats > availability.max_party_size:
        reason = availability.reason or "not_enough_seats"
        raise DepartureUnavailable(
            Availability(False, availability.remaining_seats, availability.max_party_size, reason)
        )
    return availability


class SharedSeatBookingStrategy:
    """Customers buy seats. Several customers share a departure until its seats run out."""

    booking_type: BookingType = "shared"
    pricing_unit: PricingUnit = "per_seat"

    def availability(self, occupancy: Occupancy) -> Availability:
        if occupancy.has_full_charter:
            return Availability(False, 0, 0, "chartered")
        free = occupancy.free_seats
        if free == 0:
            return Availability(False, 0, 0, "sold_out")
        return Availability(True, free, free)

    def validate_party_size(self, seats: int, capacity: int) -> None:
        _validate_positive(seats, capacity)

    def total_price(self, unit_price: Decimal, seats: int) -> Decimal:
        return (unit_price * seats).quantize(CENT)


class FullCharterBookingStrategy:
    """One customer takes the whole boat. The price is for the boat, however many people come."""

    booking_type: BookingType = "full_charter"
    pricing_unit: PricingUnit = "per_boat"

    def availability(self, occupancy: Occupancy) -> Availability:
        if occupancy.has_full_charter:
            return Availability(False, 0, 0, "chartered")
        if occupancy.reserved_seats > 0:
            # A charter needs an empty boat; it cannot be added to a departure that already has passengers.
            return Availability(False, occupancy.free_seats, 0, "has_shared_bookings")
        return Availability(True, occupancy.capacity, occupancy.capacity)

    def validate_party_size(self, seats: int, capacity: int) -> None:
        # The party size is recorded for safety and for the passenger details of Issue #9; it does not change
        # the price, but it can never exceed what the boat may carry.
        _validate_positive(seats, capacity)

    def total_price(self, unit_price: Decimal, seats: int) -> Decimal:
        return unit_price.quantize(CENT)


STRATEGIES: dict[BookingType, BookingStrategy] = {
    "shared": SharedSeatBookingStrategy(),
    "full_charter": FullCharterBookingStrategy(),
}


def strategy_for(booking_type: BookingType) -> BookingStrategy:
    return STRATEGIES[booking_type]
