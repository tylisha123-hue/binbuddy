"""Shared FastAPI dependencies: DB session and current user (required or optional)."""

import uuid
from typing import Annotated

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import TokenError, decode_access_token
from app.models import User
from app.models.enums import UserRole

DbSession = Annotated[AsyncSession, Depends(get_db)]

_bearer = HTTPBearer(auto_error=False)
Credentials = Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)]


def _unauthorized(detail: str = "Not authenticated") -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail=detail,
        headers={"WWW-Authenticate": "Bearer"},
    )


async def _user_from_credentials(db: AsyncSession, creds: HTTPAuthorizationCredentials) -> User:
    try:
        payload = decode_access_token(creds.credentials)
        user_id = uuid.UUID(payload["sub"])
    except (TokenError, ValueError) as exc:
        raise _unauthorized("Invalid or expired token") from exc
    user = await db.get(User, user_id)
    if user is None or not user.is_active:
        raise _unauthorized("Account not found or inactive")
    return user


async def get_current_user(db: DbSession, creds: Credentials) -> User:
    if creds is None:
        raise _unauthorized()
    return await _user_from_credentials(db, creds)


async def get_optional_user(db: DbSession, creds: Credentials) -> User | None:
    """Guest mode: returns None when no token is sent, but rejects a bad token."""
    if creds is None:
        return None
    return await _user_from_credentials(db, creds)


CurrentUser = Annotated[User, Depends(get_current_user)]
OptionalUser = Annotated[User | None, Depends(get_optional_user)]


def require_roles(*roles: UserRole):
    async def checker(user: CurrentUser) -> User:
        if user.role not in roles:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not allowed")
        return user

    return checker
