from fastapi import APIRouter, HTTPException, Query

from app.api.deps import DbSession, OptionalUser
from app.core.config import settings
from app.schemas.learn import (
    CheckAnswerIn,
    CheckAnswerOut,
    LessonDetail,
    LessonSummary,
    QuizOut,
    QuizSubmitIn,
    QuizSubmitOut,
)
from app.services.learn_service import LearnService, LessonNotFound

router = APIRouter(prefix="/learn", tags=["learn"])


def _lang(language: str) -> str:
    if language not in settings.supported_languages:
        raise HTTPException(status_code=422, detail="Unsupported language")
    return language


@router.get("/lessons", response_model=list[LessonSummary])
async def lessons(db: DbSession, user: OptionalUser, language: str = Query("en")) -> list[LessonSummary]:
    return await LearnService(db).list_lessons(_lang(language), user)


@router.get("/lessons/{slug}", response_model=LessonDetail)
async def lesson(slug: str, db: DbSession, user: OptionalUser, language: str = Query("en")) -> LessonDetail:
    try:
        return await LearnService(db).lesson(slug, _lang(language), user)
    except LessonNotFound as exc:
        raise HTTPException(status_code=404, detail="Lesson not found") from exc


@router.get("/lessons/{slug}/quiz", response_model=QuizOut)
async def quiz(slug: str, db: DbSession, language: str = Query("en")) -> QuizOut:
    try:
        return await LearnService(db).quiz(slug, _lang(language))
    except LessonNotFound as exc:
        raise HTTPException(status_code=404, detail="Lesson not found") from exc


@router.post("/quiz/check", response_model=CheckAnswerOut)
async def check_answer(data: CheckAnswerIn, db: DbSession) -> CheckAnswerOut:
    """Instant feedback for one answer (correct option + explanation)."""
    result = await LearnService(db).check(data.question_id, data.option_id)
    if result is None:
        raise HTTPException(status_code=404, detail="Question or option not found")
    return result


@router.post("/lessons/{slug}/quiz", response_model=QuizSubmitOut)
async def submit_quiz(slug: str, data: QuizSubmitIn, db: DbSession, user: OptionalUser) -> QuizSubmitOut:
    """Score on the server. Logged-in users get progress saved and points (once per lesson)."""
    _lang(data.language_code)
    try:
        return await LearnService(db).submit(slug, data, user)
    except LessonNotFound as exc:
        raise HTTPException(status_code=404, detail="Lesson not found") from exc
