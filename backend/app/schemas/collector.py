import uuid
from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, Field, model_validator

from app.models.enums import QualityGrade


class CollectorMaterialOut(BaseModel):
    code: str
    name_key: str
    material_type: str
    icon_key: str | None
    price_min_per_kg: Decimal | None
    price_max_per_kg: Decimal | None
    currency: str | None
    is_verified: bool
    price_city: str | None  # None = all-India default price


class EstimateIn(BaseModel):
    material_code: str = Field(min_length=1, max_length=50)
    quantity_kg: Decimal = Field(gt=0, le=10000, max_digits=8, decimal_places=2)
    city_id: int | None = None
    quality_grade: QualityGrade = QualityGrade.AVERAGE


class EstimateOut(BaseModel):
    id: uuid.UUID | None  # None for guests (not stored)
    material_code: str
    quantity_kg: Decimal
    quality_grade: QualityGrade
    price_city: str | None  # city whose price was used; None = all-India default
    price_min_per_kg: Decimal
    price_max_per_kg: Decimal
    currency: str
    grade_adjusted: bool  # True when no price existed for this grade and a multiplier was applied
    grade_multiplier: Decimal
    base_min: Decimal
    base_max: Decimal
    reward_points: int
    reward_points_per_kg: Decimal
    reward_daily_cap: int | None
    is_verified: bool
    source: str | None
    price_valid_from: date
    notes: list[str]
    created_at: datetime


class PriceIn(BaseModel):
    material_code: str
    city_id: int | None = None
    quality_grade: QualityGrade = QualityGrade.AVERAGE
    price_min_per_kg: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    price_max_per_kg: Decimal = Field(gt=0, max_digits=10, decimal_places=2)
    currency: str = Field(default="INR", min_length=3, max_length=3)
    is_verified: bool = False
    source: str | None = Field(default=None, max_length=255)
    valid_from: date
    valid_to: date | None = None

    @model_validator(mode="after")
    def check(self) -> "PriceIn":
        if self.price_max_per_kg < self.price_min_per_kg:
            raise ValueError("price_max_per_kg must be >= price_min_per_kg")
        if self.is_verified and not self.source:
            raise ValueError("A verified price needs a source")
        if self.valid_to and self.valid_to < self.valid_from:
            raise ValueError("valid_to must be on or after valid_from")
        return self


class PriceUpdate(BaseModel):
    price_min_per_kg: Decimal | None = Field(default=None, gt=0, max_digits=10, decimal_places=2)
    price_max_per_kg: Decimal | None = Field(default=None, gt=0, max_digits=10, decimal_places=2)
    is_verified: bool | None = None
    source: str | None = Field(default=None, max_length=255)
    valid_to: date | None = None


class PriceOut(BaseModel):
    id: int
    material_code: str
    city_id: int | None
    quality_grade: QualityGrade
    price_min_per_kg: Decimal
    price_max_per_kg: Decimal
    currency: str
    is_verified: bool
    source: str | None
    valid_from: date
    valid_to: date | None
