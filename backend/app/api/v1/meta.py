"""Public, no-login endpoints the app needs on start-up."""

from fastapi import APIRouter
from sqlalchemy import select

from app.api.deps import DbSession
from app.core.config import settings
from app.models import City
from app.models.enums import WasteStream
from app.schemas.meta import AppConfigOut, CityOut, LanguageOut

router = APIRouter(prefix="/meta", tags=["meta"])

_LANGUAGE_NAMES = {
    "en": ("English", "English"),
    "hi": ("हिन्दी", "Hindi"),
}


@router.get("/config", response_model=AppConfigOut)
async def app_config() -> AppConfigOut:
    return AppConfigOut(
        languages=[
            LanguageOut(code=c, native_name=_LANGUAGE_NAMES[c][0], english_name=_LANGUAGE_NAMES[c][1])
            for c in settings.supported_languages
            if c in _LANGUAGE_NAMES
        ],
        default_language=settings.default_language,
        waste_streams=[s.value for s in WasteStream],
        guest_features=["chat", "scan", "learn", "collector_calculator"],
        ai_mode=settings.llm_provider,
    )


@router.get("/cities", response_model=list[CityOut])
async def list_cities(db: DbSession) -> list[CityOut]:
    result = await db.execute(
        select(City).where(City.is_active.is_(True)).order_by(City.name)
    )
    return [CityOut.model_validate(c) for c in result.scalars()]
