"""Test setup: runs against a real PostgreSQL test database.

Set TEST_DATABASE_URL, e.g.
  postgresql+asyncpg://binbuddy:binbuddy@localhost:5432/binbuddy_test
The schema is rebuilt with the real Alembic migration, so migrations are tested too.
"""

import os
import subprocess
import sys
from pathlib import Path

import pytest

TEST_DB = os.environ.get(
    "TEST_DATABASE_URL", "postgresql+asyncpg://binbuddy:binbuddy@localhost:5432/binbuddy_test"
)
os.environ["DATABASE_URL"] = TEST_DB
os.environ["ENVIRONMENT"] = "test"
os.environ["RATE_LIMIT_ENABLED"] = "false"
os.environ["LLM_PROVIDER"] = "mock"  # tests never call a paid API
os.environ.setdefault("JWT_SECRET_KEY", "test-secret-key-that-is-at-least-32-characters")

BACKEND_DIR = Path(__file__).resolve().parents[1]

import httpx  # noqa: E402
from sqlalchemy import text  # noqa: E402

from app.core.database import SessionLocal, engine  # noqa: E402
from app.main import app  # noqa: E402


def _alembic(*args: str) -> None:
    subprocess.run([sys.executable, "-m", "alembic", *args], cwd=BACKEND_DIR, check=True,
                   env=os.environ.copy(), capture_output=True)


@pytest.fixture(scope="session", autouse=True)
async def database():
    _alembic("downgrade", "base")
    _alembic("upgrade", "head")
    yield
    await engine.dispose()


@pytest.fixture(autouse=True)
async def clean_tables():
    yield
    async with SessionLocal() as s:
        await s.execute(text(
            "TRUNCATE users, refresh_tokens, material_prices, reward_rules, waste_materials, "
            "cities, knowledge_chunks, recognition_results, lessons RESTART IDENTITY CASCADE"
        ))
        await s.commit()


@pytest.fixture
async def client():
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test") as c:
        yield c


@pytest.fixture
async def registered(client):
    r = await client.post("/api/v1/auth/register", json={
        "email": "Asha@Example.com", "password": "recycle123",
        "display_name": "Asha", "language_code": "hi",
    })
    assert r.status_code == 201, r.text
    return r.json()
