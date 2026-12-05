"""Local MarineGo marine-risk AI service (Issue #10): the only risk classifier the backend uses.

Qwen3-8B (4-bit) with the MarineGo QLoRA v2 adapter classifies the trip's forecast hours, using the decision policy
frozen on validation data: HIGH_RISK when P(HIGH_RISK) >= 0.20, otherwise the most likely other label. The same
loaded model, with the adapter switched off, writes a short recommendation in the user's language.

Run it with the MarineGo-ml environment (CUDA PyTorch, transformers, peft, bitsandbytes); the weights stay outside
the repository:

    python ml/marine_ai_service.py --adapter C:/path/to/adapters/qlora-v2 [--port 8765]

POST /assess  {"language": "en"|"ar", "recommend": true|false, "hours": [{"time", "wind_speed_kmh", "wind_gusts_kmh",
              "wave_height_m", "precipitation_mm", "temperature_c"}, ...]}
           -> {"risk", "high_risk_probability", "recommendation", "model"}
GET  /health  -> {"status": "ready", "model"}

Classification takes a fraction of a second; writing the recommendation takes a few seconds, so it is skipped when
`recommend` is false. Requests are handled one at a time on the one GPU model, and repeated classifications and
recommendations are answered from memory.
"""

import argparse
import json
import logging
import re
from datetime import datetime, timedelta
from functools import lru_cache
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, HTTPServer
from typing import Any

BASE_MODEL = "Qwen/Qwen3-8B"
MODEL_NAME = "Qwen3-8B + MarineGo QLoRA v2"
LABELS = ("LOWER_RISK", "CAUTION", "HIGH_RISK", "UNKNOWN")
HIGH_RISK_THRESHOLD = 0.20
WINDOW_HOURS = 4
MAX_HOURS = 24
# Worst first when a trip spans several windows: a possible HIGH_RISK outranks an unknown window.
SEVERITY = {"LOWER_RISK": 0, "CAUTION": 1, "UNKNOWN": 2, "HIGH_RISK": 3}
SAUDI_OFFSET = timedelta(hours=3)
FIELDS = ("wind_speed_kmh", "wind_gusts_kmh", "wave_height_m", "precipitation_mm", "temperature_c")
LANGUAGES = ("en", "ar")

# Exactly the classifier prompt used in training (protocol v2: no visibility column).
CLASSIFIER_SYSTEM = (
    "You are a marine weather risk classifier for small passenger boats on the Red Sea coast of Jeddah, Saudi "
    "Arabia. Classify the trip window. Reply with exactly one label: LOWER_RISK, CAUTION, HIGH_RISK or UNKNOWN."
)
RECOMMENDATION_SYSTEM = (
    "You are MarineGo's marine weather assistant for passengers who book small-boat trips off Jeddah. Using the AI "
    "risk level and the forecast facts, write at most two natural sentences (at most 45 words in all), speaking "
    "directly to the passenger and starting with the conditions or the advice itself; combine related points into "
    "one sentence. Pick the one or two conditions that matter most and say what they mean for passengers on board, "
    "such as the boat moving with the waves, wind on deck or getting wet in the rain, rather than generic "
    "reminders. {guidance} When you cite a value, copy the number exactly with its unit. Mention nothing that is not "
    "in the facts: no clothing, equipment or places on the boat, and no adjectives for the sea, the sky, the waves or "
    "the rain such as calm, rough, choppy, clear, sunny, large, light or heavy; refer to rain only by its amount. "
    "Never say or imply that the trip is safe or guaranteed. Do not write risk labels, lists, headings, quotation marks or emojis. {style}"
)
GUIDANCE = {
    "LOWER_RISK": "The AI rates the risk as lower: you may say the forecast raises no particular concern, without "
    "promising anything.",
    "CAUTION": "The AI advises caution: say which conditions call for care and how passengers can prepare; do not "
    "suggest postponing.",
    "HIGH_RISK": "The AI rates the risk as high: recommend postponing the trip or reviewing the departure with the "
    "captain, and do not encourage sailing.",
    "UNKNOWN": "The AI could not assess the risk: say clearly that there is not enough information to judge the "
    "conditions, and suggest confirming the departure with the captain.",
}
STYLE = {
    "en": "Write only in English, in a warm, plain and professional tone.",
    "ar": "Write only in Arabic: correct, natural Modern Standard Arabic in a warm, professional tone, with no English "
    "words. Use the terms سرعة الرياح, هبّات الرياح, ارتفاع الموج, الأمطار, تمايل القارب and القبطان, the units "
    "كم/س, م, ملم and °م, and Western digits.",
}
# Words that describe conditions the forecast does not measure, or promise safety; a note using them is dropped.
UNSUPPORTED = {
    "en": re.compile(
        r"\b(calm|rough|choppy|clear|sunny|cloudy|fog\w*|storm\w*|light|heavy|large|steep|visibility|capsiz\w*|"
        r"safe(ly|ty)?|guarantee\w*)\b",
        re.I,
    ),
    "ar": re.compile(r"هادئ|هائج|مضطرب|متقلب|صاف|مشمس|غائم|ضباب|عاصف|خفيف|غزير|رؤية|انقلاب|تماسك|آمن|مضمون|نضمن"),
}
# What a note must say for these risk levels: postpone or review with the captain; not enough information.
REQUIRED = {
    "HIGH_RISK": {"en": re.compile(r"postpon|captain", re.I), "ar": re.compile(r"تأجيل|القبطان")},
    "UNKNOWN": {
        "en": re.compile(r"information|not enough|incomplete", re.I),
        "ar": re.compile(r"معلومات|غير كافية|غير مكتملة"),
    },
}
# Recommendations drafted at once; the first that passes validation is used.
CANDIDATES = 8
SCRIPT = {"en": re.compile(r"[\u0600-\u06FF]"), "ar": re.compile(r"[A-Za-z]")}
ARABIC_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩٫", "0123456789.")

