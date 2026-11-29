"""Google Gemini provider using the public REST API (no SDK dependency).

Endpoints used:
  POST {base}/models/{model}:generateContent        (structured JSON output)
  POST {base}/models/{embedding_model}:batchEmbedContents
The API key is sent in the x-goog-api-key header, never in the URL.
"""

import base64
import json
import logging
from typing import Literal

import httpx

from app.core.config import settings
from app.services.ai.base import AIConfigError, AIProviderError, ChatTurn, LLMProvider

logger = logging.getLogger("binbuddy.ai.gemini")


class GeminiProvider(LLMProvider):
    name = "gemini"

    def __init__(
        self,
        api_key: str | None = None,
        model: str | None = None,
        embedding_model: str | None = None,
        base_url: str | None = None,
        transport: httpx.AsyncBaseTransport | None = None,  # injectable for tests
    ) -> None:
        self.api_key = api_key or settings.gemini_api_key
        if not self.api_key:
            raise AIConfigError("GEMINI_API_KEY is not set")
        self.model = model or settings.gemini_model
        self.embedding_model = embedding_model or settings.gemini_embedding_model
        self.base_url = (base_url or settings.gemini_base_url).rstrip("/")
        self.embedding_model_id = f"gemini:{self.embedding_model}:{settings.embedding_dimensions}"
        self._transport = transport

    def _client(self) -> httpx.AsyncClient:
        return httpx.AsyncClient(
            base_url=self.base_url,
            timeout=settings.ai_timeout_seconds,
            headers={"x-goog-api-key": self.api_key, "Content-Type": "application/json"},
            transport=self._transport,
        )

    async def _post(self, path: str, body: dict) -> dict:
        try:
            async with self._client() as client:
                response = await client.post(path, json=body)
        except httpx.HTTPError as exc:
            logger.warning("Gemini network error: %s", exc)
            raise AIProviderError("Could not reach the AI service") from exc
        if response.status_code == 429:
            raise AIProviderError("AI service quota or rate limit reached")
        if response.status_code >= 400:
            # Log details server-side only; never return them to the client.
            logger.warning("Gemini HTTP %s: %s", response.status_code, response.text[:500])
            raise AIProviderError("The AI service returned an error")
        return response.json()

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
        contents = [
            {"role": "model" if t.role == "assistant" else "user", "parts": [{"text": t.text}]}
            for t in turns
        ]
        if image is not None and contents:
            data, mime = image
            contents[-1]["parts"].insert(
                0, {"inlineData": {"mimeType": mime, "data": base64.b64encode(data).decode("ascii")}}
            )
        body = {
            "systemInstruction": {"parts": [{"text": system}]},
            "contents": contents,
            "generationConfig": {
                "temperature": temperature,
                "responseMimeType": "application/json",
                "responseSchema": schema,
            },
        }
        data = await self._post(f"/models/{self.model}:generateContent", body)

        candidates = data.get("candidates") or []
        if not candidates:
            reason = (data.get("promptFeedback") or {}).get("blockReason", "unknown")
            raise AIProviderError(f"No answer from the AI service ({reason})")
        parts = (candidates[0].get("content") or {}).get("parts") or []
        text = "".join(p.get("text", "") for p in parts if not p.get("thought"))
        if not text:
            raise AIProviderError(
                f"Empty answer from the AI service ({candidates[0].get('finishReason', 'unknown')})"
            )
        try:
            result = json.loads(text)
        except json.JSONDecodeError as exc:
            raise AIProviderError("The AI service returned invalid JSON") from exc
        if not isinstance(result, dict):
            raise AIProviderError("The AI service returned an unexpected format")
        return result

    async def embed(self, texts: list[str], *, task: Literal["document", "query"]) -> list[list[float]]:
        task_type = "RETRIEVAL_DOCUMENT" if task == "document" else "RETRIEVAL_QUERY"
        vectors: list[list[float]] = []
        for start in range(0, len(texts), 100):  # API batch limit safety
            batch = texts[start : start + 100]
            body = {
                "requests": [
                    {
                        "model": f"models/{self.embedding_model}",
                        "content": {"parts": [{"text": t}]},
                        "taskType": task_type,
                        "outputDimensionality": settings.embedding_dimensions,
                    }
                    for t in batch
                ]
            }
            data = await self._post(f"/models/{self.embedding_model}:batchEmbedContents", body)
            embeddings = data.get("embeddings") or []
            if len(embeddings) != len(batch):
                raise AIProviderError("Embedding count mismatch from the AI service")
            for e in embeddings:
                values = e.get("values") or []
                if len(values) != settings.embedding_dimensions:
                    raise AIProviderError("Unexpected embedding size from the AI service")
                vectors.append(values)
        return vectors
