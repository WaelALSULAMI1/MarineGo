"""Client of the local MarineGo AI service, the only marine-risk classifier (Issue #10).

The service (`ml/marine_ai_service.py`) runs the fine-tuned Qwen3-8B classifier and writes the recommendation. This
module only sends it the trip's forecast hours, checks the shape of the answer and leaves out a recommendation that
assures passengers of a stable boat or a safe trip; it never classifies weather.
"""

import re
import threading
from collections.abc import Sequence
from enum import StrEnum
from typing import Literal, Protocol

import httpx
from pydantic import BaseModel, Field

from app.weather_provider import HourlyConditions

Language = Literal["en", "ar"]
AI_FIELDS = {"time", "wind_speed_kmh", "wind_gusts_kmh", "wave_height_m", "precipitation_mm", "temperature_c"}

# The service answers one request at a time, and each waiting request holds one of the API's worker threads. Beyond
# this many waiting assessments (in this process) a request gets AI_UNAVAILABLE at once, so slow AI answers cannot
# hold every worker thread and stall bookings or sign-in.
MAX_CONCURRENT_ASSESSMENTS = 2
_capacity = threading.BoundedSemaphore(MAX_CONCURRENT_ASSESSMENTS)


# A forecast cannot support a promise that the boat will be stable or the trip safe. These patterns match only such
# explicit statements ("the boat will remain stable"), never a word alone, so cautions ("may make the boat unstable",
# "is not safe", "wait until the boat is stable") pass. `doubt` marks a statement that is being denied ("do not assume
# that the boat will remain stable"). It is a narrow safeguard: other wordings pass, and a recommendation that passes
# is not thereby correct.
_ASSURANCE: dict[Language, re.Pattern[str]] = {
    "en": re.compile(
        r"""
        (?P<doubt>(?:not|never|\bno|n't)\s+\w+\s+(?:that\s+)?(?:the|your|this)\s+)?
        (?:
            \b(?:boat|vessel|yacht|trip)\s+(?:will\s+(?:\w+ly\s+)?be|(?:will|should)\s+(?:\w+ly\s+)?(?:remain|stay))
            | (?:^|[.;,!]\s+(?:(?:and|but|so)\s+)?)(?:the|your|this)\s+(?:boat|vessel|yacht|trip)
              \s+(?:is|remains|stays)
        )
        \s+(?:(?:very|\w+ly)\s+)?(?:stable|steady|safe)\b
        | \bsafety\s+(?:is|will\s+be)\s+(?:\w+ly\s+)?guaranteed\b
        | (?<!not\s)(?<!no\s)(?<!n't\s)\bguaranteed\s+(?:to\s+be\s+)?(?:safe|safety|stable)\b
        """,
        re.IGNORECASE | re.VERBOSE,
    ),
    "ar": re.compile(
        r"""
        (?P<doubt>\b(?:لا|ليس|لن|لم)\s+\w+\s+(?:\w+\s+)?[أا]ن\s+)?
        (?:
            \b[وف]?س[يت](?:بقى|ظل|كون)\s+(?:القارب|المركب|اليخت|الرحلة)
            | (?:القارب|المركب|اليخت|الرحلة)\s+س[يت](?:بقى|ظل|كون)
            | (?:^|[.،؛!]\s+)و?(?:القارب|المركب|اليخت|الرحلة)
        )
        \s+(?:مستقر|ثابت|[آا]من)(?:ا|ة)?\b
        | \b(?:السلامة|سلامت\w+)\s+مضمونة\b
        """,
        re.VERBOSE,
    ),
}
_ARABIC_VOWEL_MARKS = re.compile("[\u064b-\u0652]")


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


def gives_unsupported_assurance(text: str, language: Language) -> bool:
    """Whether the text states that the boat will be stable or the trip safe (`_ASSURANCE`)."""
    plain = _ARABIC_VOWEL_MARKS.sub("", text.replace("’", "'"))
    return any(match["doubt"] is None for match in _ASSURANCE[language].finditer(plain))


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
        """The risk level, and the recommendation only when `recommend` (writing it takes a few seconds). One that
        gives an unsupported assurance is left out (None), and the app shows its own advice for the risk level.

        Raises MarineAiUnavailable at once, without calling the service, while `MAX_CONCURRENT_ASSESSMENTS` other
        requests are waiting for it.
        """
        if not _capacity.acquire(blocking=False):
            raise MarineAiUnavailable("The AI service is busy with other assessments")
        try:
            payload = {
                "language": language,
                "recommend": recommend,
                "hours": [hour.model_dump(mode="json", include=AI_FIELDS) for hour in hours],
            }
            response = self._client.post(self._url, json=payload, timeout=self._timeout)
            response.raise_for_status()
            assessment = AiAssessment.model_validate(response.json())
            if assessment.recommendation and gives_unsupported_assurance(assessment.recommendation, language):
                assessment.recommendation = None
            return assessment
        except (httpx.HTTPError, ValueError) as error:
            raise MarineAiUnavailable(str(error)) from error
        finally:
            _capacity.release()
