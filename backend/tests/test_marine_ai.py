import json
from datetime import UTC, datetime
from typing import Any

import httpx
import pytest

from app.marine_ai import MarineAiClient, MarineAiUnavailable, Risk
from app.weather_provider import HourlyConditions

HOUR = HourlyConditions(
    time=datetime(2026, 12, 4, 14, tzinfo=UTC),
    wind_speed_kmh=12.5,
    wind_gusts_kmh=20.1,
    wind_direction_deg=300,
    wave_height_m=0.6,
    wave_period_s=5,
    precipitation_mm=None,
    visibility_m=24000,
    temperature_c=27.4,
)
ANSWER = {"risk": "CAUTION", "high_risk_probability": 0.12, "recommendation": "Expect some chop.", "model": "Q"}


def client_for(respond: Any) -> MarineAiClient:
    return MarineAiClient(httpx.Client(transport=httpx.MockTransport(respond)), "http://ai.test", 5)


def test_sends_only_the_model_inputs_and_reads_the_assessment() -> None:
    requests: list[httpx.Request] = []

    def respond(request: httpx.Request) -> httpx.Response:
        requests.append(request)
        return httpx.Response(200, json=ANSWER)

    result = client_for(respond).assess([HOUR], "ar", recommend=False)

    assert (result.risk, result.recommendation) == (Risk.CAUTION, "Expect some chop.")
    [request] = requests
    assert str(request.url) == "http://ai.test/assess"
    assert json.loads(request.content) == {
        "language": "ar",
        "recommend": False,
        "hours": [
            {
                "time": "2026-12-04T14:00:00Z",
                "wind_speed_kmh": 12.5,
                "wind_gusts_kmh": 20.1,
                "wave_height_m": 0.6,
                "precipitation_mm": None,
                "temperature_c": 27.4,
            }
        ],
    }


@pytest.mark.parametrize(
    "response",
    [
        httpx.Response(500, json={"detail": "Inference failed"}),
        httpx.Response(200, text="not json"),
        httpx.Response(200, json={**ANSWER, "risk": "SAFE"}),
        httpx.Response(200, json={**ANSWER, "high_risk_probability": 1.5}),
        httpx.Response(200, json={"risk": "LOWER_RISK"}),
    ],
)
def test_failures_and_unexpected_answers_are_unavailable(response: httpx.Response) -> None:
    with pytest.raises(MarineAiUnavailable):
        client_for(lambda request: response).assess([HOUR], "en", recommend=True)


def test_unreachable_service_is_unavailable() -> None:
    def refuse(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("connection refused", request=request)

    with pytest.raises(MarineAiUnavailable):
        client_for(refuse).assess([HOUR], "en", recommend=True)
