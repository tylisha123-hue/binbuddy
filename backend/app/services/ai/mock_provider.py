"""Sample-mode provider: works with no API key and no internet.

Embeddings use the "hashing trick" (word counts hashed into a fixed-size
vector), which gives real keyword-based retrieval from the knowledge base.
Generated answers are whatever the calling service passes as `mock_response`,
and the app labels them as sample output.
"""

import hashlib
import math
from typing import Literal

from app.core.config import settings
from app.services.ai.base import ChatTurn, LLMProvider
from app.services.ai.text_utils import tokenize

_STOP_WORDS = {
    "a", "an", "the", "and", "or", "of", "to", "in", "on", "at", "for", "with", "is", "are",
    "it", "this", "that", "do", "does", "how", "what", "where", "when", "which", "who", "why",
    "can", "should", "i", "my", "me", "we", "you", "your", "be", "if", "so", "about", "from",
}


def _normalise(token: str) -> str:
    token = token.lower()
    # Very light English stemming so "bottles" matches "bottle".
    if len(token) > 4 and token.endswith("ies"):
        return token[:-3] + "y"
    if len(token) > 3 and token.endswith("s") and not token.endswith("ss"):
        return token[:-1]
    return token


def hashing_embedding(text: str, dims: int) -> list[float]:
    vec = [0.0] * dims
    for raw in tokenize(text):
        if raw in _STOP_WORDS:
            continue
        token = _normalise(raw)
        if len(token) < 2:
            continue
        digest = hashlib.md5(token.encode("utf-8")).digest()
        index = int.from_bytes(digest[:4], "little") % dims
        sign = 1.0 if digest[4] % 2 == 0 else -1.0
        vec[index] += sign
    norm = math.sqrt(sum(v * v for v in vec))
    if norm == 0:
        vec[0] = 1.0  # avoid a zero vector (undefined cosine distance)
        return vec
    return [v / norm for v in vec]


class MockProvider(LLMProvider):
    name = "mock"
    embedding_model_id = "mock-hashing-v1"
    # Keyword vectors: any shared word gives distance < 1; no shared word gives ~1.
    max_relevant_distance = 0.97

    @property
    def is_mock(self) -> bool:
        return True

    async def generate_json(
        self,
        system: str,
        turns: list[ChatTurn],
        schema: dict,
        *,
        mock_response: dict | None = None,
        temperature: float = 0.3,
        image: tuple[bytes, str] | None = None,
    ) -> dict:
        return dict(mock_response or {})  # sample mode never looks at the image

    async def embed(self, texts: list[str], *, task: Literal["document", "query"]) -> list[list[float]]:
        return [hashing_embedding(t, settings.embedding_dimensions) for t in texts]
