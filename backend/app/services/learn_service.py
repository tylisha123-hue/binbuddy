"""Education Hub: lessons, quizzes (scored on the server), progress and points."""

import math
from datetime import UTC, datetime

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.config import settings
from app.models import (
    Lesson,
    LessonProgress,
    LessonTranslation,
    QuizAttempt,
    QuizQuestion,
    RewardLedgerEntry,
    User,
)
from app.schemas.learn import (
    CheckAnswerOut,
    LessonDetail,
    LessonSummary,
    QuizOptionOut,
    QuizOut,
    QuizQuestionOut,
    QuizResultItem,
    QuizSubmitIn,
    QuizSubmitOut,
)


class LessonNotFound(Exception):
    pass


def pass_mark(total: int) -> int:
    """At least two thirds correct (2 of 3)."""
    return math.ceil(total * 2 / 3)


class LearnService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def _translation(self, lesson: Lesson, language: str) -> LessonTranslation:
        by_lang = {t.language_code: t for t in lesson.translations}
        return by_lang.get(language) or by_lang["en"]

    async def _question_count(self, lesson_id: int, language: str) -> int:
        return await self.db.scalar(
            select(func.count()).select_from(QuizQuestion)
            .where(QuizQuestion.lesson_id == lesson_id, QuizQuestion.language_code == language)
        ) or 0

    async def _progress(self, user: User | None) -> dict[int, LessonProgress]:
        if user is None:
            return {}
        rows = (
            await self.db.execute(select(LessonProgress).where(LessonProgress.user_id == user.id))
        ).scalars()
        return {p.lesson_id: p for p in rows}

    async def _get_lesson(self, slug: str) -> Lesson:
        lesson = (
            await self.db.execute(
                select(Lesson).options(selectinload(Lesson.translations))
                .where(Lesson.slug == slug, Lesson.is_published.is_(True))
            )
        ).scalar_one_or_none()
        if lesson is None:
            raise LessonNotFound()
        return lesson

    def _summary(self, lesson: Lesson, tr: LessonTranslation, count: int,
                 progress: LessonProgress | None, user: User | None) -> dict:
        return {
            "slug": lesson.slug, "topic": lesson.topic, "icon": lesson.illustration_key,
            "title": tr.title, "summary": tr.summary, "sort_order": lesson.sort_order,
            "question_count": count, "language_code": tr.language_code,
            "completed": (bool(progress and progress.completed) if user else None),
            "best_score": progress.best_score if progress else None,
        }

    async def list_lessons(self, language: str, user: User | None) -> list[LessonSummary]:
        lessons = (
            await self.db.execute(
                select(Lesson).options(selectinload(Lesson.translations))
                .where(Lesson.is_published.is_(True)).order_by(Lesson.sort_order)
            )
        ).scalars().all()
        progress = await self._progress(user)
        out = []
        for lesson in lessons:
            tr = await self._translation(lesson, language)
            count = await self._question_count(lesson.id, tr.language_code)
            out.append(LessonSummary(**self._summary(lesson, tr, count, progress.get(lesson.id), user)))
        return out

    async def lesson(self, slug: str, language: str, user: User | None) -> LessonDetail:
        lesson = await self._get_lesson(slug)
        tr = await self._translation(lesson, language)
        count = await self._question_count(lesson.id, tr.language_code)
        progress = (await self._progress(user)).get(lesson.id)
        return LessonDetail(**self._summary(lesson, tr, count, progress, user),
                            body=tr.body, audio_text=tr.audio_text)

    async def quiz(self, slug: str, language: str) -> QuizOut:
        lesson = await self._get_lesson(slug)
        lang = language if await self._question_count(lesson.id, language) else "en"
        questions = (
            await self.db.execute(
                select(QuizQuestion).options(selectinload(QuizQuestion.options))
                .where(QuizQuestion.lesson_id == lesson.id, QuizQuestion.language_code == lang)
                .order_by(QuizQuestion.sort_order)
            )
        ).scalars().all()
        return QuizOut(
            lesson_slug=slug, language_code=lang, pass_mark=pass_mark(len(questions)),
            questions=[
                QuizQuestionOut(id=q.id, prompt=q.prompt,
                                options=[QuizOptionOut(id=o.id, text=o.text) for o in q.options])
                for q in questions
            ],
        )

    async def check(self, question_id: int, option_id: int) -> CheckAnswerOut | None:
        question = (
            await self.db.execute(
                select(QuizQuestion).options(selectinload(QuizQuestion.options))
                .where(QuizQuestion.id == question_id)
            )
        ).scalar_one_or_none()
        if question is None or option_id not in {o.id for o in question.options}:
            return None
        correct = next(o for o in question.options if o.is_correct)
        return CheckAnswerOut(correct=option_id == correct.id, correct_option_id=correct.id,
                              explanation=question.explanation)

    async def submit(self, slug: str, data: QuizSubmitIn, user: User | None) -> QuizSubmitOut:
        lesson = await self._get_lesson(slug)
        lang = data.language_code if await self._question_count(lesson.id, data.language_code) else "en"
        questions = (
            await self.db.execute(
                select(QuizQuestion).options(selectinload(QuizQuestion.options))
                .where(QuizQuestion.lesson_id == lesson.id, QuizQuestion.language_code == lang)
            )
        ).scalars().all()
        correct_by_q = {q.id: next(o.id for o in q.options if o.is_correct) for q in questions}
        answers = {a.question_id: a.option_id for a in data.answers if a.question_id in correct_by_q}
        results = [
            QuizResultItem(question_id=qid, correct=answers.get(qid) == cid, correct_option_id=cid)
            for qid, cid in correct_by_q.items()
        ]
        total = len(results)
        score = sum(r.correct for r in results)
        passed = total > 0 and score >= pass_mark(total)

        points = 0
        if user is not None and total > 0:
            now = datetime.now(UTC)
            self.db.add(QuizAttempt(user_id=user.id, lesson_id=lesson.id, language_code=lang,
                                    score=score, total=total))
            progress = await self.db.get(LessonProgress, (user.id, lesson.id))
            if progress is None:
                progress = LessonProgress(user_id=user.id, lesson_id=lesson.id)
                self.db.add(progress)
            progress.best_score = max(progress.best_score or 0, score)
            progress.last_viewed_at = now
            if passed and not progress.completed:
                progress.completed = True
                progress.completed_at = now
            if passed:
                # Award once per lesson: the unique constraint makes repeats a no-op.
                result = await self.db.execute(
                    insert(RewardLedgerEntry)
                    .values(user_id=user.id, points=settings.lesson_points, reason="lesson_completed",
                            reference_type="lesson", reference_id=lesson.slug)
                    .on_conflict_do_nothing(constraint="uq_reward_ledger_award_once")
                )
                points = settings.lesson_points if result.rowcount else 0
            await self.db.commit()

        return QuizSubmitOut(score=score, total=total, passed=passed, points_awarded=points,
                             stored=user is not None, results=results)


async def points_balance(db: AsyncSession, user: User) -> tuple[int, list[RewardLedgerEntry]]:
    balance = await db.scalar(
        select(func.coalesce(func.sum(RewardLedgerEntry.points), 0))
        .where(RewardLedgerEntry.user_id == user.id)
    )
    recent = (
        await db.execute(
            select(RewardLedgerEntry).where(RewardLedgerEntry.user_id == user.id)
            .order_by(RewardLedgerEntry.created_at.desc()).limit(20)
        )
    ).scalars().all()
    return int(balance or 0), list(recent)
