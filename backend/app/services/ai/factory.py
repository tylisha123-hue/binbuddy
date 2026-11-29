"""Chooses the AI provider from settings.LLM_PROVIDER."""

from functools import lru_cache

from app.core.config import settings
from app.services.ai.base import AIConfigError, LLMProvider


@lru_cache
def get_llm_provider() -> LLMProvider:
    name = settings.llm_provider.lower()
    if name == "mock":
        from app.services.ai.mock_provider import MockProvider

        return MockProvider()
    if name == "gemini":
        from app.services.ai.gemini_provider import GeminiProvider

        return GeminiProvider()  # raises AIConfigError if GEMINI_API_KEY is missing
    raise AIConfigError(f"Unknown LLM_PROVIDER '{settings.llm_provider}'. Use 'mock' or 'gemini'.")
