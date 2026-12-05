"""Provider-independent weather forecast models and the interface a weather provider adapter implements.

The AI client, the cache and the API only see these models, never a provider's own response format.
"""

import math
from dataclasses import dataclass
from typing import Protocol

from pydantic import AwareDatetime, BaseModel, Field

MEASUREMENT_UNITS: dict[str, str] = {
    "wind_speed_kmh": "km/h",
    "wind_gusts_kmh": "km/h",
    "wind_direction_deg": "°",
    "wave_height_m": "m",
    "wave_direction_deg": "°",
    "wave_period_s": "s",
    "precipitation_mm": "mm",
    "visibility_m": "m",
    "temperature_c": "°C",
}


class HourlyConditions(BaseModel):
    """Forecast for one UTC hour. `None` means the provider gave no usable value; it never means zero."""

    time: AwareDatetime
    wind_speed_kmh: float | None = None
    wind_gusts_kmh: float | None = Field(default=None, description="Maximum gust during the preceding hour.")
    wind_direction_deg: float | None = Field(default=None, description="Direction the wind comes from.")
    wave_height_m: float | None = Field(default=None, description="Significant wave height.")
    wave_direction_deg: float | None = Field(default=None, description="Direction the waves come from.")
    wave_period_s: float | None = None
    precipitation_mm: float | None = Field(default=None, description="Total during the preceding hour.")
    visibility_m: float | None = None
    temperature_c: float | None = Field(default=None, description="Air temperature at 2 m.")


class GridPoint(BaseModel):
    """The model grid cell the provider used, which is usually not the requested point."""

    latitude: float
    longitude: float
    distance_km: float = Field(description="Distance from the requested forecast location.")


class Forecast(BaseModel):
    provider: str
    attribution: str
    retrieved_at: AwareDatetime = Field(description="When MarineGo downloaded it, not when the model was run.")
    marine_grid: GridPoint
    atmosphere_grid: GridPoint
    hours: list[HourlyConditions] = Field(min_length=1)


@dataclass(frozen=True)
class ForecastLocation:
    key: str
    name: str
    latitude: float
    longitude: float

    def __post_init__(self) -> None:
        if not (-90 <= self.latitude <= 90 and -180 <= self.longitude <= 180):
            raise ValueError(f"Invalid coordinates for forecast location {self.key}")


class WeatherProviderError(Exception):
    """The provider could not deliver a usable forecast: network error, timeout, HTTP error or invalid response."""


class WeatherProvider(Protocol):
    forecast_days: int
    """Days a fetch covers, counted from 00:00 UTC today."""

    def fetch_forecast(self, location: ForecastLocation) -> Forecast: ...


def distance_km(latitude_a: float, longitude_a: float, latitude_b: float, longitude_b: float) -> float:
    """Great-circle (haversine) distance."""
    phi_a, phi_b = math.radians(latitude_a), math.radians(latitude_b)
    d_phi = phi_b - phi_a
    d_lambda = math.radians(longitude_b - longitude_a)
    a = math.sin(d_phi / 2) ** 2 + math.cos(phi_a) * math.cos(phi_b) * math.sin(d_lambda / 2) ** 2
    return 2 * 6371.0 * math.asin(math.sqrt(a))
