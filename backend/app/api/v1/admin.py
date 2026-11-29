"""Admin-only price management (use /docs with an admin token).

Create an admin with:  python -m app.create_admin you@example.com "Your Name"
Retire an old price by setting valid_to instead of deleting it (keeps history honest).
"""

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError

from app.api.deps import DbSession, require_roles
from app.models import City, MaterialPrice, User, WasteMaterial
from app.models.enums import UserRole
from app.schemas.collector import PriceIn, PriceOut, PriceUpdate

router = APIRouter(prefix="/admin", tags=["admin"])
AdminUser = Depends(require_roles(UserRole.ADMIN))


def _out(p: MaterialPrice, code: str) -> PriceOut:
    return PriceOut(id=p.id, material_code=code, city_id=p.city_id, quality_grade=p.quality_grade,
                    price_min_per_kg=p.price_min_per_kg, price_max_per_kg=p.price_max_per_kg,
                    currency=p.currency, is_verified=p.is_verified, source=p.source,
                    valid_from=p.valid_from, valid_to=p.valid_to)


@router.get("/prices", response_model=list[PriceOut])
async def list_prices(db: DbSession, admin: User = AdminUser) -> list[PriceOut]:
    rows = (
        await db.execute(
            select(MaterialPrice, WasteMaterial.code)
            .join(WasteMaterial, WasteMaterial.id == MaterialPrice.material_id)
            .order_by(WasteMaterial.code, MaterialPrice.valid_from.desc())
        )
    ).all()
    return [_out(p, code) for p, code in rows]


@router.post("/prices", response_model=PriceOut, status_code=status.HTTP_201_CREATED)
async def create_price(data: PriceIn, db: DbSession, admin: User = AdminUser) -> PriceOut:
    material = (
        await db.execute(select(WasteMaterial).where(WasteMaterial.code == data.material_code))
    ).scalar_one_or_none()
    if material is None:
        raise HTTPException(status_code=422, detail="Unknown material_code")
    if data.city_id is not None and await db.get(City, data.city_id) is None:
        raise HTTPException(status_code=422, detail="Unknown city_id")
    price = MaterialPrice(
        material_id=material.id, city_id=data.city_id, quality_grade=data.quality_grade,
        price_min_per_kg=data.price_min_per_kg, price_max_per_kg=data.price_max_per_kg,
        currency=data.currency.upper(), is_verified=data.is_verified, source=data.source,
        valid_from=data.valid_from, valid_to=data.valid_to, updated_by=admin.id,
    )
    db.add(price)
    try:
        await db.commit()
    except IntegrityError as exc:
        await db.rollback()
        raise HTTPException(status_code=409,
                            detail="A price for this material, city, grade and date already exists") from exc
    await db.refresh(price)
    return _out(price, material.code)


@router.patch("/prices/{price_id}", response_model=PriceOut)
async def update_price(price_id: int, data: PriceUpdate, db: DbSession,
                       admin: User = AdminUser) -> PriceOut:
    price = await db.get(MaterialPrice, price_id)
    if price is None:
        raise HTTPException(status_code=404, detail="Price not found")
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(price, field, value)
    price.updated_by = admin.id
    try:
        await db.commit()
    except IntegrityError as exc:  # e.g. min > max, or verified without source
        await db.rollback()
        raise HTTPException(status_code=422, detail="Invalid price values") from exc
    await db.refresh(price)
    material = await db.get(WasteMaterial, price.material_id)
    return _out(price, material.code)
