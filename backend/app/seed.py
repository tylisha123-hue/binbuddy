"""Idempotent seed data. Run with:  python -m app.seed

IMPORTANT: every price below is SAMPLE DATA invented for development and demos.
It is NOT a market rate. All rows are stored with is_verified=False so the app
labels them "Sample estimate". An admin must replace them with prices from a
real, named source before they can be marked verified.
"""

import asyncio
from datetime import date
from decimal import Decimal

from sqlalchemy import select

from app.core.database import SessionLocal, engine
from app.models import City, MaterialPrice, RewardRule, WasteMaterial
from app.models.enums import QualityGrade, Recyclability, WasteStream
from app.seed_lessons import seed_lessons

CITIES = [
    ("Rajkot", "Gujarat"),
    ("Ahmedabad", "Gujarat"),
    ("Surat", "Gujarat"),
    ("Mumbai", "Maharashtra"),
    ("Pune", "Maharashtra"),
    ("Delhi", "Delhi"),
    ("Bengaluru", "Karnataka"),
    ("Chennai", "Tamil Nadu"),
    ("Hyderabad", "Telangana"),
    ("Kolkata", "West Bengal"),
    ("Indore", "Madhya Pradesh"),
    ("Jaipur", "Rajasthan"),
]

W, D, S, SC = WasteStream.WET, WasteStream.DRY, WasteStream.SANITARY, WasteStream.SPECIAL_CARE
Y, C, N = Recyclability.YES, Recyclability.CONDITIONAL, Recyclability.NO

# (code, material_type, stream, recyclability, collector_eligible, icon)
MATERIALS = [
    ("PET_BOTTLE", "plastic", D, Y, True, "bottle"),
    ("RIGID_PLASTIC", "plastic", D, C, True, "container"),
    ("PLASTIC_FILM", "plastic", D, C, False, "bag"),
    ("MULTILAYER_PACKAGING", "composite", D, N, False, "snack_packet"),
    ("TETRA_PAK", "composite", D, C, False, "carton"),
    ("CARDBOARD", "paper", D, Y, True, "box"),
    ("NEWSPAPER", "paper", D, Y, True, "newspaper"),
    ("MIXED_PAPER", "paper", D, Y, True, "paper"),
    ("ALUMINIUM_CAN", "metal", D, Y, True, "can"),
    ("IRON_STEEL", "metal", D, Y, True, "metal"),
    ("GLASS_BOTTLE", "glass", D, Y, True, "glass_bottle"),
    ("FOOD_LEFTOVERS", "organic", W, N, False, "food"),
    ("VEGETABLE_PEELS", "organic", W, N, False, "peel"),
    ("TEA_LEAVES", "organic", W, N, False, "tea"),
    ("GARDEN_WASTE", "organic", W, N, False, "leaf"),
    ("DIAPER", "sanitary", S, N, False, "diaper"),
    ("SANITARY_PAD", "sanitary", S, N, False, "pad"),
    ("BATTERY", "hazardous", SC, C, False, "battery"),
    ("E_WASTE", "electronic", SC, C, False, "phone"),
    ("MEDICINES", "hazardous", SC, N, False, "medicine"),
    ("PAINT_CHEMICAL_CAN", "hazardous", SC, N, False, "paint"),
    ("CFL_BULB", "hazardous", SC, C, False, "bulb"),
]

# SAMPLE price ranges in INR per kg for AVERAGE grade (national fallback, city_id NULL).
SAMPLE_PRICES = {
    "PET_BOTTLE": ("10", "18"),
    "RIGID_PLASTIC": ("8", "15"),
    "CARDBOARD": ("6", "12"),
    "NEWSPAPER": ("10", "16"),
    "MIXED_PAPER": ("5", "10"),
    "ALUMINIUM_CAN": ("90", "130"),
    "IRON_STEEL": ("22", "32"),
    "GLASS_BOTTLE": ("1", "3"),
}
SAMPLE_SOURCE = "SAMPLE DATA - not a market rate"


async def seed() -> None:
    async with SessionLocal() as db:
        # Cities
        existing = {
            (c.name, c.state) for c in (await db.execute(select(City))).scalars()
        }
        for name, state in CITIES:
            if (name, state) not in existing:
                db.add(City(name=name, state=state, country="IN"))

        # Materials
        materials = {m.code: m for m in (await db.execute(select(WasteMaterial))).scalars()}
        for code, mtype, stream, recyc, eligible, icon in MATERIALS:
            m = materials.get(code)
            if m is None:
                m = WasteMaterial(code=code)
                db.add(m)
                materials[code] = m
            m.name_key = f"material_{code.lower()}"
            m.material_type = mtype
            m.default_stream = stream
            m.recyclability = recyc
            m.collector_eligible = eligible
            m.icon_key = icon
            m.disposal_key = f"disposal_{code.lower()}"
        await db.flush()

        # Sample prices (only inserted if no price exists yet for that material)
        priced = {
            p.material_id for p in (await db.execute(select(MaterialPrice))).scalars()
        }
        for code, (lo, hi) in SAMPLE_PRICES.items():
            mat = materials[code]
            if mat.id not in priced:
                db.add(
                    MaterialPrice(
                        material_id=mat.id,
                        city_id=None,
                        quality_grade=QualityGrade.AVERAGE,
                        price_min_per_kg=Decimal(lo),
                        price_max_per_kg=Decimal(hi),
                        currency="INR",
                        is_verified=False,
                        source=SAMPLE_SOURCE,
                        valid_from=date(2026, 1, 1),
                    )
                )

        # Default reward rule: points only, never money.
        default_rule = (
            await db.execute(select(RewardRule).where(RewardRule.material_id.is_(None)))
        ).scalar_one_or_none()
        if default_rule is None:
            db.add(RewardRule(material_id=None, points_per_kg=Decimal("2"),
                              max_points_per_day=200, active=True))

        lessons = await seed_lessons(db)
        await db.commit()
    print(f"Seed complete: {len(CITIES)} cities, {len(MATERIALS)} materials, "
          f"{len(SAMPLE_PRICES)} sample prices (unverified), {lessons} lessons with quizzes.")


async def _main() -> None:
    await seed()
    await engine.dispose()


if __name__ == "__main__":
    asyncio.run(_main())
