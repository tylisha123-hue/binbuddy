"""Vector search over the curated knowledge base (pgvector, cosine distance)."""

from dataclasses import dataclass

from sqlalchemy import and_, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.models import City, KnowledgeChunk
from app.models.enums import KnowledgeScope
from app.services.ai.base import LLMProvider


@dataclass(frozen=True)
class RetrievedChunk:
    id: int
    title: str
    content: str
    scope: str
    city_name: str | None
    source_name: str | None
    source_url: str | None
    distance: float


class KnowledgeService:
    def __init__(self, db: AsyncSession, provider: LLMProvider) -> None:
        self.db = db
        self.provider = provider

    async def search(self, query: str, *, city_id: int | None, k: int | None = None) -> list[RetrievedChunk]:
        [vector] = await self.provider.embed([query], task="query")
        distance = KnowledgeChunk.embedding.cosine_distance(vector).label("distance")

        scope_filter = KnowledgeChunk.scope == KnowledgeScope.GENERAL
        if city_id is not None:
            # Municipal rules only for the user's own city.
            scope_filter = or_(
                scope_filter,
                and_(KnowledgeChunk.scope == KnowledgeScope.MUNICIPAL, KnowledgeChunk.city_id == city_id),
            )

        stmt = (
            select(KnowledgeChunk, City.name, distance)
            .outerjoin(City, City.id == KnowledgeChunk.city_id)
            .where(
                KnowledgeChunk.embedding.is_not(None),
                KnowledgeChunk.embedding_model == self.provider.embedding_model_id,
                scope_filter,
            )
            .order_by(distance)
            .limit(k or settings.rag_top_k)
        )
        rows = (await self.db.execute(stmt)).all()
        cutoff = settings.rag_max_distance or self.provider.max_relevant_distance
        return [
            RetrievedChunk(
                id=chunk.id,
                title=chunk.title,
                content=chunk.content,
                scope=chunk.scope.value,
                city_name=city_name,
                source_name=chunk.source_name,
                source_url=chunk.source_url,
                distance=float(dist),
            )
            for chunk, city_name, dist in rows
            if float(dist) <= cutoff
        ]
