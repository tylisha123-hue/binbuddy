import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

Stream = Literal["wet", "dry", "sanitary", "special_care"]


class ScanResultOut(BaseModel):
    id: uuid.UUID
    status: Literal["ok", "needs_clarification"]
    mode: str  # "mock" = sample mode, the photo was NOT analysed by AI
    object_label: str
    material_code: str | None = None
    material_type: str | None = None
    stream: Stream | None = None
    needs_separation: bool = False
    confidence: float | None = None
    confidence_band: Literal["high", "medium", "low"] | None = None
    explanation: str = ""
    disposal_steps: list[str] = []
    recyclability: Literal["yes", "conditional", "no"] | None = None
    recycling_note: str | None = None
    separation_steps: list[str] = []
    clarification_question: str | None = None
    clarification_options: list[str] = []
    created_at: datetime


class ScanHistoryItem(BaseModel):
    id: uuid.UUID
    object_label: str
    stream: Stream | None
    status: str
    created_at: datetime


class ScanReportIn(BaseModel):
    suggested_label: str | None = Field(default=None, max_length=200)
    suggested_stream: Stream | None = None
    comment: str | None = Field(default=None, max_length=1000)
