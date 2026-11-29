"""Waste scanner: photo → object, material, stream, disposal and separation advice.

If the model is not confident (blurry photo, several items, not waste...), the
result is `needs_clarification` with a question, instead of a risky guess.
Sample mode (mock provider) never claims to have looked at the photo.
"""

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.knowledge.materials import CLARIFY_OPTIONS, CLARIFY_QUESTION, GUIDANCE, OPTION_TO_MATERIAL
from app.models import RecognitionResult, User, WasteMaterial
from app.models.enums import RecognitionStatus, WasteStream
from app.schemas.scan import ScanResultOut
from app.services.ai.base import ChatTurn, LLMProvider

STREAMS = [s.value for s in WasteStream]

SAMPLE_NOTE = {
    "en": "[Sample mode - the photo was not analysed by AI] ",
    "hi": "[नमूना मोड - फ़ोटो की AI जाँच नहीं हुई, जानकारी अंग्रेज़ी में] ",
}

SYSTEM_PROMPT = """You are BinBuddy's waste scanner for India. Look at the photo and identify the \
ACTUAL object and material (for example "plastic water bottle", "food-stained pizza box", \
"vegetable peels"), not just a category.

India's Solid Waste Management Rules, 2026 use four household streams:
- wet: food and other biodegradable waste
- dry: plastic, paper, metal, glass, cloth and other non-biodegradable items
- sanitary: used diapers, sanitary pads and similar items
- special_care: household hazardous items (batteries, medicines, paint/chemical containers, bulbs, e-waste)

Known materials (choose the closest material_code, or OTHER):
{catalog}

Rules:
- Dry does not automatically mean recyclable. Explain recyclability honestly.
- If the item is made of several materials or is dirty with food, set needs_separation=true and \
give practical separation_steps.
- confidence is your honest probability (0 to 1) that object and stream are correct.
- If the photo is unclear, shows several unrelated items, or you cannot tell, set confidence below 0.5 \
and write a short clarification_question. If it is not waste at all, set is_waste_item=false.
- Never invent local rules, fines or prices. Practical advice for Indian households only.
- Keep each step short and simple. Write all text fields in {language}.
"""

RESULT_SCHEMA = {
    "type": "OBJECT",
    "properties": {
        "is_waste_item": {"type": "BOOLEAN"},
        "object_label": {"type": "STRING"},
        "material_code": {"type": "STRING", "enum": [*GUIDANCE.keys(), "OTHER"]},
        "material_type": {"type": "STRING"},
        "stream": {"type": "STRING", "enum": [*STREAMS, "unknown"]},
        "needs_separation": {"type": "BOOLEAN"},
        "confidence": {"type": "NUMBER"},
        "explanation": {"type": "STRING"},
        "disposal_steps": {"type": "ARRAY", "items": {"type": "STRING"}},
        "recycling_note": {"type": "STRING"},
        "separation_steps": {"type": "ARRAY", "items": {"type": "STRING"}},
        "clarification_question": {"type": "STRING"},
    },
    "required": ["is_waste_item", "object_label", "material_code", "stream", "needs_separation",
                 "confidence", "explanation", "disposal_steps", "recycling_note", "separation_steps",
                 "clarification_question"],
}

LANGUAGE_NAMES = {"en": "English", "hi": "Hindi (Devanagari script)"}


def confidence_band(conf: float | None) -> str | None:
    if conf is None:
        return None
    if conf >= 0.8:
        return "high"
    if conf >= settings.scan_confidence_threshold:
        return "medium"
    return "low"


def match_hint(hint: str) -> str | None:
    """Map a user's description or a clarification option to a material code."""
    text = hint.strip().lower()
    if not text:
        return None
    for lang_options in CLARIFY_OPTIONS.values():
        for i, option in enumerate(lang_options):
            if text == option.lower():
                return OPTION_TO_MATERIAL[i]
    best, best_len = None, 0
    for code, g in GUIDANCE.items():
        for kw in g["keywords"]:
            if kw.lower() in text and len(kw) > best_len:  # longest keyword wins ("glass bottle")
                best, best_len = code, len(kw)
    return best


