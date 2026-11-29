"""Load the curated knowledge base and compute embeddings with the CURRENT provider.

Run:  python -m app.seed_knowledge
Run again after changing LLM_PROVIDER (e.g. mock -> gemini): entries whose embeddings
came from a different model are re-embedded automatically. Use --force to re-embed all.
"""

import asyncio
import sys

from sqlalchemy import select

from app.core.database import SessionLocal, engine
from app.knowledge.content import KNOWLEDGE
from app.models import KnowledgeChunk
from app.models.enums import KnowledgeScope
from app.services.ai.factory import get_llm_provider


async def seed_knowledge(force: bool = False) -> tuple[int, int]:
    provider = get_llm_provider()
    async with SessionLocal() as db:
        existing = {
            c.title: c
            for c in (
                await db.execute(select(KnowledgeChunk).where(KnowledgeChunk.language_code == "en"))
            ).scalars()
        }
        to_embed: list[KnowledgeChunk] = []
        for item in KNOWLEDGE:
            chunk = existing.get(item["title"])
            if chunk is None:
                chunk = KnowledgeChunk(title=item["title"], language_code="en",
                                       scope=KnowledgeScope.GENERAL)
                db.add(chunk)
            changed = chunk.content != item["content"]
            chunk.content = item["content"]
            chunk.source_name = item.get("source_name")
            chunk.source_url = item.get("source_url")
            if force or changed or chunk.embedding_model != provider.embedding_model_id:
                to_embed.append(chunk)

        if to_embed:
            vectors = await provider.embed(
                [f"{c.title}\n{c.content}" for c in to_embed], task="document"
            )
            for chunk, vector in zip(to_embed, vectors, strict=True):
                chunk.embedding = vector
                chunk.embedding_model = provider.embedding_model_id
        await db.commit()
    return len(KNOWLEDGE), len(to_embed)


async def _main() -> None:
    total, embedded = await seed_knowledge(force="--force" in sys.argv)
    await engine.dispose()
    print(f"Knowledge base: {total} entries, {embedded} (re)embedded "
          f"with provider '{get_llm_provider().name}'.")


if __name__ == "__main__":
    asyncio.run(_main())
