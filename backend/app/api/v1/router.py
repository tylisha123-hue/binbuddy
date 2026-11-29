from fastapi import APIRouter

from app.api.v1 import admin, auth, chat, collector, learn, meta, scan, users

api_router = APIRouter()
api_router.include_router(auth.router)
api_router.include_router(chat.router)
api_router.include_router(scan.router)
api_router.include_router(collector.router)
api_router.include_router(learn.router)
api_router.include_router(admin.router)
api_router.include_router(users.router)
api_router.include_router(meta.router)