logger = logging.getLogger("marine_ai")


class InvalidRequest(ValueError):
    pass


class MarineAi:
    def __init__(self, adapter: str) -> None:
        # The ML libraries are imported only where the model is used, so the request parsing and recommendation
        # checks below can be tested without PyTorch or a GPU (backend/tests/test_marine_ai.py).
        import torch
        from peft import PeftModel
        from transformers import AutoModelForCausalLM, AutoTokenizer, BitsAndBytesConfig

        self.tokenizer = AutoTokenizer.from_pretrained(BASE_MODEL, local_files_only=True)
        self.tokenizer.padding_side = "left"
        quantization = BitsAndBytesConfig(
            load_in_4bit=True,
            bnb_4bit_quant_type="nf4",
            bnb_4bit_use_double_quant=True,
            bnb_4bit_compute_dtype=torch.bfloat16,
        )
        base = AutoModelForCausalLM.from_pretrained(
            BASE_MODEL,
            local_files_only=True,
            quantization_config=quantization,
            dtype=torch.bfloat16,
            device_map={"": 0},
            use_kernels=False,
        )
        self.model = PeftModel.from_pretrained(base, adapter).eval()
        self.label_ids = [self.tokenizer.encode(label, add_special_tokens=False)[0] for label in LABELS]

    def _chat(self, system: str, user: str) -> str:
        messages = [{"role": "system", "content": system}, {"role": "user", "content": user}]
        return self.tokenizer.apply_chat_template(
            messages, tokenize=False, add_generation_prompt=True, enable_thinking=False
        )

    @lru_cache(maxsize=256)  # noqa: B019 - one model instance lives for the whole process
    def classify(self, hours_json: str) -> tuple[str, float]:
        """The most severe label over the trip's 4-hour windows, and the highest P(HIGH_RISK)."""
        import torch

        hours = json.loads(hours_json)
        texts = [self._chat(CLASSIFIER_SYSTEM, window_prompt(window)) for window in windows(hours)]
        encoded = self.tokenizer(texts, return_tensors="pt", padding=True).to(0)
        with torch.no_grad():
            logits = self.model(**encoded).logits[:, -1, :].float()
        probabilities = torch.softmax(torch.log_softmax(logits, dim=-1)[:, self.label_ids], dim=-1).tolist()
        decisions = [decide(dict(zip(LABELS, row, strict=True))) for row in probabilities]
        return max(decisions, key=SEVERITY.__getitem__), max(row[LABELS.index("HIGH_RISK")] for row in probabilities)

    @lru_cache(maxsize=256)  # noqa: B019
    def recommend(self, hours_json: str, risk: str, language: str) -> str | None:
        """A note in `language` from the base model (adapter off), or None when it fails validation; the app then
        shows its own localized text for the risk level."""
        import torch

        facts, allowed = forecast_facts(json.loads(hours_json), risk, language)
        system = RECOMMENDATION_SYSTEM.format(guidance=GUIDANCE[risk], style=STYLE[language])
        encoded = self.tokenizer(self._chat(system, facts), return_tensors="pt").to(0)
        torch.manual_seed(0)  # the same forecast always gets the same note
        with torch.no_grad(), self.model.disable_adapter():
            output = self.model.generate(
                **encoded, max_new_tokens=110, do_sample=True, temperature=0.5, top_p=0.9,
                num_return_sequences=CANDIDATES,
            )
        for sequence in output:
            generated = self.tokenizer.decode(sequence[encoded["input_ids"].shape[1]:], skip_special_tokens=True)
            text = " ".join(generated.split())
            if language == "ar":
                text = re.sub(r"(?<!\S)و\s+(?=\S)", "و", text)  # the conjunction is written joined to the next word
            if is_valid(text, allowed, language, risk):
                return text
            logger.info("Recommendation candidate rejected by validation: %s", text)
        return None

    def assess(self, hours_json: str, language: str, recommend: bool) -> dict[str, Any]:
        risk, high_risk_probability = self.classify(hours_json)
        return {
            "risk": risk,
            "high_risk_probability": round(high_risk_probability, 4),
            "recommendation": self.recommend(hours_json, risk, language) if recommend else None,
            "model": MODEL_NAME,
        }


