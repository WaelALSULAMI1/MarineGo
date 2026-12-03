"""Deterministic, explainable weather risk classification for marine trips (Issue #10).

Prototype decision support, not an official maritime safety classification: LOWER_RISK never means safe, and no
official warning is checked. The default thresholds are project choices for small tourist boats, not Saudi
regulations. They are anchored to public descriptive scales:

- Sustained wind: caution from 20 km/h (Beaufort 4, moderate breeze), high from 39 km/h (Beaufort 6, strong breeze).
- Gusts: caution from 29 km/h (Beaufort 5, fresh breeze), high from 50 km/h (Beaufort 7, near gale).
- Significant wave height: caution from 1.0 m, high from 2.0 m. Deliberately below the WMO sea-state limits for
  "moderate" (1.25 m) and "rough" (2.5 m) seas, because the boats are small and the forecast is for the coast.
- Rain (preceding-hour total): caution from 2.5 mm, high from 7.6 mm (AMS moderate and heavy rain rates).
- Visibility: caution below 5,000 m (haze or mist), high below 1,000 m (fog, WMO definition).

Wind, gusts and waves are critical: if any is missing, the result is UNKNOWN unless another factor is already
HIGH_RISK. Missing rain or visibility keeps the result at CAUTION or worse. Wind direction, wave direction and
wave period are reported but not scored, because there is no defensible threshold for them on their own.
"""

from collections.abc import Sequence
from dataclasses import dataclass, fields
from datetime import UTC, date, datetime, timedelta
from enum import StrEnum
from typing import Literal

from pydantic import BaseModel, computed_field

from app.bookings import SAUDI_TIME
from app.weather_provider import MEASUREMENT_UNITS, HourlyConditions

HOUR = timedelta(hours=1)


class Risk(StrEnum):
    LOWER_RISK = "LOWER_RISK"
    CAUTION = "CAUTION"
    HIGH_RISK = "HIGH_RISK"
    UNKNOWN = "UNKNOWN"


SEVERITY = {Risk.LOWER_RISK: 0, Risk.CAUTION: 1, Risk.HIGH_RISK: 2}


@dataclass(frozen=True)
class Threshold:
    caution: float
    high: float
    higher_is_worse: bool = True

    def classify(self, value: float) -> Risk:
        if self.higher_is_worse:
            reached_high, reached_caution = value >= self.high, value >= self.caution
        else:
            reached_high, reached_caution = value < self.high, value < self.caution
        return Risk.HIGH_RISK if reached_high else Risk.CAUTION if reached_caution else Risk.LOWER_RISK

    def worst(self, values: Sequence[tuple[datetime, float]]) -> tuple[datetime, float]:
        sign = 1 if self.higher_is_worse else -1
        return max(values, key=lambda point: sign * point[1])


@dataclass(frozen=True)
class RiskThresholds:
    """Every threshold in one place. Pass a different instance to `MarineRiskEngine` to change them."""

    wind_speed_kmh: Threshold = Threshold(caution=20, high=39)
    wind_gusts_kmh: Threshold = Threshold(caution=29, high=50)
    wave_height_m: Threshold = Threshold(caution=1.0, high=2.0)
    precipitation_mm: Threshold = Threshold(caution=2.5, high=7.6)
    visibility_m: Threshold = Threshold(caution=5000, high=1000, higher_is_worse=False)

    def by_variable(self) -> dict[str, Threshold]:
        return {field.name: getattr(self, field.name) for field in fields(self)}


CRITICAL_VARIABLES = frozenset({"wind_speed_kmh", "wind_gusts_kmh", "wave_height_m"})
LABELS = {
    "wind_speed_kmh": "Wind speed",
    "wind_gusts_kmh": "Wind gusts",
    "wave_height_m": "Wave height",
    "precipitation_mm": "Rain",
    "visibility_m": "Visibility",
}


class Notice(BaseModel):
    """A stable `code` for the app to translate, and an English `message`."""

    code: str
    message: str


class Coverage(BaseModel):
    hours_expected: int
    hours_with_forecast: int

    @computed_field
    @property
    def complete(self) -> bool:
        return self.hours_expected > 0 and self.hours_with_forecast == self.hours_expected


class Factor(BaseModel):
    variable: str
    unit: str
    critical: bool
    risk: Risk
    worst_value: float | None
    worst_at: datetime | None
    hours_with_data: int
    hours_expected: int
    caution_threshold: float
    high_threshold: float
    reason: Notice


