import io

import pytest
from PIL import Image

from app.core.database import SessionLocal
from app.seed import seed
from app.services.ai.base import ChatTurn, LLMProvider
from app.services.image_service import InvalidImage, normalise_image
from app.services.scan_service import ScanService, match_hint

SCAN = "/api/v1/scan"


def make_jpeg(size=(800, 600), with_gps=False) -> bytes:
    img = Image.new("RGB", size, (30, 140, 60))
    buf = io.BytesIO()
    if with_gps:
        exif = Image.Exif()
        exif[0x010F] = "PhoneMaker"  # camera make
        exif[0x8825] = {1: "N", 2: (22.0, 18.0, 0.0)}  # GPS info
        img.save(buf, format="JPEG", exif=exif)
    else:
        img.save(buf, format="JPEG")
    return buf.getvalue()


def make_png() -> bytes:
    buf = io.BytesIO()
    Image.new("RGBA", (300, 300), (200, 10, 10, 255)).save(buf, format="PNG")
    return buf.getvalue()


@pytest.fixture
async def materials():
    await seed()


def files(data: bytes, name="photo.jpg", ctype="image/jpeg"):
    return {"image": (name, data, ctype)}


def auth(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


# ---------- image safety ----------

def test_exif_and_gps_are_removed_and_image_resized():
    original = make_jpeg(size=(3000, 2000), with_gps=True)
    assert Image.open(io.BytesIO(original)).getexif()  # has EXIF before
    cleaned = normalise_image(original)
    img = Image.open(io.BytesIO(cleaned))
    assert img.format == "JPEG"
    assert max(img.size) == 1280
    assert not img.getexif()


def test_png_is_accepted_and_converted():
    assert Image.open(io.BytesIO(normalise_image(make_png()))).format == "JPEG"


def test_non_image_rejected_even_with_jpg_name():
    with pytest.raises(InvalidImage):
        normalise_image(b"<?php echo 'not an image'; ?>")


async def test_upload_validation(client, materials):
    r = await client.post(SCAN, files=files(b"hello", name="x.jpg"))
    assert r.status_code == 422
    big = b"\xff\xd8" + b"0" * (5 * 1024 * 1024 + 10)
    r = await client.post(SCAN, files=files(big))
    assert r.status_code == 422 and "larger" in r.json()["detail"]
    r = await client.post(SCAN, files=files(make_jpeg()), data={"language_code": "gu"})
    assert r.status_code == 422


# ---------- sample mode flow ----------

async def test_sample_mode_asks_instead_of_guessing(client, materials):
    r = await client.post(SCAN, files=files(make_jpeg()))
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["mode"] == "mock"
    assert body["status"] == "needs_clarification"
    assert body["stream"] is None
    assert len(body["clarification_options"]) == 7
    assert body["clarification_question"]


async def test_answering_the_question_gives_a_full_result(client, materials):
    r = await client.post(SCAN, files=files(make_jpeg()), data={"hint": "Glass"})
    body = r.json()
    assert body["status"] == "ok"
    assert body["material_code"] == "GLASS_BOTTLE"
    assert body["stream"] == "dry"
    assert body["recyclability"] == "yes"
    assert body["disposal_steps"]
    assert body["explanation"].startswith("[Sample mode")
    assert body["confidence_band"] == "high"


@pytest.mark.parametrize("hint,code,stream,recyclable", [
    ("used diaper", "DIAPER", "sanitary", "no"),
    ("old phone battery", "BATTERY", "special_care", "conditional"),
    ("banana peels", "VEGETABLE_PEELS", "wet", "no"),
    ("chips packet", "MULTILAYER_PACKAGING", "dry", "no"),  # dry but NOT recyclable
])
async def test_streams_and_recyclability(client, materials, hint, code, stream, recyclable):
    body = (await client.post(SCAN, files=files(make_jpeg()), data={"hint": hint})).json()
    assert (body["material_code"], body["stream"], body["recyclability"]) == (code, stream, recyclable)


def test_hint_matching_hindi_and_options():
    assert match_hint("प्लास्टिक की बोतल") == "PET_BOTTLE"
    assert match_hint("काँच") == "GLASS_BOTTLE"  # Hindi clarification option
    assert match_hint("glass bottle") == "GLASS_BOTTLE"
    assert match_hint("something random") is None


# ---------- history and reports ----------

async def test_history_only_for_logged_in_owner(client, registered, materials):
    await client.post(SCAN, files=files(make_jpeg()), data={"hint": "newspaper"}, headers=auth(registered))
    await client.post(SCAN, files=files(make_jpeg()), data={"hint": "battery"})  # guest
    assert (await client.get(f"{SCAN}/history")).status_code == 401
    history = (await client.get(f"{SCAN}/history", headers=auth(registered))).json()
    assert len(history) == 1 and history[0]["object_label"] == "Newspaper"


async def test_report_wrong_result(client, registered, materials):
    guest_id = (await client.post(SCAN, files=files(make_jpeg()), data={"hint": "glass"})).json()["id"]
    r = await client.post(f"{SCAN}/{guest_id}/report", json={"suggested_stream": "dry",
                                                             "comment": "It was plastic"})
    assert r.status_code == 201
    assert (await client.post(f"{SCAN}/{guest_id}/report", json={})).status_code == 422

    owned_id = (await client.post(SCAN, files=files(make_jpeg()), data={"hint": "glass"},
                                  headers=auth(registered))).json()["id"]
    # someone else (a guest) cannot report another user's private result
    assert (await client.post(f"{SCAN}/{owned_id}/report",
                              json={"comment": "x"})).status_code == 404
    assert (await client.post(f"{SCAN}/{owned_id}/report", json={"comment": "x"},
                              headers=auth(registered))).status_code == 201


# ---------- real-AI path (stubbed model output) ----------

class StubVision(LLMProvider):
    name = "stub"
    embedding_model_id = "stub"

    def __init__(self, response: dict) -> None:
        self.response = response
        self.got_image = None

    async def generate_json(self, system, turns: list[ChatTurn], schema, *, mock_response=None,
                            temperature=0.3, image=None):
        self.got_image = image
        return self.response

    async def embed(self, texts, *, task):
        return [[0.0] * 768 for _ in texts]


BASE = {
    "is_waste_item": True, "object_label": "Food-stained pizza box", "material_code": "CARDBOARD",
    "material_type": "paper", "stream": "dry", "needs_separation": True, "confidence": 0.86,
    "explanation": "Cardboard with grease stains.", "disposal_steps": ["Tear off the clean lid."],
    "recycling_note": "Clean parts are recyclable; greasy parts are not.",
    "separation_steps": ["Tear off the clean lid for dry waste.", "Greasy base: follow local rule."],
    "clarification_question": "",
}


async def test_model_result_with_separation(materials):
    stub = StubVision(BASE)
    async with SessionLocal() as db:
        out = await ScanService(db, stub).scan(make_jpeg(), language="en", hint=None, user=None)
    assert stub.got_image[1] == "image/jpeg"
    assert out.status == "ok" and out.needs_separation and len(out.separation_steps) == 2
    assert out.recyclability == "yes"  # from the catalogue (cardboard)
    assert out.confidence_band == "high"


async def test_low_confidence_or_not_waste_becomes_question(materials):
    for change in ({"confidence": 0.3}, {"is_waste_item": False}, {"stream": "unknown",
                                                                     "material_code": "OTHER"}):
        async with SessionLocal() as db:
            out = await ScanService(db, StubVision({**BASE, **change})).scan(
                make_jpeg(), language="hi", hint=None, user=None)
        assert out.status == "needs_clarification", change
        assert out.stream is None
        assert out.clarification_options[0] == "खाना या पौधों का कचरा"
