"""Collector Support: transparent price estimates and reward points.

Calculation (all shown to the user):
  base payment range = quantity_kg x price range per kg   (rounded to 2 decimals)
  reward points      = floor(quantity_kg x points_per_kg), capped per day if a cap is set
Points are an ESTIMATE: they are credited only after a confirmed sale with a partner
buyer, which does not exist yet, so nothing is credited here and no payment is promised.
"""

import math
from dataclasses import dataclass
from datetime import UTC, date, datetime
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.models import City, CollectorEstimate, MaterialPrice, RewardRule, User, WasteMaterial
from app.models.enums import QualityGrade
from app.schemas.collector import CollectorMaterialOut, EstimateIn, EstimateOut

CENTS = Decimal("0.01")


class PricingError(Exception):
    def __init__(self, message: str, status_code: int = 404) -> None:
        super().__init__(message)
        self.message = message
        self.status_code = status_code


@dataclass
class _Price:
    row: MaterialPrice
    multiplier: Decimal
    adjusted: bool


def _multiplier(grade: QualityGrade) -> Decimal:
    return {
        QualityGrade.CLEAN: Decimal(str(settings.grade_multiplier_clean)),
        QualityGrade.AVERAGE: Decimal("1"),
        QualityGrade.POOR: Decimal(str(settings.grade_multiplier_poor)),
    }[grade]


class PricingService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def _current_price(self, material_id: int, city_id: int | None,
                             grade: QualityGrade) -> MaterialPrice | None:
        today = date.today()
        stmt = (
            select(MaterialPrice)
            .where(
                MaterialPrice.material_id == material_id,
                MaterialPrice.quality_grade == grade,
                MaterialPrice.valid_from <= today,
                or_(MaterialPrice.valid_to.is_(None), MaterialPrice.valid_to >= today),
                MaterialPrice.city_id == city_id if city_id is not None else MaterialPrice.city_id.is_(None),
            )
            .order_by(MaterialPrice.valid_from.desc())
            .limit(1)
        )
        return (await self.db.execute(stmt)).scalar_one_or_none()

    async def find_price(self, material_id: int, city_id: int | None, grade: QualityGrade) -> _Price | None:
        """City+grade → India+grade → city average x multiplier → India average x multiplier."""
        candidates: list[tuple[int | None, QualityGrade, bool]] = []
        if city_id is not None:
            candidates.append((city_id, grade, False))
        candidates.append((None, grade, False))
        if grade != QualityGrade.AVERAGE:
            if city_id is not None:
                candidates.append((city_id, QualityGrade.AVERAGE, True))
            candidates.append((None, QualityGrade.AVERAGE, True))
        for c_id, g, adjusted in candidates:
            row = await self._current_price(material_id, c_id, g)
            if row is not None:
                return _Price(row, _multiplier(grade) if adjusted else Decimal("1"), adjusted)
        return None

    async def list_materials(self, city_id: int | None) -> list[CollectorMaterialOut]:
        materials = (
            await self.db.execute(
                select(WasteMaterial).where(WasteMaterial.collector_eligible.is_(True)).order_by(WasteMaterial.id)
            )
        ).scalars().all()
        out = []
        for m in materials:
            price = await self.find_price(m.id, city_id, QualityGrade.AVERAGE)
            city_name = None
            if price and price.row.city_id is not None:
                city = await self.db.get(City, price.row.city_id)
                city_name = city.name if city else None
            out.append(CollectorMaterialOut(
                code=m.code, name_key=m.name_key, material_type=m.material_type, icon_key=m.icon_key,
                price_min_per_kg=price.row.price_min_per_kg if price else None,
                price_max_per_kg=price.row.price_max_per_kg if price else None,
                currency=price.row.currency if price else None,
                is_verified=bool(price and price.row.is_verified),
                price_city=city_name,
            ))
        return out

    async def estimate(self, data: EstimateIn, user: User | None) -> EstimateOut:
        material = (
            await self.db.execute(select(WasteMaterial).where(WasteMaterial.code == data.material_code))
        ).scalar_one_or_none()
        if material is None or not material.collector_eligible:
            raise PricingError("This material is not supported by the calculator")
        if data.city_id is not None and await self.db.get(City, data.city_id) is None:
            raise PricingError("Unknown city", 422)

        price = await self.find_price(material.id, data.city_id, data.quality_grade)
        if price is None:
            raise PricingError("No price is available for this material yet")
        row, mult = price.row, price.multiplier

        pmin = (row.price_min_per_kg * mult).quantize(CENTS, ROUND_HALF_UP)
        pmax = (row.price_max_per_kg * mult).quantize(CENTS, ROUND_HALF_UP)
        qty = data.quantity_kg
        base_min = (qty * pmin).quantize(CENTS, ROUND_HALF_UP)
        base_max = (qty * pmax).quantize(CENTS, ROUND_HALF_UP)

        rule = await self._reward_rule(material.id)
        per_kg = rule.points_per_kg if rule else Decimal("0")
        points = math.floor(qty * per_kg)
        cap = rule.max_points_per_day if rule else None
        if cap is not None:
            points = min(points, cap)

        city_name = None
        if row.city_id is not None:
            city = await self.db.get(City, row.city_id)
            city_name = city.name if city else None

        notes = []
        if not row.is_verified:
            notes.append("sample_price")
        if row.city_id is None and data.city_id is not None:
            notes.append("no_city_price_used_india_default")
        if price.adjusted:
            notes.append("grade_adjusted")
        notes.append("points_not_credited_until_confirmed_sale")
        notes.append("buyer_prices_vary")

        estimate_id = None
        created_at = datetime.now(UTC)
        if user is not None:
            stored = CollectorEstimate(
                user_id=user.id, material_id=material.id, city_id=data.city_id, quantity_kg=qty,
                quality_grade=data.quality_grade,
                price_snapshot={"price_id": row.id, "min": str(pmin), "max": str(pmax),
                                "currency": row.currency, "verified": row.is_verified,
                                "source": row.source, "multiplier": str(mult)},
                base_min=base_min, base_max=base_max, reward_points=points,
            )
            self.db.add(stored)
            await self.db.commit()
            await self.db.refresh(stored)
            estimate_id, created_at = stored.id, stored.created_at

        return EstimateOut(
            id=estimate_id, material_code=material.code, quantity_kg=qty,
            quality_grade=data.quality_grade, price_city=city_name,
            price_min_per_kg=pmin, price_max_per_kg=pmax, currency=row.currency,
            grade_adjusted=price.adjusted, grade_multiplier=mult,
            base_min=base_min, base_max=base_max,
            reward_points=points, reward_points_per_kg=per_kg, reward_daily_cap=cap,
            is_verified=row.is_verified, source=row.source, price_valid_from=row.valid_from,
            notes=notes, created_at=created_at,
        )

    async def _reward_rule(self, material_id: int) -> RewardRule | None:
        specific = (
            await self.db.execute(
                select(RewardRule).where(RewardRule.material_id == material_id, RewardRule.active.is_(True))
            )
        ).scalar_one_or_none()
        if specific:
            return specific
        return (
            await self.db.execute(
                select(RewardRule).where(RewardRule.material_id.is_(None), RewardRule.active.is_(True))
            )
        ).scalar_one_or_none()
