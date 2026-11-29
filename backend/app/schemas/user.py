import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.config import settings
from app.models.enums import UserRole


class PreferencesOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    language_code: str
    simplified_ui: bool
    tts_enabled: bool
    speech_rate: float
    text_scale: float
    city_id: int | None


class PreferencesUpdate(BaseModel):
    """All fields optional: only the ones sent are changed."""

    language_code: str | None = None
    simplified_ui: bool | None = None
    tts_enabled: bool | None = None
    speech_rate: float | None = Field(default=None, ge=0.5, le=2.0)
    text_scale: float | None = Field(default=None, ge=0.8, le=2.0)
    city_id: int | None = None

    @field_validator("language_code")
    @classmethod
    def supported_language(cls, v: str | None) -> str | None:
        if v is not None and v not in settings.supported_languages:
            raise ValueError(f"Unsupported language. Use one of {settings.supported_languages}")
        return v


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    email: str | None
    display_name: str
    role: UserRole
    created_at: datetime
    preferences: PreferencesOut | None


class UserUpdate(BaseModel):
    display_name: str | None = Field(default=None, min_length=1, max_length=80)
