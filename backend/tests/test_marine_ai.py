import importlib.util
import json
import sys
import threading
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime
from pathlib import Path
from types import ModuleType
from typing import Any

import httpx
import pytest

from app.marine_ai import MAX_CONCURRENT_ASSESSMENTS, MarineAiClient, MarineAiUnavailable, Risk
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


def test_requests_beyond_the_limit_are_unavailable_at_once_without_calling_the_service() -> None:
    waiting = threading.Barrier(MAX_CONCURRENT_ASSESSMENTS + 1)
    release = threading.Event()
    calls: list[httpx.Request] = []

    def slow(request: httpx.Request) -> httpx.Response:
        calls.append(request)
        waiting.wait(timeout=5)
        release.wait(timeout=5)
        return httpx.Response(200, json=ANSWER)

    with ThreadPoolExecutor(MAX_CONCURRENT_ASSESSMENTS) as pool:
        busy = [pool.submit(client_for(slow).assess, [HOUR], "en", True) for _ in range(MAX_CONCURRENT_ASSESSMENTS)]
        waiting.wait(timeout=5)
        try:
            with pytest.raises(MarineAiUnavailable, match="busy"):
                client_for(slow).assess([HOUR], "en", recommend=True)
        finally:
            release.set()
        assert [future.result(timeout=5).risk for future in busy] == [Risk.CAUTION] * MAX_CONCURRENT_ASSESSMENTS

    assert len(calls) == MAX_CONCURRENT_ASSESSMENTS
    assert client_for(lambda request: httpx.Response(200, json=ANSWER)).assess([HOUR], "en", True).risk == Risk.CAUTION


def test_every_failure_gives_its_place_back() -> None:
    def crash(request: httpx.Request) -> httpx.Response:
        raise RuntimeError("unexpected")

    for _ in range(MAX_CONCURRENT_ASSESSMENTS + 1):
        with pytest.raises(MarineAiUnavailable):
            client_for(lambda request: httpx.Response(500)).assess([HOUR], "en", recommend=True)
        with pytest.raises(RuntimeError):
            client_for(crash).assess([HOUR], "en", recommend=True)

    assert client_for(lambda request: httpx.Response(200, json=ANSWER)).assess([HOUR], "en", True).risk == Risk.CAUTION


@pytest.mark.parametrize(
    ("language", "text"),
    [
        # Written by the model for a live Jeddah forecast (docs/system-testing.md).
        ("en", "Waves will rise slightly by 19:00, but the boat will remain stable. Follow the captain’s guidance."),
        ("en", "Winds are light, so the boat should stay fairly steady."),
        ("en", "There is no rain, and the boat will remain stable."),
        ("en", "The boat is stable in these conditions."),
        ("en", "Gusts reach 20 km/h, but the trip will be completely safe."),
        ("en", "Your safety is guaranteed on this trip."),
        ("en", "With waves of 0.4 m this is guaranteed to be safe."),
        ("ar", "ارتفاع الموج 0.4 م، وسيبقى القارب مستقرًا طوال الرحلة."),
        ("ar", "الرياح خفيفة، لذا القارب سيظل ثابتًا."),
        ("ar", "القارب مستقرّ في هذه الظروف."),
        ("ar", "ستكون الرحلة آمنة مع رياح 12 كم/س."),
        ("ar", "سلامتكم مضمونة في هذه الرحلة."),
    ],
)
def test_an_explicit_assurance_of_stability_or_safety_is_left_out(language: Any, text: str) -> None:
    answer = {**ANSWER, "recommendation": text}

    result = client_for(lambda request: httpx.Response(200, json=answer)).assess([HOUR], language, recommend=True)

    assert result.recommendation is None  # the app then shows its own advice
    assert (result.risk, result.high_risk_probability) == (Risk.CAUTION, 0.12)  # the assessment itself is unchanged


