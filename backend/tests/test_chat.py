import json

import httpx
import pytest

from app.knowledge.content import KNOWLEDGE
from app.seed_knowledge import seed_knowledge
from app.services.ai.base import AIProviderError, ChatTurn
from app.services.ai.gemini_provider import GeminiProvider
from app.services.ai.mock_provider import hashing_embedding
from app.services.ai.text_utils import tokenize
from app.services.chat_service import REFUSALS

CHAT = "/api/v1/chat/messages"


@pytest.fixture
async def knowledge():
    await seed_knowledge()


def auth(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


# ---------- knowledge base ----------

async def test_seed_knowledge_idempotent():
    total, embedded = await seed_knowledge()
    assert total == len(KNOWLEDGE) and embedded == len(KNOWLEDGE)
    total, embedded = await seed_knowledge()
    assert embedded == 0  # nothing changed, nothing re-embedded
    _, embedded = await seed_knowledge(force=True)
    assert embedded == len(KNOWLEDGE)


def test_tokenize_keeps_hindi_words_whole():
    assert tokenize("कचरा कहाँ फेंकें?") == ["कचरा", "कहाँ", "फेंकें"]
    assert tokenize("E-waste, please!") == ["e-waste", "please"]


def test_hashing_embedding_is_unit_length():
    v = hashing_embedding("plastic bottles", 768)
    assert len(v) == 768
    assert abs(sum(x * x for x in v) - 1.0) < 1e-9


# ---------- guest chat (not stored) ----------

async def test_guest_in_domain_answer_grounded_in_knowledge(client, knowledge):
    r = await client.post(CHAT, json={"message": "Where should I throw old batteries?"})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["stored"] is False and body["conversation_id"] is None
    assert body["mode"] == "mock"
    bot = body["assistant_message"]
    assert bot["content"].startswith("[Sample mode")
    assert bot["sources"], "answer should cite a knowledge entry"
    assert bot["sources"][0]["title"] == "Batteries"
    assert bot["sources"][0]["scope"] == "general"


async def test_off_topic_question_is_refused(client, knowledge):
    r = await client.post(CHAT, json={"message": "Who won the cricket world cup?"})
    body = r.json()
    assert body["user_message"]["in_domain"] is False
    assert body["assistant_message"]["content"] == REFUSALS["en"]
    assert body["assistant_message"]["sources"] == []


async def test_refusal_in_hindi(client, knowledge):
    r = await client.post(CHAT, json={"message": "आज मौसम कैसा है?", "language_code": "hi"})
    assert r.json()["assistant_message"]["content"] == REFUSALS["hi"]


async def test_hindi_waste_question_accepted(client, knowledge):
    r = await client.post(CHAT, json={"message": "प्लास्टिक की बोतल कहाँ डालें?", "language_code": "hi"})
    body = r.json()
    assert body["user_message"]["in_domain"] is True
    assert body["assistant_message"]["content"].startswith("[नमूना मोड")


async def test_greeting_is_answered(client, knowledge):
    r = await client.post(CHAT, json={"message": "Hello"})
    assert r.json()["user_message"]["in_domain"] is True
    assert "BinBuddy" in r.json()["assistant_message"]["content"]


async def test_validation(client):
    assert (await client.post(CHAT, json={"message": "   "})).status_code == 422
    assert (await client.post(CHAT, json={"message": "x" * 1001})).status_code == 422
    assert (await client.post(CHAT, json={"message": "hi", "language_code": "gu"})).status_code == 422


# ---------- logged-in chat (stored) ----------

async def test_logged_in_conversation_is_stored_and_continues(client, registered, knowledge):
    r1 = await client.post(CHAT, headers=auth(registered),
                           json={"message": "How do I compost at home?", "language_code": "en"})
    assert r1.status_code == 200, r1.text
    b1 = r1.json()
    assert b1["stored"] is True and b1["assistant_message"]["id"] is not None
    conv_id = b1["conversation_id"]

    r2 = await client.post(CHAT, headers=auth(registered),
                           json={"message": "What about glass bottles?", "conversation_id": conv_id})
    assert r2.json()["conversation_id"] == conv_id

    listing = (await client.get("/api/v1/chat/conversations", headers=auth(registered))).json()
    assert len(listing) == 1 and listing[0]["title"].startswith("How do I compost")

    detail = (await client.get(f"/api/v1/chat/conversations/{conv_id}", headers=auth(registered))).json()
    assert [m["role"] for m in detail["messages"]] == ["user", "assistant", "user", "assistant"]
    assert detail["messages"][1]["sources"]  # sources survive storage


async def test_cannot_read_or_continue_another_users_conversation(client, registered, knowledge):
    r = await client.post(CHAT, headers=auth(registered), json={"message": "compost tips"})
    conv_id = r.json()["conversation_id"]

    other = (await client.post("/api/v1/auth/register", json={
        "email": "ravi@example.com", "password": "recycle456", "display_name": "Ravi"})).json()
    assert (await client.get(f"/api/v1/chat/conversations/{conv_id}",
                             headers=auth(other))).status_code == 404
    assert (await client.post(CHAT, headers=auth(other),
                              json={"message": "plastic?", "conversation_id": conv_id})).status_code == 404


async def test_delete_conversation(client, registered, knowledge):
    conv_id = (await client.post(CHAT, headers=auth(registered),
                                 json={"message": "paper recycling"})).json()["conversation_id"]
    url = f"/api/v1/chat/conversations/{conv_id}"
    assert (await client.delete(url, headers=auth(registered))).status_code == 204
    assert (await client.get(url, headers=auth(registered))).status_code == 404


async def test_language_defaults_to_user_preference(client, registered, knowledge):
    # `registered` user chose Hindi at sign-up.
    r = await client.post(CHAT, headers=auth(registered), json={"message": "What is the capital of France?"})
    assert r.json()["assistant_message"]["content"] == REFUSALS["hi"]


# ---------- Gemini provider (simulated API, no network) ----------

def _gemini(handler) -> GeminiProvider:
    return GeminiProvider(api_key="test-key", model="test-model", embedding_model="test-embed",
                          base_url="https://example.test/v1beta",
                          transport=httpx.MockTransport(handler))


async def test_gemini_generate_json_request_and_parsing():
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["url"] = str(request.url)
        seen["key"] = request.headers.get("x-goog-api-key")
        seen["body"] = json.loads(request.content)
        answer = {"in_domain": True, "answer": "Rinse it.", "used_sources": [1]}
        return httpx.Response(200, json={"candidates": [{"content": {"parts": [
            {"text": "thinking...", "thought": True},
            {"text": json.dumps(answer)}]}}]})

    result = await _gemini(handler).generate_json(
        "SYSTEM", [ChatTurn("user", "hi"), ChatTurn("assistant", "hello"), ChatTurn("user", "bottle?")],
        {"type": "OBJECT"})
    assert result == {"in_domain": True, "answer": "Rinse it.", "used_sources": [1]}
    assert seen["url"] == "https://example.test/v1beta/models/test-model:generateContent"
    assert "key=" not in seen["url"] and seen["key"] == "test-key"  # key only in header
    assert [c["role"] for c in seen["body"]["contents"]] == ["user", "model", "user"]
    assert seen["body"]["systemInstruction"]["parts"][0]["text"] == "SYSTEM"
    assert seen["body"]["generationConfig"]["responseMimeType"] == "application/json"


async def test_gemini_errors_become_safe_provider_errors():
    async def run(response):
        with pytest.raises(AIProviderError):
            await _gemini(lambda r: response).generate_json("s", [ChatTurn("user", "x")], {})

    await run(httpx.Response(429, json={}))
    await run(httpx.Response(500, text="internal details"))
    await run(httpx.Response(200, json={"candidates": [], "promptFeedback": {"blockReason": "SAFETY"}}))
    await run(httpx.Response(200, json={"candidates": [{"content": {"parts": [{"text": "not json"}]}}]}))


async def test_gemini_embeddings():
    def handler(request: httpx.Request) -> httpx.Response:
        body = json.loads(request.content)
        assert body["requests"][0]["taskType"] == "RETRIEVAL_QUERY"
        assert body["requests"][0]["outputDimensionality"] == 768
        return httpx.Response(200, json={"embeddings": [{"values": [0.1] * 768}] * len(body["requests"])})

    vectors = await _gemini(handler).embed(["a", "b"], task="query")
    assert len(vectors) == 2 and len(vectors[0]) == 768


async def test_gemini_requires_api_key(monkeypatch):
    from app.core.config import settings
    from app.services.ai.base import AIConfigError

    monkeypatch.setattr(settings, "gemini_api_key", None)
    with pytest.raises(AIConfigError):
        GeminiProvider()
