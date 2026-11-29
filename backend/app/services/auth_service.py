"""Registration, login, refresh-token rotation and logout."""

from datetime import UTC, datetime, timedelta

from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.security import (
    create_access_token,
    generate_refresh_token,
    hash_password,
    hash_token,
    verify_password,
)
from app.models import User
from app.models.enums import UserRole
from app.repositories.user_repository import RefreshTokenRepository, UserRepository
from app.schemas.auth import LoginRequest, RegisterRequest, TokenPair


class AuthError(Exception):
    def __init__(self, message: str, status_code: int = 401) -> None:
        super().__init__(message)
        self.message = message
        self.status_code = status_code


class AuthService:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db
        self.users = UserRepository(db)
        self.tokens = RefreshTokenRepository(db)

    async def _issue_tokens(self, user: User) -> TokenPair:
        refresh = generate_refresh_token()
        await self.tokens.add(
            user.id,
            hash_token(refresh),
            datetime.now(UTC) + timedelta(days=settings.refresh_token_expire_days),
        )
        return TokenPair(
            access_token=create_access_token(user.id, user.role.value),
            refresh_token=refresh,
            expires_in=settings.access_token_expire_minutes * 60,
        )

    async def register(self, data: RegisterRequest) -> TokenPair:
        if await self.users.get_by_email(data.email):
            raise AuthError("An account with this email already exists", 409)
        try:
            user = await self.users.create(
                email=data.email,
                password_hash=hash_password(data.password),
                display_name=data.display_name,
                role=UserRole(data.role),
                language_code=data.language_code,
            )
            pair = await self._issue_tokens(user)
            await self.db.commit()
        except IntegrityError as exc:  # race: same email registered concurrently
            await self.db.rollback()
            raise AuthError("An account with this email already exists", 409) from exc
        return pair

    async def login(self, data: LoginRequest) -> TokenPair:
        user = await self.users.get_by_email(data.email)
        # verify_password always runs (even for unknown emails) to avoid timing leaks.
        valid = verify_password(data.password, user.password_hash if user else None)
        if not user or not valid or not user.is_active:
            raise AuthError("Incorrect email or password")
        pair = await self._issue_tokens(user)
        await self.db.commit()
        return pair

    async def refresh(self, refresh_token: str) -> TokenPair:
        stored = await self.tokens.get_by_hash(hash_token(refresh_token))
        if stored is None:
            raise AuthError("Invalid refresh token")
        if stored.revoked_at is not None:
            # A revoked token being reused suggests theft: log the user out everywhere.
            await self.tokens.revoke_all_for_user(stored.user_id)
            await self.db.commit()
            raise AuthError("Refresh token has been revoked")
        if stored.expires_at <= datetime.now(UTC):
            raise AuthError("Refresh token has expired")

        user = await self.users.get_by_id(stored.user_id)
        if user is None or not user.is_active:
            raise AuthError("Account is not active")

        await self.tokens.revoke(stored)  # rotation: each refresh token works once
        pair = await self._issue_tokens(user)
        await self.db.commit()
        return pair

    async def logout(self, refresh_token: str) -> None:
        stored = await self.tokens.get_by_hash(hash_token(refresh_token))
        if stored and stored.revoked_at is None:
            await self.tokens.revoke(stored)
            await self.db.commit()
