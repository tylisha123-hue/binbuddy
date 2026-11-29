"""Application settings, loaded from environment variables (or a .env file).

Secrets (database password, JWT key, AI API keys) are NEVER hard-coded here.
"""

from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    # --- General ---
    app_name: str = "BinBuddy API"
    environment: str = "development"  # development | test | production
    api_v1_prefix: str = "/api/v1"

    # --- Database ---
    # Example: postgresql+asyncpg://binbuddy:secret@localhost:5432/binbuddy
    database_url: str

    # --- Security ---
    jwt_secret_key: str = Field(min_length=32)
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 30

    # --- Rate limiting ---
    rate_limit_enabled: bool = True
    rate_limit_default: str = "120/minute"
    rate_limit_auth: str = "10/minute"

    # --- CORS (only needed for browser clients; the mobile app ignores CORS) ---
    cors_origins: list[str] = []

    # --- Languages actually implemented (do not add until translated + tested) ---
    supported_languages: list[str] = ["en", "hi"]
    default_language: str = "en"

    # --- Uploads (used from Phase 4) ---
    upload_dir: str = "uploads"
    max_upload_mb: int = 5

    # --- AI providers (used from Phase 3). "mock" works without any API key. ---
    llm_provider: str = "mock"  # mock | gemini
    speech_provider: str = "mock"  # mock | sarvam | device
    gemini_api_key: str | None = None
    gemini_model: str = "gemini-3.5-flash-lite"  # change to e.g. gemini-3.8-flash for higher quality
    gemini_embedding_model: str = "gemini-embedding-001"
    gemini_base_url: str = "https://generativelanguage.googleapis.com/v1beta"
    ai_timeout_seconds: float = 30.0
    sarvam_api_key: str | None = None
    embedding_dimensions: int = 768  # fixed by migration 0001; do not change without a migration

    # --- Waste scanner ---
    rate_limit_scan: str = "10/minute"
    scan_confidence_threshold: float = 0.6  # below this the app asks a clarifying question

    # --- Collector support ---
    # Used only when no price exists for the chosen quality grade (clearly labelled as adjusted).
    grade_multiplier_clean: float = 1.1
    grade_multiplier_poor: float = 0.8

    # --- Learning ---
    lesson_points: int = 10  # points awarded once per lesson when the quiz is passed

    # --- Chatbot ---
    rate_limit_chat: str = "20/minute"
    chat_history_turns: int = 10  # previous messages sent to the model for follow-ups
    chat_max_message_chars: int = 1000
    rag_top_k: int = 4
    # Optional override of the provider's relevance cut-off (cosine distance). Empty = provider default.
    rag_max_distance: float | None = None

    @property
    def is_production(self) -> bool:
        return self.environment == "production"


@lru_cache
def get_settings() -> Settings:
    return Settings()  # type: ignore[call-arg]


settings = get_settings()