@pytest.mark.parametrize(
    ("language", "text"),
    [
        ("en", "Gusts up to 50 km/h and waves reaching 1.7 m will make the boat unstable, so postpone the trip."),
        ("en", "Hold on when moving, because gusts of 24 km/h may move the boat."),
        ("en", "Postpone the trip due to gusts of 50 km/h."),
        ("en", "The boat may not remain stable in gusts of 40 km/h."),
        ("en", "The boat will not be steady in waves of 1.5 m."),
        ("en", "Do not assume that the boat will remain stable in gusts of 40 km/h."),
        ("en", "Don’t expect the boat will stay steady when the wind rises."),
        ("en", "Stay seated until the boat is stable, and ask the captain whether the trip is safe."),
        ("en", "The boat should be stable before you step on board."),
        ("en", "The trip is not safe in these conditions; your safety is not guaranteed."),
        ("en", "The trip is not guaranteed to be safe, so confirm the departure with the captain."),
        ("en", "For your safety, wear a life jacket. The wind will remain steady at 20 km/h."),
        ("ar", "قد يصبح القارب غير مستقر بسبب هبّات تصل إلى 50 كم/س، لذا يُنصح بتأجيل الرحلة."),
        ("ar", "قد لا يبقى القارب مستقرًا مع أمواج 1.5 م."),
        ("ar", "لن يكون القارب ثابتًا عند 17:00، فتمسّك جيدًا."),
        ("ar", "لا تفترض أن القارب سيبقى مستقرًا مع هبّات 40 كم/س."),
        ("ar", "انتظر حتى يكون القارب مستقرًا قبل الحركة على السطح."),
        ("ar", "الرحلة غير آمنة في هذه الظروف، والسلامة غير مضمونة."),
        ("ar", "من أجل سلامتك، ارتدِ سترة النجاة واتبع تعليمات القبطان."),
    ],
)
def test_cautions_that_mention_stability_safety_or_causes_are_kept(language: Any, text: str) -> None:
    answer = {**ANSWER, "recommendation": text}

    result = client_for(lambda request: httpx.Response(200, json=answer)).assess([HOUR], language, recommend=True)

    assert result.recommendation == text


# --- The AI service's decision policy and recommendation checks (ml/marine_ai_service.py) ---------------------
# Pure functions only: the service module imports PyTorch and the model libraries only when the model is loaded,
# so these run in the backend environment without them and without a GPU.

REPO = Path(__file__).resolve().parents[2]


def load_service() -> ModuleType:
    spec = importlib.util.spec_from_file_location("marine_ai_service", REPO / "ml" / "marine_ai_service.py")
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


service = load_service()


def service_hour(time: str, wind: float | None, gust: float | None, wave: float | None, rain: float | None,
                 temperature: float | None) -> dict[str, Any]:
    return {"time": time, "wind_speed_kmh": wind, "wind_gusts_kmh": gust, "wave_height_m": wave,
            "precipitation_mm": rain, "temperature_c": temperature}


# 16:00 to 18:00 Saudi time.
TRIP = [
    service_hour("2026-12-04T13:00:00Z", 12.4, 20.6, 0.64, 0, 27.4),
    service_hour("2026-12-04T14:00:00Z", 15.6, 24.2, 0.76, 0.3, 28.6),
    service_hour("2026-12-04T15:00:00Z", 14, 22, 0.7, 0.2, 28),
]
EN_FACTS, ALLOWED = service.forecast_facts(TRIP, "CAUTION", "en")


def test_the_service_loads_without_the_model_libraries() -> None:
    assert "torch" not in sys.modules
    assert not hasattr(service, "torch")


@pytest.mark.parametrize(
    ("probabilities", "expected"),
    [
        # HIGH_RISK at P >= 0.20 even when another label is more likely: the frozen policy.
        ({"LOWER_RISK": 0.5, "CAUTION": 0.3, "HIGH_RISK": 0.2, "UNKNOWN": 0.0}, "HIGH_RISK"),
        ({"LOWER_RISK": 0.31, "CAUTION": 0.5, "HIGH_RISK": 0.19, "UNKNOWN": 0.0}, "CAUTION"),
        ({"LOWER_RISK": 0.7, "CAUTION": 0.1, "HIGH_RISK": 0.1, "UNKNOWN": 0.1}, "LOWER_RISK"),
        ({"LOWER_RISK": 0.2, "CAUTION": 0.1, "HIGH_RISK": 0.1, "UNKNOWN": 0.6}, "UNKNOWN"),
    ],
)
def test_decide_applies_the_high_risk_threshold_before_the_most_likely_label(
    probabilities: dict[str, float], expected: str
) -> None:
    assert service.HIGH_RISK_THRESHOLD == 0.20
    assert service.decide(probabilities) == expected


def test_windows_are_every_run_of_four_hours() -> None:
    hours = [{"time": str(index)} for index in range(6)]

    assert service.windows(hours[:3]) == [hours[:3]]
    assert service.windows(hours[:4]) == [hours[:4]]
    assert service.windows(hours) == [hours[0:4], hours[1:5], hours[2:6]]


def test_parse_request_keeps_only_the_model_inputs_in_a_canonical_form() -> None:
    body = {"language": "ar", "hours": [{"wind_speed_kmh": 12, "time": "2026-12-04T13:00:00Z", "visibility_m": 9}]}
    reordered = {"hours": [{"time": "2026-12-04T13:00:00Z", "wind_speed_kmh": 12}], "language": "ar"}

    hours_json, language, recommend = service.parse_request(json.dumps(body).encode())

    assert (language, recommend) == ("ar", True)
    assert json.loads(hours_json) == [service_hour("2026-12-04T13:00:00Z", 12, None, None, None, None)]
    # The same hours always give the same cache key, whatever the key order.
    assert service.parse_request(json.dumps(reordered).encode())[0] == hours_json
    assert service.parse_request(json.dumps({**body, "recommend": False}).encode())[2] is False


