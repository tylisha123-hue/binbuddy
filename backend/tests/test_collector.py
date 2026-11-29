from decimal import Decimal

import pytest
from sqlalchemy import select, update

from app.core.database import SessionLocal
from app.models import City, User
from app.models.enums import UserRole
from app.seed import seed

EST = "/api/v1/collector/estimate"


@pytest.fixture
async def data():
    await seed()


def auth(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


async def city_id(name: str) -> int:
    async with SessionLocal() as s:
        return (await s.execute(select(City.id).where(City.name == name))).scalar_one()


async def make_admin(client) -> dict:
    tokens = (await client.post("/api/v1/auth/register", json={
        "email": "admin@example.com", "password": "admin12345", "display_name": "Admin"})).json()
    async with SessionLocal() as s:
        await s.execute(update(User).where(User.email == "admin@example.com").values(role=UserRole.ADMIN))
        await s.commit()
    return tokens


async def test_materials_list_has_sample_prices(client, data):
    items = (await client.get("/api/v1/collector/materials")).json()
    codes = [m["code"] for m in items]
    assert "PET_BOTTLE" in codes and "DIAPER" not in codes  # only collector materials
    pet = next(m for m in items if m["code"] == "PET_BOTTLE")
    assert pet["price_min_per_kg"] == "10.00" and pet["is_verified"] is False


async def test_transparent_estimate_math(client, data):
    r = await client.post(EST, json={"material_code": "PET_BOTTLE", "quantity_kg": "5"})
    assert r.status_code == 200, r.text
    e = r.json()
    # sample price 10-18 INR/kg x 5 kg
    assert (e["price_min_per_kg"], e["price_max_per_kg"]) == ("10.00", "18.00")
    assert (e["base_min"], e["base_max"]) == ("50.00", "90.00")
    assert e["reward_points"] == 10  # 2 points/kg x 5 kg
    assert e["is_verified"] is False
    assert "sample_price" in e["notes"]
    assert "points_not_credited_until_confirmed_sale" in e["notes"]
    assert e["id"] is None  # guest: not stored


async def test_grade_adjustment_and_rounding(client, data):
    e = (await client.post(EST, json={"material_code": "ALUMINIUM_CAN", "quantity_kg": "2.35",
                                      "quality_grade": "clean"})).json()
    assert e["grade_adjusted"] is True and e["grade_multiplier"] == "1.1"
    assert e["price_min_per_kg"] == "99.00"  # 90 x 1.1
    assert e["base_min"] == str((Decimal("2.35") * Decimal("99.00")).quantize(Decimal("0.01")))
    assert e["reward_points"] == 4  # floor(2.35 x 2)


async def test_city_price_preferred_and_fallback_noted(client, data):
    rajkot = await city_id("Rajkot")
    e = (await client.post(EST, json={"material_code": "CARDBOARD", "quantity_kg": "10",
                                      "city_id": rajkot})).json()
    assert e["price_city"] is None and "no_city_price_used_india_default" in e["notes"]

    admin = await make_admin(client)
    r = await client.post("/api/v1/admin/prices", headers=auth(admin), json={
        "material_code": "CARDBOARD", "city_id": rajkot, "price_min_per_kg": "8",
        "price_max_per_kg": "11", "is_verified": True, "source": "Rajkot scrap market survey (test)",
        "valid_from": "2026-01-01"})
    assert r.status_code == 201, r.text
    e = (await client.post(EST, json={"material_code": "CARDBOARD", "quantity_kg": "10",
                                      "city_id": rajkot})).json()
    assert e["price_city"] == "Rajkot" and e["is_verified"] is True
    assert e["base_min"] == "80.00" and "sample_price" not in e["notes"]


async def test_daily_points_cap(client, data):
    e = (await client.post(EST, json={"material_code": "IRON_STEEL", "quantity_kg": "500"})).json()
    assert e["reward_points"] == 200 and e["reward_daily_cap"] == 200


async def test_validation(client, data):
    assert (await client.post(EST, json={"material_code": "PET_BOTTLE",
                                         "quantity_kg": "0"})).status_code == 422
    assert (await client.post(EST, json={"material_code": "PET_BOTTLE",
                                         "quantity_kg": "20000"})).status_code == 422
    assert (await client.post(EST, json={"material_code": "DIAPER", "quantity_kg": "1"})).status_code == 404
    assert (await client.post(EST, json={"material_code": "PET_BOTTLE", "quantity_kg": "1",
                                         "city_id": 9999})).status_code == 422


async def test_logged_in_estimates_are_saved(client, registered, data):
    e = (await client.post(EST, headers=auth(registered),
                           json={"material_code": "NEWSPAPER", "quantity_kg": "3"})).json()
    assert e["id"] is not None
    history = (await client.get("/api/v1/collector/estimates", headers=auth(registered))).json()
    assert len(history) == 1 and history[0]["material_code"] == "NEWSPAPER"


async def test_admin_prices_are_protected_and_validated(client, registered, data):
    body = {"material_code": "PET_BOTTLE", "price_min_per_kg": "12", "price_max_per_kg": "20",
            "valid_from": "2026-06-01"}
    assert (await client.post("/api/v1/admin/prices", json=body)).status_code == 401
    assert (await client.post("/api/v1/admin/prices", json=body,
                              headers=auth(registered))).status_code == 403
    admin = await make_admin(client)
    bad = {**body, "price_min_per_kg": "30"}
    assert (await client.post("/api/v1/admin/prices", json=bad, headers=auth(admin))).status_code == 422
    unverified_source = {**body, "is_verified": True}
    assert (await client.post("/api/v1/admin/prices", json=unverified_source,
                              headers=auth(admin))).status_code == 422
    created = (await client.post("/api/v1/admin/prices", json=body, headers=auth(admin))).json()
    # newer price (valid from June) now wins
    e = (await client.post(EST, json={"material_code": "PET_BOTTLE", "quantity_kg": "1"})).json()
    assert e["price_min_per_kg"] == "12.00"
    r = await client.patch(f"/api/v1/admin/prices/{created['id']}", headers=auth(admin),
                           json={"price_min_per_kg": "99"})
    assert r.status_code == 422  # min > max rejected by the database constraint
    assert len((await client.get("/api/v1/admin/prices", headers=auth(admin))).json()) == 9
