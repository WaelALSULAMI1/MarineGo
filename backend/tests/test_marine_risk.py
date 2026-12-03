from datetime import UTC, date, datetime, timedelta
from typing import Any

import pytest

from app.bookings import SAUDI_TIME
from app.marine_risk import HOUR, MarineRiskEngine, Risk, RiskThresholds, Threshold, hourly_times
from app.weather_provider import HourlyConditions

DAY = date(2026, 12, 4)
CALM: dict[str, float] = {
    "wind_speed_kmh": 10,
    "wind_gusts_kmh": 15,
    "wind_direction_deg": 300,
    "wave_height_m": 0.4,
    "wave_direction_deg": 310,
    "wave_period_s": 5,
    "precipitation_mm": 0,
    "visibility_m": 20000,
}

engine = MarineRiskEngine()


def saudi(hour: int, day: date = DAY) -> datetime:
    return datetime.combine(day, datetime.min.time(), SAUDI_TIME) + hour * HOUR


def hours(start: datetime, count: int, **values: Any) -> list[HourlyConditions]:
    first = start.astimezone(UTC)
    return [HourlyConditions(time=first + i * HOUR, **{**CALM, **values}) for i in range(count)]


def trip_hours() -> list[datetime]:
    return hourly_times(saudi(17), saudi(20))


def assess(series: list[HourlyConditions]) -> Any:
    return engine.assess(series, trip_hours())


def factor(result: Any, variable: str) -> Any:
    return next(f for f in result.factors if f.variable == variable)


def test_trip_hours_are_utc_and_include_departure_and_return() -> None:
    times = trip_hours()

    assert times[0] == datetime(2026, 12, 4, 14, tzinfo=UTC)
    assert times[-1] == datetime(2026, 12, 4, 17, tzinfo=UTC)
    assert len(times) == 4


def test_a_departure_between_hours_starts_at_the_hour_containing_it() -> None:
    times = hourly_times(saudi(5) + timedelta(minutes=30), saudi(7) + timedelta(minutes=15))

    assert [t.astimezone(SAUDI_TIME).hour for t in times] == [5, 6, 7, 8]


def test_calm_complete_forecast_is_lower_risk_but_never_called_safe() -> None:
    result = assess(hours(saudi(17), 4))

    assert result.overall_risk is Risk.LOWER_RISK
    assert result.coverage.complete
    assert result.missing_variables == []
    assert result.reasons[0].code == "BELOW_CAUTION_LEVELS"
    assert "not a guarantee of safety" in result.reasons[0].message
    assert {f.risk for f in result.factors} == {Risk.LOWER_RISK}


def test_moderate_wind_is_caution() -> None:
    result = assess(hours(saudi(17), 4, wind_speed_kmh=25))

    assert result.overall_risk is Risk.CAUTION
    assert factor(result, "wind_speed_kmh").risk is Risk.CAUTION
    assert "WIND_SPEED_CAUTION" in [r.code for r in result.reasons]


def test_rough_sea_is_high_risk() -> None:
    result = assess(hours(saudi(17), 4, wave_height_m=2.4))

    assert result.overall_risk is Risk.HIGH_RISK
    wave = factor(result, "wave_height_m")
    assert (wave.risk, wave.worst_value, wave.unit) == (Risk.HIGH_RISK, 2.4, "m")
    assert wave.reason.message == "Wave height: 2.4 m at 17:00 Saudi time, at or above the high-risk level of 2 m."


@pytest.mark.parametrize(
    ("variable", "value", "expected"),
    [
        ("wind_speed_kmh", 19.9, Risk.LOWER_RISK),
        ("wind_speed_kmh", 20, Risk.CAUTION),
        ("wind_speed_kmh", 38.9, Risk.CAUTION),
        ("wind_speed_kmh", 39, Risk.HIGH_RISK),
        ("wind_gusts_kmh", 29, Risk.CAUTION),
        ("wind_gusts_kmh", 50, Risk.HIGH_RISK),
        ("wave_height_m", 0.99, Risk.LOWER_RISK),
        ("wave_height_m", 1.0, Risk.CAUTION),
        ("wave_height_m", 2.0, Risk.HIGH_RISK),
        ("precipitation_mm", 2.5, Risk.CAUTION),
        ("precipitation_mm", 7.6, Risk.HIGH_RISK),
        ("visibility_m", 5000, Risk.LOWER_RISK),
        ("visibility_m", 4999, Risk.CAUTION),
        ("visibility_m", 1000, Risk.CAUTION),
        ("visibility_m", 999, Risk.HIGH_RISK),
    ],
)
def test_threshold_boundaries(variable: str, value: float, expected: Risk) -> None:
    assert assess(hours(saudi(17), 4, **{variable: value})).overall_risk is expected


def test_the_worst_hour_of_the_trip_decides_even_at_the_return_hour() -> None:
    series = hours(saudi(17), 3) + hours(saudi(20), 1, wind_gusts_kmh=55)

    result = assess(series)

    gusts = factor(result, "wind_gusts_kmh")
    assert result.overall_risk is Risk.HIGH_RISK
    assert gusts.worst_at == saudi(20).astimezone(UTC)


def test_hours_outside_the_trip_are_ignored() -> None:
    series = hours(saudi(12), 5, wind_speed_kmh=60) + hours(saudi(17), 4) + hours(saudi(21), 3, wave_height_m=3)

    assert assess(series).overall_risk is Risk.LOWER_RISK