def windows(hours: list[dict[str, Any]]) -> list[list[dict[str, Any]]]:
    if len(hours) <= WINDOW_HOURS:
        return [hours]
    return [hours[start:start + WINDOW_HOURS] for start in range(len(hours) - WINDOW_HOURS + 1)]


def decide(probabilities: dict[str, float]) -> str:
    if probabilities["HIGH_RISK"] >= HIGH_RISK_THRESHOLD:
        return "HIGH_RISK"
    return max((label for label in LABELS if label != "HIGH_RISK"), key=probabilities.__getitem__)


def fmt(value: float | None) -> str:
    return "null" if value is None else f"{value:g}"


def saudi_hour(time: str) -> str:
    return (datetime.fromisoformat(time) + SAUDI_OFFSET).strftime("%H:%M")


def window_prompt(hours: list[dict[str, Any]]) -> str:
    rows = "\n".join(
        f"{saudi_hour(h['time'])} | {fmt(h['wind_speed_kmh'])} | {fmt(h['wind_gusts_kmh'])} | "
        f"{fmt(h['wave_height_m'])} | {fmt(h['precipitation_mm'])}"
        for h in hours
    )
    return (
        "Forecast for a 4-hour trip window (Saudi time). Units: wind and gust km/h, significant wave height m, "
        "rain mm in the preceding hour. null means not available.\n"
        "hour | wind | gust | wave | rain\n" + rows + "\nRisk label:"
    )


# Labels of the facts given to the recommendation model, in the language it writes in.
FACT_LABELS = {
    "en": {
        "risk": "AI risk level", "trip": "Trip: {start} to {end} Saudi time, about {hours} hours",
        "risks": {"LOWER_RISK": "lower risk", "CAUTION": "caution", "HIGH_RISK": "high risk", "UNKNOWN": "unknown"},
        "wind_speed_kmh": ("Wind", "km/h"), "wind_gusts_kmh": ("Gusts", "km/h"),
        "wave_height_m": ("Significant wave height", "m"), "temperature_c": ("Air temperature", "°C"),
        "highest": "highest at {time}", "missing": "not available", "rain": "Rain",
        "rain_total": "{total} mm in total", "no_rain": "none",
    },
    "ar": {
        "risk": "مستوى الخطورة بحسب الذكاء الاصطناعي", "trip": "الرحلة: من {start} إلى {end} بتوقيت السعودية، "
        "نحو {hours} ساعات",
        "risks": {"LOWER_RISK": "خطورة منخفضة", "CAUTION": "حذر", "HIGH_RISK": "خطورة عالية", "UNKNOWN": "غير معروف"},
        "wind_speed_kmh": ("سرعة الرياح", "كم/س"), "wind_gusts_kmh": ("هبّات الرياح", "كم/س"),
        "wave_height_m": ("ارتفاع الموج", "م"), "temperature_c": ("درجة الحرارة", "°م"),
        "highest": "وأعلاها عند {time}", "missing": "غير متاحة", "rain": "الأمطار",
        "rain_total": "{total} ملم إجمالًا", "no_rain": "لا أمطار",
    },
}
FACT_DIGITS = {"wind_speed_kmh": 0, "wind_gusts_kmh": 0, "wave_height_m": 1, "temperature_c": 0}


