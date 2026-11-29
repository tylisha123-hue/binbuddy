import uuid
from datetime import date
from decimal import Decimal

from sqlalchemy import (
    BigInteger,
    Boolean,
    CheckConstraint,
    Date,
    ForeignKey,
    Identity,
    Index,
    Integer,
    Numeric,
    String,
    UniqueConstraint,
    Uuid,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, CreatedAtMixin, TimestampMixin, str_enum
from app.models.enums import QualityGrade


class MaterialPrice(TimestampMixin, Base):
    """Price range per kg for a material, city and quality grade.

    city_id NULL = national fallback. is_verified=False means "sample estimate"
    and the app must label it that way.
    """

    __tablename__ = "material_prices"
    __table_args__ = (
        CheckConstraint("price_min_per_kg > 0", name="price_min_positive"),
        CheckConstraint("price_max_per_kg >= price_min_per_kg", name="price_max_gte_min"),
        CheckConstraint("valid_to IS NULL OR valid_to >= valid_from", name="valid_range"),
        CheckConstraint("NOT is_verified OR source IS NOT NULL", name="verified_needs_source"),
        UniqueConstraint(
            "material_id", "city_id", "quality_grade", "valid_from",
            name="uq_material_prices_material_city_grade_from",
            postgresql_nulls_not_distinct=True,
        ),
        Index("ix_material_prices_lookup", "material_id", "city_id", "quality_grade"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    material_id: Mapped[int] = mapped_column(
        ForeignKey("waste_materials.id", ondelete="CASCADE"), nullable=False
    )
    city_id: Mapped[int | None] = mapped_column(ForeignKey("cities.id", ondelete="CASCADE"))
    quality_grade: Mapped[QualityGrade] = mapped_column(
        str_enum(QualityGrade, "quality_grade"), nullable=False
    )
    price_min_per_kg: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    price_max_per_kg: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    currency: Mapped[str] = mapped_column(String(3), default="INR", nullable=False)
    is_verified: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    source: Mapped[str | None] = mapped_column(String(255))
    valid_from: Mapped[date] = mapped_column(Date, nullable=False)
    valid_to: Mapped[date | None] = mapped_column(Date)
    updated_by: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("users.id", ondelete="SET NULL")
    )


class CollectorEstimate(CreatedAtMixin, Base):
    __tablename__ = "collector_estimates"
    __table_args__ = (
        CheckConstraint("quantity_kg > 0 AND quantity_kg <= 10000", name="quantity_range"),
        CheckConstraint("base_max >= base_min AND base_min >= 0", name="base_range"),
        CheckConstraint("reward_points >= 0", name="points_non_negative"),
        Index("ix_collector_estimates_user_created", "user_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    material_id: Mapped[int] = mapped_column(
        ForeignKey("waste_materials.id", ondelete="RESTRICT"), nullable=False
    )
    city_id: Mapped[int | None] = mapped_column(ForeignKey("cities.id", ondelete="SET NULL"))
    quantity_kg: Mapped[Decimal] = mapped_column(Numeric(10, 2), nullable=False)
    quality_grade: Mapped[QualityGrade] = mapped_column(
        str_enum(QualityGrade, "quality_grade"), nullable=False
    )
    # Copy of the price row used, so old estimates stay explainable after price updates.
    price_snapshot: Mapped[dict] = mapped_column(JSONB, nullable=False)
    base_min: Mapped[Decimal] = mapped_column(Numeric(12, 2), nullable=False)
    base_max: Mapped[Decimal] = mapped_column(Numeric(12, 2), nullable=False)
    reward_points: Mapped[int] = mapped_column(Integer, default=0, nullable=False)


class RewardRule(TimestampMixin, Base):
    """Points (not money) awarded per kg. material_id NULL = default rule."""

    __tablename__ = "reward_rules"
    __table_args__ = (
        CheckConstraint("points_per_kg >= 0", name="points_per_kg_non_negative"),
        CheckConstraint("max_points_per_day IS NULL OR max_points_per_day > 0",
                        name="daily_cap_positive"),
        UniqueConstraint("material_id", name="uq_reward_rules_material_id",
                         postgresql_nulls_not_distinct=True),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    material_id: Mapped[int | None] = mapped_column(
        ForeignKey("waste_materials.id", ondelete="CASCADE")
    )
    points_per_kg: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    max_points_per_day: Mapped[int | None] = mapped_column(Integer)
    active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)


class RewardLedgerEntry(CreatedAtMixin, Base):
    """Append-only points ledger. Balance = SUM(points) for a user."""

    __tablename__ = "reward_ledger"
    __table_args__ = (
        CheckConstraint("points <> 0", name="points_non_zero"),
        # Prevents awarding twice for the same estimate/lesson/etc.
        UniqueConstraint("user_id", "reason", "reference_type", "reference_id",
                         name="uq_reward_ledger_award_once"),
        Index("ix_reward_ledger_user_created", "user_id", "created_at"),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    points: Mapped[int] = mapped_column(Integer, nullable=False)
    reason: Mapped[str] = mapped_column(String(50), nullable=False)  # e.g. "recycling_estimate"
    reference_type: Mapped[str | None] = mapped_column(String(30))
    reference_id: Mapped[str | None] = mapped_column(String(64))