def test_several_adverse_factors_are_all_explained() -> None:
    result = assess(hours(saudi(17), 4, wind_speed_kmh=45, visibility_m=3000, precipitation_mm=3))

    codes = [r.code for r in result.reasons]
    assert result.overall_risk is Risk.HIGH_RISK
    assert codes[0] == "HIGH_RISK_FACTOR"
    assert {"WIND_SPEED_HIGH_RISK", "VISIBILITY_CAUTION", "PRECIPITATION_CAUTION"} <= set(codes)


def test_missing_critical_variable_is_unknown_not_lower_risk() -> None:
    result = assess(hours(saudi(17), 4, wave_height_m=None))

    assert result.overall_risk is Risk.UNKNOWN
    assert result.reasons[0].code == "INSUFFICIENT_DATA"
    wave = factor(result, "wave_height_m")
    assert (wave.risk, wave.worst_value, wave.hours_with_data) == (Risk.UNKNOWN, None, 0)
    assert "wave_height_m" in result.missing_variables


def test_one_null_hour_of_a_critical_variable_prevents_a_lower_risk_result() -> None:
    series = hours(saudi(17), 4)
    series[2] = series[2].model_copy(update={"wind_gusts_kmh": None})

    result = assess(series)

    assert result.overall_risk is Risk.UNKNOWN
    assert factor(result, "wind_gusts_kmh").hours_with_data == 3


def test_known_high_risk_is_kept_when_other_data_is_missing() -> None:
    result = assess(hours(saudi(17), 4, wind_gusts_kmh=60, wave_height_m=None, visibility_m=None))

    assert result.overall_risk is Risk.HIGH_RISK
    assert "cannot lower this result" in result.reasons[0].message
    assert {"wave_height_m", "visibility_m"} <= set(result.missing_variables)


def test_missing_auxiliary_data_caps_the_result_at_caution() -> None:
    result = assess(hours(saudi(17), 4, visibility_m=None))

    assert result.overall_risk is Risk.CAUTION
    assert result.reasons[0].code == "AUXILIARY_DATA_MISSING"


def test_unscored_supporting_variables_are_reported_missing_but_do_not_change_the_risk() -> None:
    result = assess(hours(saudi(17), 4, wave_period_s=None, wave_direction_deg=None))

    assert result.overall_risk is Risk.LOWER_RISK
    assert result.missing_variables == ["wave_direction_deg", "wave_period_s"]


def test_partial_coverage_at_the_end_of_the_forecast_is_unknown() -> None:
    result = assess(hours(saudi(17), 2))

    assert result.overall_risk is Risk.UNKNOWN
    assert result.coverage.model_dump() == {"hours_expected": 4, "hours_with_forecast": 2, "complete": False}


def test_partial_coverage_still_reports_known_high_risk() -> None:
    assert assess(hours(saudi(17), 2, wave_height_m=2.5)).overall_risk is Risk.HIGH_RISK


def test_no_forecast_for_the_date_is_unknown() -> None:
    result = assess(hours(saudi(17, DAY + timedelta(days=9)), 4))

    assert result.overall_risk is Risk.UNKNOWN
    assert result.coverage.hours_with_forecast == 0


def test_thresholds_are_configurable() -> None:
    strict = MarineRiskEngine(RiskThresholds(wind_speed_kmh=Threshold(caution=5, high=8)))

    assert strict.assess(hours(saudi(17), 4), trip_hours()).overall_risk is Risk.HIGH_RISK


def test_time_windows_use_saudi_local_boundaries() -> None:
    windows, _ = engine.compare_windows(hours(saudi(0), 24), DAY, saudi(17), saudi(20))

    assert [(w.name, w.starts_at, w.ends_at) for w in windows] == [
        ("morning", datetime(2026, 12, 4, 2, tzinfo=UTC), datetime(2026, 12, 4, 9, tzinfo=UTC)),
        ("afternoon", datetime(2026, 12, 4, 9, tzinfo=UTC), datetime(2026, 12, 4, 14, tzinfo=UTC)),
        ("evening", datetime(2026, 12, 4, 14, tzinfo=UTC), datetime(2026, 12, 4, 21, tzinfo=UTC)),
    ]
    assert [w.coverage.hours_expected for w in windows] == [7, 5, 7]
    assert [w.overlaps_trip for w in windows] == [False, False, True]


def test_windows_identify_the_relatively_lower_risk_period_and_explain_differences() -> None:
    series = hours(saudi(0), 12) + hours(saudi(12), 5, wind_speed_kmh=30) + hours(saudi(17), 7, wind_gusts_kmh=55)

    windows, differences = engine.compare_windows(series, DAY, saudi(5), saudi(10))

    assert [w.overall_risk for w in windows] == [Risk.LOWER_RISK, Risk.CAUTION, Risk.HIGH_RISK]
    assert [w.relatively_lower_risk for w in windows] == [True, False, False]
    messages = {d.code: d.message for d in differences}
    assert messages["WIND_SPEED_VARIES"] == (
        "Wind speed: highest in the afternoon (30 km/h), lowest in the morning (10 km/h)."
    )
    assert "WAVE_HEIGHT_VARIES" not in messages


def test_equal_windows_have_no_preferred_period() -> None:
    windows, differences = engine.compare_windows(hours(saudi(0), 24), DAY, saudi(17), saudi(20))

    assert not any(w.relatively_lower_risk for w in windows)
    assert differences == []


def test_a_window_beyond_the_forecast_is_unknown_and_not_compared() -> None:
    windows, _ = engine.compare_windows(hours(saudi(0), 14, wind_speed_kmh=25), DAY, saudi(5), saudi(10))

    assert [w.overall_risk for w in windows] == [Risk.CAUTION, Risk.UNKNOWN, Risk.UNKNOWN]
    assert windows[1].coverage.hours_with_forecast == 2
    assert not any(w.relatively_lower_risk for w in windows)
