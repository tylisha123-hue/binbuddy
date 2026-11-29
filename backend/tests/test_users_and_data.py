from datetime import date
from decimal import Decimal

import pytest
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError

from app.core.database import SessionLocal
from app.models import MaterialPrice, WasteMaterial
from app.models.enums import QualityGrade, Recyclability, WasteStream
from app.seed import seed


def auth(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


async def test_update_preferences(client, registered):
    r = await client.patch("/api/v1/users/me/preferences", headers=auth(registered),
                           json={"language_code": "en", "simplified_ui": True, "speech_rate": 0.8})
    assert r.status_code == 200
    assert r.json()["simplified_ui"] is True
    assert r.json()["speech_rate"] == 0.8

    bad = await client.patch("/api/v1/users/me/preferences", headers=auth(registered),
                             json={"speech_rate": 5})
    assert bad.status_code == 422
    unknown_city = await client.patch("/api/v1/users/me/preferences", headers=auth(registered),
                                      json={"city_id": 9999})
    assert unknown_city.status_code == 422


async def test_delete_account(client, registered):
    assert (await client.delete("/api/v1/users/me", headers=auth(registered))).status_code == 204
    assert (await client.get("/api/v1/users/me", headers=auth(registered))).status_code == 401


async def test_meta_config_is_public(client):
    r = await client.get("/api/v1/meta/config")
    assert r.status_code == 200
    body = r.json()
    assert [lang["code"] for lang in body["languages"]] == ["en", "hi"]
    assert body["waste_streams"] == ["wet", "dry", "sanitary", "special_care"]


async def test_seed_is_idempotent_and_prices_unverified(client):
    await seed()
    await seed()  # running twice must not duplicate
    async with SessionLocal() as s:
        assert await s.scalar(select(func.count()).select_from(WasteMaterial)) == 22
        prices = (await s.execute(select(MaterialPrice))).scalars().all()
        assert len(prices) == 8
        assert all(p.is_verified is False for p in prices)
    cities = await client.get("/api/v1/meta/cities")
    assert len(cities.json()) == 12


async def test_price_constraints_enforced():
    async with SessionLocal() as s:
        m = WasteMaterial(code="TEST", name_key="t", material_type="plastic",
                          default_stream=WasteStream.DRY, recyclability=Recyclability.YES)
        s.add(m)
        await s.flush()
        s.add(MaterialPrice(material_id=m.id, quality_grade=QualityGrade.AVERAGE,
                            price_min_per_kg=Decimal("20"), price_max_per_kg=Decimal("10"),
                            valid_from=date(2026, 1, 1)))
        with pytest.raises(IntegrityError):
            await s.flush()
        await s.rollback()

    async with SessionLocal() as s:
        m = WasteMaterial(code="TEST2", name_key="t", material_type="plastic",
                          default_stream=WasteStream.DRY, recyclability=Recyclability.YES)
        s.add(m)
        await s.flush()
        # Verified price without a source is not allowed.
        s.add(MaterialPrice(material_id=m.id, quality_grade=QualityGrade.AVERAGE,
                            price_min_per_kg=Decimal("5"), price_max_per_kg=Decimal("10"),
                            is_verified=True, source=None, valid_from=date(2026, 1, 1)))
        with pytest.raises(IntegrityError):
            await s.flush()
        await s.rollback()