class ScanService:
    def __init__(self, db: AsyncSession, provider: LLMProvider) -> None:
        self.db = db
        self.provider = provider

    async def scan(self, image_jpeg: bytes, *, language: str, hint: str | None,
                   user: User | None) -> ScanResultOut:
        materials = {m.code: m for m in (await self.db.execute(select(WasteMaterial))).scalars()}
        catalog = "\n".join(
            f"- {code}: {g['label']} (usual stream: "
            f"{materials[code].default_stream.value if code in materials else '?'})"
            for code, g in GUIDANCE.items()
        )
        system = SYSTEM_PROMPT.format(catalog=catalog, language=LANGUAGE_NAMES.get(language, "English"))
        prompt = "Classify this waste item."
        if hint:
            prompt += f" The user describes it as: {hint[:200]}"

        raw = await self.provider.generate_json(
            system, [ChatTurn("user", prompt)], RESULT_SCHEMA,
            image=(image_jpeg, "image/jpeg"),
            mock_response=self._mock(hint, language) if self.provider.is_mock else None,
            temperature=0.2,
        )
        result = self._build(raw, language, materials)

        row = RecognitionResult(
            user_id=user.id if user else None,
            material_id=materials[result["material_code"]].id
            if result.get("material_code") in materials else None,
            object_label=result["object_label"][:200],
            material_type=result.get("material_type"),
            stream=WasteStream(result["stream"]) if result.get("stream") else None,
            needs_separation=result["needs_separation"],
            confidence=result.get("confidence"),
            explanation=result["explanation"],
            status=RecognitionStatus(result["status"]),
            language_code=language,
            raw_response=result,
            image_ref=None,  # photos are not stored
        )
        self.db.add(row)
        await self.db.commit()
        await self.db.refresh(row)
        return ScanResultOut(id=row.id, mode=self.provider.name, created_at=row.created_at, **result)

    # ---------- helpers ----------

    def _build(self, raw: dict, language: str, materials: dict[str, WasteMaterial]) -> dict:
        try:
            conf = max(0.0, min(1.0, float(raw.get("confidence"))))
        except (TypeError, ValueError):
            conf = None
        code = raw.get("material_code") if raw.get("material_code") in GUIDANCE else None
        stream = raw.get("stream") if raw.get("stream") in STREAMS else None
        material = materials.get(code) if code else None
        if stream is None and material is not None:
            stream = material.default_stream.value

        unsure = (
            raw.get("is_waste_item") is False
            or conf is None
            or conf < settings.scan_confidence_threshold
            or stream is None
        )
        if unsure:
            return {
                "status": "needs_clarification",
                "object_label": str(raw.get("object_label") or "Unknown item"),
                "material_code": code,
                "material_type": raw.get("material_type"),
                "stream": None,
                "needs_separation": False,
                "confidence": conf,
                "confidence_band": confidence_band(conf),
                "explanation": str(raw.get("explanation") or ""),
                "disposal_steps": [],
                "recyclability": None,
                "recycling_note": None,
                "separation_steps": [],
                "clarification_question": str(raw.get("clarification_question") or "")
                or CLARIFY_QUESTION.get(language, CLARIFY_QUESTION["en"]),
                "clarification_options": CLARIFY_OPTIONS.get(language, CLARIFY_OPTIONS["en"]),
            }

        guidance = GUIDANCE.get(code, {})
        steps = [str(s) for s in (raw.get("disposal_steps") or []) if str(s).strip()]
        return {
            "status": "ok",
            "object_label": str(raw.get("object_label") or guidance.get("label", "Item")),
            "material_code": code,
            "material_type": raw.get("material_type") or (material.material_type if material else None),
            "stream": stream,
            "needs_separation": bool(raw.get("needs_separation")),
            "confidence": conf,
            "confidence_band": confidence_band(conf),
            "explanation": str(raw.get("explanation") or ""),
            "disposal_steps": steps or list(guidance.get("disposal", [])),
            "recyclability": material.recyclability.value if material else None,
            "recycling_note": str(raw.get("recycling_note") or "") or guidance.get("recycling"),
            "separation_steps": [str(s) for s in (raw.get("separation_steps") or []) if str(s).strip()],
            "clarification_question": None,
            "clarification_options": [],
        }

    def _mock(self, hint: str | None, language: str) -> dict:
        """Sample mode: no image analysis. Uses the user's answer/description only."""
        note = SAMPLE_NOTE.get(language, SAMPLE_NOTE["en"])
        code = match_hint(hint or "")
        if code is None:
            return {
                "is_waste_item": True, "object_label": "Unknown item", "material_code": "OTHER",
                "material_type": "", "stream": "unknown", "needs_separation": False,
                "confidence": 0.0, "explanation": note.strip(), "disposal_steps": [],
                "recycling_note": "", "separation_steps": [],
                "clarification_question": CLARIFY_QUESTION.get(language, CLARIFY_QUESTION["en"]),
            }
        g = GUIDANCE[code]
        return {
            "is_waste_item": True, "object_label": g["label"], "material_code": code,
            "material_type": "", "stream": "unknown", "needs_separation": False,
            "confidence": 0.9,
            "explanation": note + f"Based on your description, this looks like: {g['label']}.",
            "disposal_steps": g["disposal"], "recycling_note": g["recycling"],
            "separation_steps": [], "clarification_question": "",
        }
