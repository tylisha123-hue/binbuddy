import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.config import settings


class HistoryTurn(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=4000)


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=settings.chat_max_message_chars)
    # Logged-in users: omit to start a new conversation, or pass one to continue it.
    conversation_id: uuid.UUID | None = None
    # Guests: recent turns kept by the app (nothing is stored on the server).
    history: list[HistoryTurn] = Field(default_factory=list, max_length=20)
    language_code: str | None = None

    @field_validator("message")
    @classmethod
    def not_blank(cls, v: str) -> str:
        v = v.strip()
        if not v:
            raise ValueError("Message cannot be blank")
        return v

    @field_validator("language_code")
    @classmethod
    def supported_language(cls, v: str | None) -> str | None:
        if v is not None and v not in settings.supported_languages:
            raise ValueError(f"Unsupported language. Use one of {settings.supported_languages}")
        return v


class SourceOut(BaseModel):
    id: int
    title: str
    scope: Literal["general", "municipal"]
    city_name: str | None = None
    source_name: str | None = None
    source_url: str | None = None


class MessageOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int | None  # None for guests (not stored)
    role: Literal["user", "assistant"]
    content: str
    in_domain: bool | None = None
    sources: list[SourceOut] = []
    created_at: datetime


class ChatResponse(BaseModel):
    conversation_id: uuid.UUID | None  # None for guests
    stored: bool
    mode: str  # "mock" = sample answers, not real AI
    user_message: MessageOut
    assistant_message: MessageOut


class ConversationSummary(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    title: str
    language_code: str
    created_at: datetime
    updated_at: datetime


class ConversationDetail(ConversationSummary):
    messages: list[MessageOut]
