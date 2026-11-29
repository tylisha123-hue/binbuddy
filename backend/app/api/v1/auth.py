from fastapi import APIRouter, HTTPException, Request, Response, status

from app.api.deps import DbSession
from app.core.config import settings
from app.core.rate_limit import limiter
from app.schemas.auth import LoginRequest, RefreshRequest, RegisterRequest, TokenPair
from app.services.auth_service import AuthError, AuthService

router = APIRouter(prefix="/auth", tags=["auth"])


def _http(exc: AuthError) -> HTTPException:
    return HTTPException(status_code=exc.status_code, detail=exc.message)


@router.post("/register", response_model=TokenPair, status_code=status.HTTP_201_CREATED)
@limiter.limit(settings.rate_limit_auth)
async def register(request: Request, data: RegisterRequest, db: DbSession) -> TokenPair:
    try:
        return await AuthService(db).register(data)
    except AuthError as exc:
        raise _http(exc) from exc


@router.post("/login", response_model=TokenPair)
@limiter.limit(settings.rate_limit_auth)
async def login(request: Request, data: LoginRequest, db: DbSession) -> TokenPair:
    try:
        return await AuthService(db).login(data)
    except AuthError as exc:
        raise _http(exc) from exc


@router.post("/refresh", response_model=TokenPair)
@limiter.limit(settings.rate_limit_auth)
async def refresh(request: Request, data: RefreshRequest, db: DbSession) -> TokenPair:
    try:
        return await AuthService(db).refresh(data.refresh_token)
    except AuthError as exc:
        raise _http(exc) from exc


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
async def logout(data: RefreshRequest, db: DbSession) -> Response:
    await AuthService(db).logout(data.refresh_token)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