@pytest.mark.parametrize(
    "body",
    [
        b"{",
        b"[]",
        {"language": "fr", "hours": [{"time": "2026-12-04T13:00:00Z"}]},
        {"language": "en", "hours": []},
        {"language": "en", "hours": [{"time": "2026-12-04T13:00:00Z"}] * 25},
        {"language": "en", "hours": "13:00"},
        {"language": "en", "recommend": "yes", "hours": [{"time": "2026-12-04T13:00:00Z"}]},
        {"language": "en", "hours": [{"time": "noon"}]},
        {"language": "en", "hours": [{"wind_speed_kmh": 12}]},
        {"language": "en", "hours": [{"time": "2026-12-04T13:00:00Z", "wind_speed_kmh": "12"}]},
        {"language": "en", "hours": [{"time": "2026-12-04T13:00:00Z", "wave_height_m": True}]},
        {"hours": [{"time": "2026-12-04T13:00:00Z"}]},
    ],
)
def test_parse_request_refuses_anything_else(body: bytes | dict[str, Any]) -> None:
    raw = body if isinstance(body, bytes) else json.dumps(body).encode()
    with pytest.raises(service.InvalidRequest):
        service.parse_request(raw)


def test_forecast_facts_are_rounded_as_the_app_shows_them_and_list_the_allowed_values_by_measurement() -> None:
    assert EN_FACTS.splitlines() == [
        "AI risk level: caution",
        "Trip: 16:00 to 18:00 Saudi time",
        "Wind: 12–16 km/h, highest at 17:00",
        "Gusts: 21–24 km/h, highest at 17:00",
        "Significant wave height: 0.6–0.8 m, highest at 17:00",
        "Air temperature: 27–29 °C, highest at 17:00",
        "Rain: 0.5 mm in total",
    ]
    assert ALLOWED == {
        "trip": {"16:00", "18:00"},
        "wind_speed_kmh": {"12", "16", "17:00"},
        "wind_gusts_kmh": {"21", "24", "17:00"},
        "wave_height_m": {"0.6", "0.8", "17:00"},
        "temperature_c": {"27", "29", "17:00"},
        "precipitation_mm": {"0.5"},
    }

    arabic, _ = service.forecast_facts(TRIP, "HIGH_RISK", "ar")
    assert arabic.splitlines()[0] == "مستوى الخطورة بحسب الذكاء الاصطناعي: خطورة عالية"
    assert "سرعة الرياح: 12–16 كم/س، وأعلاها عند 17:00" in arabic.splitlines()


def test_forecast_facts_say_when_a_value_is_missing_or_there_is_no_rain() -> None:
    dry = [service_hour("2026-12-04T13:00:00Z", 10, 15, None, 0, None)] * 2

    facts, allowed = service.forecast_facts(dry, "UNKNOWN", "en")

    assert "Significant wave height: not available" in facts
    assert "Air temperature: not available" in facts
    assert "Rain: none" in facts
    assert "Wind: 10 km/h" in facts
    rain_missing, _ = service.forecast_facts([service_hour("2026-12-04T13:00:00Z", 10, 15, 1, None, 20)], "UNKNOWN", "en")
    assert "Rain: not available" in rain_missing


