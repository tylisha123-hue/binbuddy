import uuid

from pgvector.sqlalchemy import Vector
from sqlalchemy import (
    BigInteger,
    Boolean,
    CheckConstraint,
    ForeignKey,
    Identity,
    Index,
    String,
    Text,
    UniqueConstraint,
    Uuid,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.config import settings
from app.models.base import Base, CreatedAtMixin, TimestampMixin, str_enum
from app.models.enums import ConversationChannel, KnowledgeScope, MessageRole


class Conversation(TimestampMixin, Base):
    __tablename__ = "conversations"
    __table_args__ = (Index("ix_conversations_user_updated", "user_id", "updated_at"),)

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    title: Mapped[str] = mapped_column(String(200), default="New conversation", nullable=False)
    language_code: Mapped[str] = mapped_column(String(8), nullable=False)
    channel: Mapped[ConversationChannel] = mapped_column(
        str_enum(ConversationChannel, "conversation_channel"),
        default=ConversationChannel.TEXT,
        nullable=False,
    )

    messages: Mapped[list["ChatMessage"]] = relationship(
        back_populates="conversation",
        cascade="all, delete-orphan",
        order_by="ChatMessage.id",
    )


class ChatMessage(CreatedAtMixin, Base):
    __tablename__ = "chat_messages"
    __table_args__ = (Index("ix_chat_messages_conversation", "conversation_id", "id"),)

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    conversation_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("conversations.id", ondelete="CASCADE"), nullable=False
    )
    role: Mapped[MessageRole] = mapped_column(str_enum(MessageRole, "message_role"), nullable=False)
    content: Mapped[str] = mapped_column(Text, nullable=False)
    # For user messages: did the domain guard accept the question? (audit of restriction)
    in_domain: Mapped[bool | None] = mapped_column(Boolean)
    # Knowledge-base chunks used for the answer: [{"id": 1, "title": "...", "scope": "general"}]
    sources: Mapped[list] = mapped_column(JSONB, default=list, nullable=False)

    conversation: Mapped[Conversation] = relationship(back_populates="messages")


class KnowledgeChunk(TimestampMixin, Base):
    """Curated waste-management knowledge used to ground the chatbot (RAG)."""

    __tablename__ = "knowledge_chunks"
    __table_args__ = (
        CheckConstraint(
            "(scope = 'general' AND city_id IS NULL) OR (scope = 'municipal' AND city_id IS NOT NULL)",
            name="scope_matches_city",
        ),
        UniqueConstraint("title", "language_code", name="uq_knowledge_chunks_title_language"),
        Index(
            "ix_knowledge_chunks_embedding",
            "embedding",
            postgresql_using="hnsw",
            postgresql_with={"m": 16, "ef_construction": 64},
            postgresql_ops={"embedding": "vector_cosine_ops"},
        ),
    )

    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str] = mapped_column(String(200), nullable=False)
    content: Mapped[str] = mapped_column(Text, nullable=False)
    language_code: Mapped[str] = mapped_column(String(8), nullable=False, index=True)
    scope: Mapped[KnowledgeScope] = mapped_column(
        str_enum(KnowledgeScope, "knowledge_scope"), nullable=False
    )
    city_id: Mapped[int | None] = mapped_column(ForeignKey("cities.id", ondelete="CASCADE"))
    source_name: Mapped[str | None] = mapped_column(String(200))
    source_url: Mapped[str | None] = mapped_column(String(500))
    embedding: Mapped[list[float] | None] = mapped_column(Vector(settings.embedding_dimensions))
    # Which model produced `embedding`; search only compares vectors from the same model.
    embedding_model: Mapped[str | None] = mapped_column(String(100), index=True)
