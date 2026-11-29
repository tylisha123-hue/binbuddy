"""Provider-neutral AI interface. Swap providers by changing LLM_PROVIDER in .env."""

from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Literal


@dataclass(frozen=True)
class ChatTurn:
    role: Literal["user", "assistant"]
    text: str


class AIProviderError(Exception):
    """The AI service failed (network, quota, bad response). Safe message for clients."""


class AIConfigError(Exception):
    """The selected AI provider is not configured (e.g. missing API key)."""


class LLMProvider(ABC):
    #: Short name shown to the app, e.g. "mock" or "gemini".
    name: str
    #: Identifier stored with each embedding so vectors from different models never mix.
    embedding_model_id: str
    #: Knowledge entries farther than this cosine distance are treated as unrelated.
    #: Each embedding model has its own scale, so this is set per provider.
    max_relevant_distance: float = 0.7

    @property
    def is_mock(self) -> bool:
        return False

    @abstractmethod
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
        """Return a JSON object matching `schema`.

        `image` = (bytes, mime type), attached to the last user turn (waste scanner).

        `mock_response` is only used by the mock provider (sample mode), so the
        calling service controls exactly what sample output looks like.
        """

    @abstractmethod
    async def embed(self, texts: list[str], *, task: Literal["document", "query"]) -> list[list[float]]:
        """Return one vector per text, each of settings.embedding_dimensions floats."""
