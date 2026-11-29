import uuid

from fastapi import APIRouter, HTTPException, Request, Response, status
from sqlalchemy import select
from sqlalchemy.orm import selectinload

from app.api.deps import CurrentUser, DbSession, OptionalUser
from app.core.config import settings
from app.core.rate_limit import limiter
from app.models import Conversation
from app.schemas.chat import ChatRequest, ChatResponse, ConversationDetail, ConversationSummary
from app.services.ai.base import AIConfigError, AIProviderError
from app.services.ai.factory import get_llm_provider
from app.services.chat_service import ChatService, ConversationNotFound, _message_out

router = APIRouter(prefix="/chat", tags=["chat"])


@router.post("/messages", response_model=ChatResponse)
@limiter.limit(settings.rate_limit_chat)
async def send_message(request: Request, data: ChatRequest, db: DbSession,
                       user: OptionalUser) -> ChatResponse:
    """Ask BinBuddy AI. Works for guests (not stored) and logged-in users (stored)."""
    try:
        provider = get_llm_provider()
        return await ChatService(db, provider).handle(data, user)
    except ConversationNotFound as exc:
        raise HTTPException(status_code=404, detail="Conversation not found") from exc
    except AIConfigError as exc:
        raise HTTPException(status_code=503, detail="The AI service is not configured") from exc
    except AIProviderError as exc:
        raise HTTPException(
            status_code=502, detail="The AI service is unavailable. Please try again."
        ) from exc


@router.get("/conversations", response_model=list[ConversationSummary])
async def list_conversations(user: CurrentUser, db: DbSession) -> list[ConversationSummary]:
    rows = (
        await db.execute(
            select(Conversation)
            .where(Conversation.user_id == user.id)
            .order_by(Conversation.updated_at.desc())
            .limit(100)
        )
    ).scalars()
    return [ConversationSummary.model_validate(c) for c in rows]


async def _owned_conversation(db, user, conversation_id: uuid.UUID) -> Conversation:
    conv = (
        await db.execute(
            select(Conversation)
            .options(selectinload(Conversation.messages))
            .where(Conversation.id == conversation_id, Conversation.user_id == user.id)
        )
    ).scalar_one_or_none()
    if conv is None:  # also hides other users' conversations
        raise HTTPException(status_code=404, detail="Conversation not found")
    return conv


@router.get("/conversations/{conversation_id}", response_model=ConversationDetail)
async def get_conversation(conversation_id: uuid.UUID, user: CurrentUser,
                           db: DbSession) -> ConversationDetail:
    conv = await _owned_conversation(db, user, conversation_id)
    return ConversationDetail(
        id=conv.id, title=conv.title, language_code=conv.language_code,
        created_at=conv.created_at, updated_at=conv.updated_at,
        messages=[_message_out(m) for m in conv.messages],
    )


@router.delete("/conversations/{conversation_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_conversation(conversation_id: uuid.UUID, user: CurrentUser, db: DbSession) -> Response:
    conv = await _owned_conversation(db, user, conversation_id)
    await db.delete(conv)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
