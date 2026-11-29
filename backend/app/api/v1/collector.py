from fastapi import APIRouter, HTTPException
from sqlalchemy import select

from app.api.deps import CurrentUser, DbSession, OptionalUser
from app.models import CollectorEstimate, WasteMaterial
from app.schemas.collector import CollectorMaterialOut, EstimateIn, EstimateOut
from app.services.pricing_service import PricingError, PricingService

router = APIRouter(prefix="/collector", tags=["collector"])


@router.get("/materials", response_model=list[CollectorMaterialOut])
async def collector_materials(db: DbSession, city_id: int | None = None) -> list[CollectorMaterialOut]:
    """Materials the calculator supports, with the current (average-grade) price per kg."""
    return await PricingService(db).list_materials(city_id)


@router.post("/estimate", response_model=EstimateOut)
async def estimate(data: EstimateIn, db: DbSession, user: OptionalUser) -> EstimateOut:
    """Transparent estimate. Guests: not stored. Logged in: saved to history."""
    try:
        return await PricingService(db).estimate(data, user)
    except PricingError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.message) from exc


@router.get("/estimates")
async def my_estimates(user: CurrentUser, db: DbSession) -> list[dict]:
    rows = (
        await db.execute(
            select(CollectorEstimate, WasteMaterial.code)
            .join(WasteMaterial, WasteMaterial.id == CollectorEstimate.material_id)
            .where(CollectorEstimate.user_id == user.id)
            .order_by(CollectorEstimate.created_at.desc())
            .limit(50)
        )
    ).all()
    return [
        {"id": str(e.id), "material_code": code, "quantity_kg": str(e.quantity_kg),
         "base_min": str(e.base_min), "base_max": str(e.base_max),
         "reward_points": e.reward_points, "created_at": e.created_at.isoformat()}
        for e, code in rows
    ]