class RiskAssessment(BaseModel):
    overall_risk: Risk
    factors: list[Factor]
    reasons: list[Notice]
    missing_variables: list[str]
    coverage: Coverage


WindowName = Literal["morning", "afternoon", "evening"]
# Saudi local hours [start, end). Midnight to 05:00 is not compared; no MarineGo trip departs then.
DAY_WINDOWS: tuple[tuple[WindowName, int, int], ...] = (("morning", 5, 12), ("afternoon", 12, 17), ("evening", 17, 24))


class TimeWindow(BaseModel):
    name: WindowName
    starts_at: datetime
    ends_at: datetime
    overlaps_trip: bool
    overall_risk: Risk
    relatively_lower_risk: bool = False
    coverage: Coverage
    factors: list[Factor]


def hourly_times(start: datetime, end: datetime) -> list[datetime]:
    """Whole UTC hours from the hour containing `start` to the first whole hour at or after `end`, inclusive."""
    times = [start.astimezone(UTC).replace(minute=0, second=0, microsecond=0)]
    while times[-1] < end:
        times.append(times[-1] + HOUR)
    return times


def _code(variable: str) -> str:
    return variable.rsplit("_", 1)[0].upper()


def _amount(value: float, variable: str) -> str:
    return f"{round(value, 1):g} {MEASUREMENT_UNITS[variable]}"


def _factor_reason(variable: str, risk: Risk, worst: tuple[datetime, float] | None, threshold: Threshold) -> Notice:
    label = LABELS[variable]
    if worst is None:
        return Notice(code=f"{_code(variable)}_MISSING", message=f"{label}: not available in the forecast.")
    at, value = worst
    local_time = at.astimezone(SAUDI_TIME).strftime("%H:%M")
    side = "at or above" if threshold.higher_is_worse else "below"
    level = {Risk.HIGH_RISK: ("high-risk", threshold.high), Risk.CAUTION: ("caution", threshold.caution)}.get(risk)
    if level is not None:
        message = f"{label}: {_amount(value, variable)} at {local_time} Saudi time, {side} the {level[0]} level of "
        return Notice(code=f"{_code(variable)}_{risk}", message=message + f"{_amount(level[1], variable)}.")
    if risk is Risk.UNKNOWN:
        return Notice(code=f"{_code(variable)}_INCOMPLETE", message=f"{label}: missing for part of the period.")
    limit = "below" if threshold.higher_is_worse else "at or above"
    message = f"{label}: worst {_amount(value, variable)}, {limit} the caution level of "
    return Notice(code=f"{_code(variable)}_LOWER_RISK", message=message + f"{_amount(threshold.caution, variable)}.")


def _overall(factors: Sequence[Factor]) -> tuple[Risk, Notice]:
    risks = {factor.risk for factor in factors}
    incomplete = [factor.variable for factor in factors if factor.hours_with_data < factor.hours_expected]
    if Risk.HIGH_RISK in risks:
        message = "At least one measurement reaches a high-risk level."
        if incomplete:
            message += f" Missing data ({', '.join(incomplete)}) cannot lower this result."
        return Risk.HIGH_RISK, Notice(code="HIGH_RISK_FACTOR", message=message)
    if any(factor.critical and factor.risk is Risk.UNKNOWN for factor in factors):
        message = "Wind or wave data is missing for at least part of the period, so the risk cannot be assessed."
        return Risk.UNKNOWN, Notice(code="INSUFFICIENT_DATA", message=message)
    if Risk.CAUTION in risks:
        message = "At least one measurement reaches a caution level; none reaches a high-risk level."
        return Risk.CAUTION, Notice(code="CAUTION_FACTOR", message=message)
    if Risk.UNKNOWN in risks:
        message = "Wind and waves stay below caution levels, but rain or visibility data is missing."
        return Risk.CAUTION, Notice(code="AUXILIARY_DATA_MISSING", message=message)
    message = "Every assessed measurement stays below its caution level. This is not a guarantee of safety."
    return Risk.LOWER_RISK, Notice(code="BELOW_CAUTION_LEVELS", message=message)