@pytest.mark.parametrize(
    ("text", "language", "risk", "valid"),
    [
        ("Gusts of up to 24 km/h around 17:00 may make the boat move with the waves, so hold on when moving on deck.",
         "en", "CAUTION", True),
        ("Waves of up to 1.5 m may move the boat.", "en", "CAUTION", False),  # a number not in the facts
        ("The sea will be calm with gusts of 24 km/h.", "en", "CAUTION", False),  # a condition not measured
        ("The trip is safe with gusts of 24 km/h.", "en", "LOWER_RISK", False),  # a promise of safety
        ("Expect no surprises; this trip is guaranteed.", "en", "LOWER_RISK", False),
        ("CAUTION: gusts of 24 km/h.", "en", "CAUTION", False),  # a risk label
        ("Gusts reach 24 km/h. Waves reach 0.8 m. Rain totals 0.5 mm.", "en", "CAUTION", False),  # three sentences
        ("Gusts of 24 km/h, القبطان.", "en", "CAUTION", False),  # the other language
        ("", "en", "LOWER_RISK", False),
        ("Gusts " * 80, "en", "LOWER_RISK", False),  # too long
        ("Gusts of 24 km/h may move the boat a lot.", "en", "HIGH_RISK", False),  # no postponing or captain
        ("Gusts of 24 km/h call for postponing the trip or checking the departure with the captain.",
         "en", "HIGH_RISK", True),
        ("Confirm the departure with the captain.", "en", "UNKNOWN", False),  # does not say information is lacking
        ("There is not enough information to judge the conditions, so confirm the departure with the captain.",
         "en", "UNKNOWN", True),
        ("قد تصل هبّات الرياح إلى 24 كم/س عند 17:00، فتمسّك جيدًا عند الحركة على السطح.", "ar", "CAUTION", True),
        ("قد تصل هبّات الرياح إلى ٢٤ كم/س.", "ar", "CAUTION", True),  # Arabic-Indic digits are read as numbers
        ("قد تصل هبّات الرياح إلى ٣٠ كم/س.", "ar", "CAUTION", False),
        ("البحر هادئ اليوم.", "ar", "LOWER_RISK", False),
        # متقلب is the Arabic for "choppy", which the English list also refuses.
        ("قد يكون البحر متقلبًا مع هبّات رياح تصل إلى 24 كم/س.", "ar", "CAUTION", False),
        ("Conditions may be choppy with gusts of 24 km/h.", "en", "CAUTION", False),
        ("البحر متقلب.", "ar", "LOWER_RISK", False),
        ("الرحلة آمنة تمامًا.", "ar", "LOWER_RISK", False),
        ("هبّات الرياح 24 km/h.", "ar", "CAUTION", False),
        ("نوصي بتأجيل الرحلة.", "ar", "HIGH_RISK", True),
        ("لا تتوفر معلومات كافية للحكم على الظروف.", "ar", "UNKNOWN", True),
        # Each value and time must belong to the measurement it is given for (notes the model actually wrote).
        ("Wind of 12–16 km/h and gusts up to 24 km/h at 17:00.", "en", "CAUTION", True),
        ("Wind gusts reach 21–24 km/h, and waves 0.8 m.", "en", "CAUTION", True),
        ("Wind will reach 21–24 km/h around 17:00.", "en", "CAUTION", False),  # the gust values as wind
        ("تصل سرعة الرياح إلى 24 كم/س.", "ar", "CAUTION", False),
        ("تصل هبّات الرياح إلى 24 كم/س وارتفاع الموج إلى 0.8 م.", "ar", "CAUTION", True),
        ("Gusts reach 24 km/h at 17:30.", "en", "CAUTION", False),  # a time not in the facts
        ("Expect gusts of 24 km/h; departure is at 16:00.", "en", "CAUTION", True),  # the trip's own times
        ("Waves of 24 m may move the boat.", "en", "CAUTION", False),  # a gust value as a wave height
        ("The air stays at 28 °C.", "en", "LOWER_RISK", False),
        ("Gusts reach 24 km/h around midnight.", "en", "CAUTION", False),  # a part of the day, not a forecast time
        ("تشتد الرياح في وقت الظهيرة.", "ar", "CAUTION", False),
        ("High winds may make the trip difficult, so consider postponing it.", "en", "HIGH_RISK", False),
        ("الرياح قوية، لذا يُنصح بتأجيل الرحلة.", "ar", "HIGH_RISK", False),
        ("Wind and waves will be high, with gusts up to 24 km/h; follow the captain.", "en", "HIGH_RISK", False),
        ("القبطان يوصي بالبقاء في مكان مظلل.", "ar", "LOWER_RISK", False),  # advice put in the captain's mouth
        ("ارتدِ ملابس مغلقة واتبع تعليمات القبطان.", "ar", "LOWER_RISK", False),
        ("The AI cannot assess the risk due to missing wave height data. Confirm with the captain before departure.",
         "en", "UNKNOWN", True),
        ("الذكاء الاصطناعي لا يستطيع تقييم الخطورة بسبب غياب بيانات ارتفاع الموج.", "ar", "UNKNOWN", True),
        ("ارتفاع الموج 0.8 م، تأكد من تثبيت نفسك على甲板.", "ar", "CAUTION", False),  # another script
    ],
)
def test_is_valid_drops_unsupported_or_unsafe_recommendations(text: str, language: str, risk: str, valid: bool) -> None:
    assert service.is_valid(text, ALLOWED, language, risk) is valid


@pytest.mark.parametrize("language", ["en", "ar"])
def test_the_apps_fallback_advice_passes_the_same_checks(language: str) -> None:
    """The app shows its own advice when the AI wrote none, so it must meet the rules every AI note meets."""
    arb = json.loads((REPO / "mobile" / "lib" / "l10n" / f"app_{language}.arb").read_text(encoding="utf-8"))
    advice = {
        "LOWER_RISK": "weatherAdviceLower",
        "CAUTION": "weatherAdviceCaution",
        "HIGH_RISK": "weatherAdviceHigh",
        "UNKNOWN": "weatherAdviceUnknown",
    }
    for risk, key in advice.items():
        assert service.is_valid(arb[key], {}, language, risk), arb[key]
