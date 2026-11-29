import uuid
from typing import Annotated

from fastapi import APIRouter, File, Form, HTTPException, Request, UploadFile, status
from sqlalchemy import select

from app.api.deps import CurrentUser, DbSession, OptionalUser
from app.core.config import settings
from app.core.rate_limit import limiter
from app.models import RecognitionReport, RecognitionResult
from app.models.enums import WasteStream
from app.schemas.scan import ScanHistoryItem, ScanReportIn, ScanResultOut
from app.services.ai.base import AIConfigError, AIProviderError
from app.services.ai.factory import get_llm_provider
from app.services.image_service import InvalidImage, max_upload_bytes, normalise_image
from app.services.scan_service import ScanService

router = APIRouter(prefix="/scan", tags=["scan"])


@router.post("", response_model=ScanResultOut)
@limiter.limit(settings.rate_limit_scan)
async def scan_image(
    request: Request,
    db: DbSession,
    user: OptionalUser,
    image: Annotated[UploadFile, File(description="JPEG, PNG or WEBP photo")],
    language_code: Annotated[str, Form()] = "en",
    hint: Annotated[str | None, Form(max_length=200, description="Optional hint")] = None,
) -> ScanResultOut:
    """Identify a waste item. Works for guests. The photo itself is never stored."""
    if language_code not in settings.supported_languages:
        raise HTTPException(status_code=422, detail="Unsupported language")
    data = await image.read(max_upload_bytes() + 1)
    try:
        jpeg = normalise_image(data)
    except InvalidImage as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc
    try:
        service = ScanService(db, get_llm_provider())
        return await service.scan(jpeg, language=language_code, hint=hint, user=user)
    except AIConfigError as exc:
        raise HTTPException(status_code=503, detail="The AI service is not configured") from exc
    except AIProviderError as exc:
        raise HTTPException(
            status_code=502, detail="The AI service is unavailable. Please try again."
        ) from exc


@router.get("/history", response_model=list[ScanHistoryItem])
async def scan_history(user: CurrentUser, db: DbSession) -> list[ScanHistoryItem]:
    rows = (
        await db.execute(
            select(RecognitionResult)
            .where(RecognitionResult.user_id == user.id)
            .order_by(RecognitionResult.created_at.desc())
            .limit(50)
        )
    ).scalars()
    return [
        ScanHistoryItem(id=r.id, object_label=r.object_label,
                        stream=r.stream.value if r.stream else None,
                        status=r.status.value, created_at=r.created_at)
        for r in rows
    ]


@router.post("/{result_id}/report", status_code=status.HTTP_201_CREATED)
async def report_result(result_id: uuid.UUID, data: ScanReportIn, db: DbSession,
                        user: OptionalUser) -> dict:
    """Report a wrong classification (helps improve BinBuddy)."""
    result = await db.get(RecognitionResult, result_id)
    if result is None or (result.user_id is not None and (user is None or user.id != result.user_id)):
        raise HTTPException(status_code=404, detail="Scan result not found")
    if not (data.suggested_label or data.suggested_stream or data.comment):
        raise HTTPException(status_code=422, detail="Tell us what is wrong")
    db.add(RecognitionReport(
        result_id=result.id,
        user_id=user.id if user else None,
        suggested_label=data.suggested_label,
        suggested_stream=WasteStream(data.suggested_stream) if data.suggested_stream else None,
        comment=data.comment,
        image_consent=False,
    ))
    await db.commit()
    return {"status": "received"}
