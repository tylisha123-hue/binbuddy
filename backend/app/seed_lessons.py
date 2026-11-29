"""Load Education Hub lessons and quizzes (idempotent). Called by `python -m app.seed`."""

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.knowledge.lessons import LESSONS
from app.models import Lesson, LessonTranslation, QuizOption, QuizQuestion


def _ordered_options(options: list[str], correct: int, q_index: int) -> list[tuple[str, bool]]:
    """Rotate options so the correct answer is not always in the same position."""
    items = [(text, i == correct) for i, text in enumerate(options)]
    shift = q_index % len(items)
    return items[shift:] + items[:shift] if shift else items


async def seed_lessons(db: AsyncSession) -> int:
    existing = {
        lesson.slug: lesson
        for lesson in (
            await db.execute(select(Lesson).options(selectinload(Lesson.translations)))
        ).scalars()
    }
    for order, item in enumerate(LESSONS, start=1):
        lesson = existing.get(item["slug"])
        if lesson is None:
            lesson = Lesson(slug=item["slug"], translations=[])
            db.add(lesson)
        lesson.topic = item["topic"]
        lesson.illustration_key = item["icon"]
        lesson.sort_order = order
        lesson.is_published = True
        await db.flush()

        for lang in ("en", "hi"):
            content = item[lang]
            body = "\n\n".join(content["body"])
            tr = next((t for t in lesson.translations if t.language_code == lang), None)
            if tr is None:
                tr = LessonTranslation(lesson_id=lesson.id, language_code=lang,
                                       title="", body="")
                db.add(tr)
            tr.title = content["title"]
            tr.summary = content["summary"]
            tr.body = body
            tr.audio_text = f"{content['title']}. " + " ".join(content["body"])

            wanted = [
                (prompt, explanation, _ordered_options(options, correct, qi))
                for qi, (prompt, options, correct, explanation) in enumerate(content["quiz"])
            ]
            current = (
                await db.execute(
                    select(QuizQuestion)
                    .options(selectinload(QuizQuestion.options))
                    .where(QuizQuestion.lesson_id == lesson.id, QuizQuestion.language_code == lang)
                    .order_by(QuizQuestion.sort_order)
                )
            ).scalars().all()
            same = len(current) == len(wanted) and all(
                q.prompt == p and q.explanation == e
                and [(o.text, o.is_correct) for o in q.options] == opts
                for q, (p, e, opts) in zip(current, wanted, strict=False)
            )
            if same:
                continue  # keep ids stable when nothing changed
            await db.execute(
                delete(QuizQuestion).where(QuizQuestion.lesson_id == lesson.id,
                                           QuizQuestion.language_code == lang)
            )
            for qi, (prompt, explanation, opts) in enumerate(wanted):
                db.add(QuizQuestion(
                    lesson_id=lesson.id, language_code=lang, prompt=prompt, explanation=explanation,
                    sort_order=qi,
                    options=[QuizOption(text=t, is_correct=c, sort_order=oi)
                             for oi, (t, c) in enumerate(opts)],
                ))
    await db.flush()
    return len(LESSONS)