def forecast_facts(hours: list[dict[str, Any]], risk: str, language: str) -> tuple[str, set[float]]:
    """The facts the note may use, in `language` and rounded as the app shows them, and every number among them."""
    labels = FACT_LABELS[language]
    start, end = datetime.fromisoformat(hours[0]["time"]), datetime.fromisoformat(hours[-1]["time"])
    duration = round((end - start).total_seconds() / 3600)
    trip = labels["trip"].format(start=saudi_hour(hours[0]["time"]), end=saudi_hour(hours[-1]["time"]), hours=duration)
    lines = [f"{labels['risk']}: {labels['risks'][risk]}", trip]
    allowed: set[float] = {duration}
    for field, digits in FACT_DIGITS.items():
        label, unit = labels[field]
        known = [(h[field], h["time"]) for h in hours if h[field] is not None]
        if not known:
            lines.append(f"{label}: {labels['missing']}")
            continue
        low, high = round(min(v for v, _ in known), digits), round(max(v for v, _ in known), digits)
        allowed |= {low, high}
        if low == high:
            lines.append(f"{label}: {high:g} {unit}")
        else:
            peak = labels["highest"].format(time=saudi_hour(max(known)[1]))
            lines.append(f"{label}: {low:g}–{high:g} {unit}، {peak}" if language == "ar" else
                         f"{label}: {low:g}–{high:g} {unit}, {peak}")
    rain = [h["precipitation_mm"] for h in hours if h["precipitation_mm"] is not None]
    total = round(sum(rain), 1)
    allowed.add(total)
    if not rain:
        rain_text = labels["missing"]
    else:
        rain_text = labels["rain_total"].format(total=f"{total:g}") if total else labels["no_rain"]
    lines.append(f"{labels['rain']}: {rain_text}")
    return "\n".join(lines), allowed


def is_valid(text: str, allowed: set[float], language: str, risk: str) -> bool:
    """One or two sentences in `language` only, no risk label or unsupported description, the advice the risk level
    requires, and no number that is not among the facts (times such as 17:00 excepted)."""
    if not text or len(text) > 400 or any(label in text for label in LABELS):
        return False
    if SCRIPT[language].search(text) or UNSUPPORTED[language].search(text):
        return False
    if risk in REQUIRED and not REQUIRED[risk][language].search(text):
        return False
    if len(re.findall(r"[.!?؟](?=\s|$)", text)) > 2:
        return False
    western = text.translate(ARABIC_DIGITS)
    times = {int(part) for match in re.findall(r"\d{1,2}:\d{2}", western) for part in match.split(":")}
    return all(float(n) in allowed or float(n) in times for n in re.findall(r"\d+(?:\.\d+)?", western))


def parse_request(raw: bytes) -> tuple[str, str, bool]:
    """The hours as canonical JSON (the cache key), the language and whether to recommend, or InvalidRequest."""
    try:
        body = json.loads(raw)
        language, hours, recommend = body["language"], body["hours"], body.get("recommend", True)
        if language not in LANGUAGES or not isinstance(hours, list) or not 1 <= len(hours) <= MAX_HOURS:
            raise InvalidRequest("language must be en or ar, with 1 to 24 hours")
        if not isinstance(recommend, bool):
            raise InvalidRequest("recommend must be true or false")
        clean = []
        for hour in hours:
            datetime.fromisoformat(hour["time"])
            values = {field: hour.get(field) for field in FIELDS}
            if any(v is not None and (isinstance(v, bool) or not isinstance(v, int | float)) for v in values.values()):
                raise InvalidRequest("measurements must be numbers or null")
            clean.append({"time": hour["time"], **values})
    except (KeyError, TypeError, ValueError) as error:
        raise InvalidRequest(str(error)) from error
    return json.dumps(clean, sort_keys=True), language, recommend


def make_handler(ai: MarineAi) -> type[BaseHTTPRequestHandler]:
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            if self.path != "/health":
                self._reply(HTTPStatus.NOT_FOUND, {"detail": "Not found"})
                return
            self._reply(HTTPStatus.OK, {"status": "ready", "model": MODEL_NAME})

        def do_POST(self) -> None:
            if self.path != "/assess":
                self._reply(HTTPStatus.NOT_FOUND, {"detail": "Not found"})
                return
            try:
                request = parse_request(self.rfile.read(int(self.headers.get("Content-Length", 0))))
            except InvalidRequest as error:
                self._reply(HTTPStatus.UNPROCESSABLE_ENTITY, {"detail": str(error)})
                return
            try:
                self._reply(HTTPStatus.OK, ai.assess(*request))
            except Exception:
                logger.exception("Inference failed")
                self._reply(HTTPStatus.INTERNAL_SERVER_ERROR, {"detail": "Inference failed"})

        def _reply(self, status: HTTPStatus, body: dict[str, Any]) -> None:
            data = json.dumps(body, ensure_ascii=False).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, format: str, *args: Any) -> None:
            logger.info(format, *args)

    return Handler


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--adapter", required=True, help="Directory of the QLoRA v2 adapter")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    ai = MarineAi(args.adapter)
    logger.info("%s ready on http://%s:%d", MODEL_NAME, args.host, args.port)
    HTTPServer((args.host, args.port), make_handler(ai)).serve_forever()


if __name__ == "__main__":
    main()
