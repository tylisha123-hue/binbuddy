import uuid

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Float,
    ForeignKey,
    Index,
    String,
    Text,
    Uuid,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, CreatedAtMixin, TimestampMixin, str_enum
from app.models.enums import RecognitionStatus, Recyclability, WasteStream


class WasteMaterial(TimestampMixin, Base):
    """Catalogue of materials/objects BinBuddy knows about."""

    __tablename__ = "waste_materials"

    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(50), unique=True, nullable=False)  # e.g. PET_BOTTLE
    name_key: Mapped[str] = mapped_column(String(100), nullable=False)  # i18n key in the app
    material_type: Mapped[str] = mapped_column(String(50), nullable=False)  # plastic, paper...
    default_stream: Mapped[WasteStream] = mapped_column(
        str_enum(WasteStream, "waste_stream"), nullable=False
    )
    recyclability: Mapped[Recyclability] = mapped_column(
        str_enum(Recyclability, "recyclability"), nullable=False
    )
    collector_eligible: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    icon_key: Mapped[str | None] = mapped_column(String(50))
    disposal_key: Mapped[str | None] = mapped_column(String(100))


class RecognitionResult(CreatedAtMixin, Base):
    __tablename__ = "recognition_results"
    __table_args__ = (
        CheckConstraint("confidence IS NULL OR (confidence >= 0 AND confidence <= 1)",
                        name="confidence_range"),
        CheckConstraint("status = 'needs_clarification' OR stream IS NOT NULL",
                        name="stream_required_when_ok"),
        Index("ix_recognition_results_user_created", "user_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    # Nullable: guests can scan without an account.
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    material_id: Mapped[int | None] = mapped_column(
        ForeignKey("waste_materials.id", ondelete="SET NULL")
    )
    object_label: Mapped[str] = mapped_column(String(200), nullable=False)
    material_type: Mapped[str | None] = mapped_column(String(50))
    stream: Mapped[WasteStream | None] = mapped_column(str_enum(WasteStream, "waste_stream"))
    needs_separation: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    confidence: Mapped[float | None] = mapped_column(Float)
    explanation: Mapped[str | None] = mapped_column(Text)
    status: Mapped[RecognitionStatus] = mapped_column(
        str_enum(RecognitionStatus, "recognition_status"), nullable=False
    )
    language_code: Mapped[str] = mapped_column(String(8), nullable=False)
    raw_response: Mapped[dict] = mapped_column(JSONB, default=dict, nullable=False)
    # Image kept ONLY if the user consents (e.g. when reporting a wrong result).
    image_ref: Mapped[str | None] = mapped_column(String(500))


class RecognitionReport(CreatedAtMixin, Base):
    """User feedback that a classification was wrong."""

    __tablename__ = "recognition_reports"

    id: Mapped[int] = mapped_column(primary_key=True)
    result_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("recognition_results.id", ondelete="CASCADE"), index=True, nullable=False
    )
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    suggested_label: Mapped[str | None] = mapped_column(String(200))
    suggested_stream: Mapped[WasteStream | None] = mapped_column(
        str_enum(WasteStream, "waste_stream")
    )
    comment: Mapped[str | None] = mapped_column(Text)
    image_consent: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