class MarineRiskEngine:
    def __init__(self, thresholds: RiskThresholds | None = None) -> None:
        self.thresholds = thresholds or RiskThresholds()

    def assess(self, hours: Sequence[HourlyConditions], expected: Sequence[datetime]) -> RiskAssessment:
        """The most adverse conditions over the `expected` hours. Hours absent from `hours` count as missing."""
        by_time = {hour.time: hour for hour in hours}
        selected = [by_time[time] for time in expected if time in by_time]
        factors = [
            self._factor(variable, threshold, selected, len(expected))
            for variable, threshold in self.thresholds.by_variable().items()
        ]
        overall, summary = _overall(factors)
        missing = [
            variable
            for variable in MEASUREMENT_UNITS
            if len(selected) < len(expected) or any(getattr(hour, variable) is None for hour in selected)
        ]
        return RiskAssessment(
            overall_risk=overall,
            factors=factors,
            reasons=[summary, *(factor.reason for factor in factors if factor.risk is not Risk.LOWER_RISK)],
            missing_variables=missing,
            coverage=Coverage(hours_expected=len(expected), hours_with_forecast=len(selected)),
        )

    def _factor(
        self, variable: str, threshold: Threshold, selected: Sequence[HourlyConditions], expected_count: int
    ) -> Factor:
        points = [(hour.time, value) for hour in selected if (value := getattr(hour, variable)) is not None]
        worst = threshold.worst(points) if points else None
        risk = Risk.UNKNOWN if worst is None else threshold.classify(worst[1])
        # Known adverse conditions are never hidden by gaps; anything milder cannot be claimed with gaps.
        if len(points) < expected_count and risk is not Risk.HIGH_RISK:
            risk = Risk.UNKNOWN
        return Factor(
            variable=variable,
            unit=MEASUREMENT_UNITS[variable],
            critical=variable in CRITICAL_VARIABLES,
            risk=risk,
            worst_value=None if worst is None else worst[1],
            worst_at=None if worst is None else worst[0],
            hours_with_data=len(points),
            hours_expected=expected_count,
            caution_threshold=threshold.caution,
            high_threshold=threshold.high,
            reason=_factor_reason(variable, risk, worst, threshold),
        )

    def compare_windows(
        self, hours: Sequence[HourlyConditions], day: date, trip_start: datetime, trip_end: datetime
    ) -> tuple[list[TimeWindow], list[Notice]]:
        """Morning, afternoon and evening of `day` (Saudi time), each assessed only on its own forecast hours."""
        midnight = datetime.combine(day, datetime.min.time(), SAUDI_TIME)
        windows = []
        for name, first_hour, end_hour in DAY_WINDOWS:
            start, end = midnight + first_hour * HOUR, midnight + end_hour * HOUR
            result = self.assess(hours, hourly_times(start, end - HOUR))
            windows.append(
                TimeWindow(
                    name=name,
                    starts_at=start.astimezone(UTC),
                    ends_at=end.astimezone(UTC),
                    overlaps_trip=start < trip_end and trip_start < end,
                    overall_risk=result.overall_risk,
                    coverage=result.coverage,
                    factors=result.factors,
                )
            )
        _mark_relatively_lower(windows)
        return windows, _window_differences(windows)


def _mark_relatively_lower(windows: Sequence[TimeWindow]) -> None:
    """Flag the least risky windows, only when at least two windows are known and they actually differ."""
    known = [window for window in windows if window.overall_risk is not Risk.UNKNOWN]
    levels = {SEVERITY[window.overall_risk] for window in known}
    if len(known) < 2 or len(levels) < 2:
        return
    for window in known:
        window.relatively_lower_risk = SEVERITY[window.overall_risk] == min(levels)


def _window_differences(windows: Sequence[TimeWindow]) -> list[Notice]:
    notices = []
    for variable in ("wind_speed_kmh", "wind_gusts_kmh", "wave_height_m"):
        values = [
            (window.name, factor.worst_value)
            for window in windows
            for factor in window.factors
            if factor.variable == variable
            and factor.worst_value is not None
            and factor.hours_with_data == factor.hours_expected
        ]
        if len(values) < 2:
            continue
        (high_name, high), (low_name, low) = max(values, key=lambda v: v[1]), min(values, key=lambda v: v[1])
        if high > low:
            notices.append(
                Notice(
                    code=f"{_code(variable)}_VARIES",
                    message=f"{LABELS[variable]}: highest in the {high_name} ({_amount(high, variable)}), "
                    f"lowest in the {low_name} ({_amount(low, variable)}).",
                )
            )
    return notices
