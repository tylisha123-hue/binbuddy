"""Enumerations shared by models and schemas."""

import enum


class UserRole(str, enum.Enum):
    USER = "user"
    COLLECTOR = "collector"
    ADMIN = "admin"


class WasteStream(str, enum.Enum):
    """The four source-segregation streams of India's Solid Waste Management Rules, 2026."""

    WET = "wet"
    DRY = "dry"
    SANITARY = "sanitary"
    SPECIAL_CARE = "special_care"


class Recyclability(str, enum.Enum):
    """Dry does not automatically mean recyclable."""

    YES = "yes"
    CONDITIONAL = "conditional"  # e.g. only if clean / only where facilities exist
    NO = "no"


class ConversationChannel(str, enum.Enum):
    TEXT = "text"
    VOICE = "voice"


class MessageRole(str, enum.Enum):
    USER = "user"
    ASSISTANT = "assistant"


class KnowledgeScope(str, enum.Enum):
    GENERAL = "general"  # general recycling guidance
    MUNICIPAL = "municipal"  # a specific city's rule


class RecognitionStatus(str, enum.Enum):
    OK = "ok"
    NEEDS_CLARIFICATION = "needs_clarification"


class QualityGrade(str, enum.Enum):
    """Condition of collected material, affects price."""

    CLEAN = "clean"
    AVERAGE = "average"
    POOR = "poor"
