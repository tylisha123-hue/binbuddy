"""Import every model here so Alembic autogenerate and relationships can see them."""

from app.models.base import Base
from app.models.chat import ChatMessage, Conversation, KnowledgeChunk
from app.models.collector import CollectorEstimate, MaterialPrice, RewardLedgerEntry, RewardRule
from app.models.education import (
    Lesson,
    LessonProgress,
    LessonTranslation,
    QuizAttempt,
    QuizOption,
    QuizQuestion,
)
from app.models.location import City
from app.models.user import RefreshToken, User, UserPreference
from app.models.waste import RecognitionReport, RecognitionResult, WasteMaterial

__all__ = [
    "Base",
    "ChatMessage",
    "City",
    "CollectorEstimate",
    "Conversation",
    "KnowledgeChunk",
    "Lesson",
    "LessonProgress",
    "LessonTranslation",
    "MaterialPrice",
    "QuizAttempt",
    "QuizOption",
    "QuizQuestion",
    "RecognitionReport",
    "RecognitionResult",
    "RefreshToken",
    "RewardLedgerEntry",
    "RewardRule",
    "User",
    "UserPreference",
    "WasteMaterial",
]
