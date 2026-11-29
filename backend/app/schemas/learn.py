from datetime import datetime

from pydantic import BaseModel, Field


class LessonSummary(BaseModel):
    slug: str
    topic: str
    icon: str | None
    title: str
    summary: str | None
    sort_order: int
    question_count: int
    language_code: str  # language actually returned (falls back to English if missing)
    completed: bool | None = None  # None for guests (progress kept on the device)
    best_score: int | None = None


class LessonDetail(LessonSummary):
    body: str
    audio_text: str | None


class QuizOptionOut(BaseModel):
    id: int
    text: str


class QuizQuestionOut(BaseModel):
    id: int
    prompt: str
    options: list[QuizOptionOut]  # correctness is NOT sent to the app


class QuizOut(BaseModel):
    lesson_slug: str
    language_code: str
    pass_mark: int
    questions: list[QuizQuestionOut]


class CheckAnswerIn(BaseModel):
    question_id: int
    option_id: int


class CheckAnswerOut(BaseModel):
    correct: bool
    correct_option_id: int
    explanation: str | None


class QuizAnswer(BaseModel):
    question_id: int
    option_id: int


class QuizSubmitIn(BaseModel):
    language_code: str = "en"
    answers: list[QuizAnswer] = Field(min_length=1, max_length=50)


class QuizResultItem(BaseModel):
    question_id: int
    correct: bool
    correct_option_id: int


class QuizSubmitOut(BaseModel):
    score: int
    total: int
    passed: bool
    points_awarded: int
    stored: bool
    results: list[QuizResultItem]


class PointsEntry(BaseModel):
    points: int
    reason: str
    reference_id: str | None
    created_at: datetime


class PointsOut(BaseModel):
    balance: int
    recent: list[PointsEntry]
