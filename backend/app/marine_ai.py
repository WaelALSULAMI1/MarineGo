"""Client of the local MarineGo AI service, the only marine-risk classifier (Issue #10).

The service (`ml/marine_ai_service.py`) runs the fine-tuned Qwen3-8B classifier and writes the recommendation. This
module only sends it the trip's forecast hours and checks the shape of the answer; it never classifies weather.
"""

from collections.abc import Sequence
from enum import StrEnum
from typing import Literal, Protocol

import httpx
from pydantic import BaseModel, Field

from app.weather_provider import HourlyConditions

Language = Literal["en", "ar"]
AI_FIELDS = {"time", "wind_speed_kmh", "wind_gusts_kmh", "wave_height_m", "precipitation_mm", "temperature_c"}


class Risk(StrEnum):
    LOWER_RISK = "LOWER_RISK"
    CAUTION = "CAUTION"
    HIGH_RISK = "HIGH_RISK"
    UNKNOWN = "UNKNOWN"


class AiAssessment(BaseModel):
    risk: Risk
    high_risk_probability: float = Field(ge=0, le=1)
    recommendation: str | None = Field(max_length=600)
    model: str


class MarineAiUnavailable(Exception):
    """The AI service could not be reached, failed, or answered with something other than an assessment."""


class MarineAi(Protocol):
    def assess(self, hours: Sequence[HourlyConditions], language: Language, recommend: bool) -> AiAssessment: ...


class MarineAiClient:
    def __init__(self, client: httpx.Client, base_url: str, timeout_seconds: float) -> None:
        self._client = client
        self._url = f"{base_url}/assess"
        self._timeout = timeout_seconds

    def assess(self, hours: Sequence[HourlyConditions], language: Language, recommend: bool) -> AiAssessment:
        """The risk level, and the recommendation only when `recommend` (writing it takes a few seconds)."""
        payload = {
            "language": language,
            "recommend": recommend,
            "hours": [hour.model_dump(mode="json", include=AI_FIELDS) for hour in hours],
        }
        try:
            response = self._client.post(self._url, json=payload, timeout=self._timeout)
            response.raise_for_status()
            return AiAssessment.model_validate(response.json())
        except (httpx.HTTPError, ValueError) as error:
            raise MarineAiUnavailable(str(error)) from error
