import pytest
from sqlalchemy import func, select

from app.core.database import SessionLocal
from app.knowledge.lessons import LESSONS
from app.models import QuizOption, QuizQuestion
from app.seed import seed
from app.services.learn_service import pass_mark

SLUG = "four-types-of-waste"


@pytest.fixture
async def lessons():
    await seed()


def auth(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


async def correct_answers(quiz: dict) -> list[dict]:
    async with SessionLocal() as s:
        out = []
        for q in quiz["questions"]:
            cid = (await s.execute(select(QuizOption.id).where(
                QuizOption.question_id == q["id"], QuizOption.is_correct.is_(True)))).scalar_one()
            out.append({"question_id": q["id"], "option_id": cid})
        return out


async def test_seed_is_idempotent_and_keeps_ids(lessons):
    async with SessionLocal() as s:
        ids_before = sorted((await s.execute(select(QuizQuestion.id))).scalars())
    await seed()
    async with SessionLocal() as s:
        ids_after = sorted((await s.execute(select(QuizQuestion.id))).scalars())
        assert ids_before == ids_after
        assert await s.scalar(select(func.count()).select_from(QuizQuestion)) == len(LESSONS) * 3 * 2


async def test_correct_answer_position_varies(lessons):
    async with SessionLocal() as s:
        positions = set()
        for q in (await s.execute(select(QuizQuestion))).scalars():
            opts = (await s.execute(select(QuizOption).where(QuizOption.question_id == q.id)
                                    .order_by(QuizOption.sort_order))).scalars().all()
            assert sum(o.is_correct for o in opts) == 1  # exactly one correct answer
            positions.add(next(i for i, o in enumerate(opts) if o.is_correct))
        assert positions == {0, 1, 2}


async def test_list_and_detail_in_both_languages(client, lessons):
    en = (await client.get("/api/v1/learn/lessons")).json()
    assert [lesson["slug"] for lesson in en][0] == SLUG and len(en) == 5
    assert en[0]["completed"] is None  # guest
    hi = (await client.get("/api/v1/learn/lessons", params={"language": "hi"})).json()
    assert hi[0]["title"] == "घर के कचरे के 4 प्रकार" and hi[0]["language_code"] == "hi"
    detail = (await client.get(f"/api/v1/learn/lessons/{SLUG}")).json()
    assert "Wet waste" in detail["body"] and detail["question_count"] == 3
    assert (await client.get("/api/v1/learn/lessons/nope")).status_code == 404
    assert (await client.get("/api/v1/learn/lessons", params={"language": "gu"})).status_code == 422


async def test_quiz_does_not_leak_answers_and_check_works(client, lessons):
    quiz = (await client.get(f"/api/v1/learn/lessons/{SLUG}/quiz")).json()
    assert quiz["pass_mark"] == 2 and len(quiz["questions"]) == 3
    assert "is_correct" not in str(quiz)
    q = quiz["questions"][0]
    correct_id = (await correct_answers({"questions": [q]}))[0]["option_id"]
    wrong = next(o["id"] for o in q["options"] if o["id"] != correct_id)
    r = (await client.post("/api/v1/learn/quiz/check",
                           json={"question_id": q["id"], "option_id": wrong})).json()
    assert r["correct"] is False and r["explanation"]
    assert (await client.post("/api/v1/learn/quiz/check",
                              json={"question_id": q["id"], "option_id": 999999})).status_code == 404


async def test_guest_submit_scored_not_stored(client, lessons):
    quiz = (await client.get(f"/api/v1/learn/lessons/{SLUG}/quiz")).json()
    r = (await client.post(f"/api/v1/learn/lessons/{SLUG}/quiz",
                           json={"answers": await correct_answers(quiz)})).json()
    assert (r["score"], r["total"], r["passed"], r["points_awarded"], r["stored"]) == (3, 3, True, 0, False)


async def test_logged_in_progress_and_points_once(client, registered, lessons):
    quiz = (await client.get(f"/api/v1/learn/lessons/{SLUG}/quiz", params={"language": "hi"})).json()
    answers = await correct_answers(quiz)

    # 1 of 3 correct: not passed, no points
    wrong_answers = [answers[0]] + [{"question_id": a["question_id"], "option_id": -1} for a in answers[1:]]
    r = (await client.post(f"/api/v1/learn/lessons/{SLUG}/quiz", headers=auth(registered),
                           json={"language_code": "hi", "answers": wrong_answers})).json()
    assert r["score"] == 1 and r["passed"] is False and r["points_awarded"] == 0

    r = (await client.post(f"/api/v1/learn/lessons/{SLUG}/quiz", headers=auth(registered),
                           json={"language_code": "hi", "answers": answers})).json()
    assert r["passed"] is True and r["points_awarded"] == 10

    again = (await client.post(f"/api/v1/learn/lessons/{SLUG}/quiz", headers=auth(registered),
                               json={"language_code": "hi", "answers": answers})).json()
    assert again["points_awarded"] == 0  # points only once per lesson

    points = (await client.get("/api/v1/users/me/points", headers=auth(registered))).json()
    assert points["balance"] == 10 and points["recent"][0]["reason"] == "lesson_completed"

    listing = (await client.get("/api/v1/learn/lessons", headers=auth(registered))).json()
    first = next(lesson for lesson in listing if lesson["slug"] == SLUG)
    assert first["completed"] is True and first["best_score"] == 3


def test_pass_mark():
    assert [pass_mark(n) for n in (1, 3, 4, 6)] == [1, 2, 3, 4]
