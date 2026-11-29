from fastapi import APIRouter, HTTPException, Response, status

from app.api.deps import CurrentUser, DbSession
from app.models import City, UserPreference
from app.repositories.user_repository import UserRepository
from app.schemas.learn import PointsEntry, PointsOut
from app.schemas.user import PreferencesOut, PreferencesUpdate, UserOut, UserUpdate
from app.services.learn_service import points_balance

router = APIRouter(prefix="/users", tags=["users"])


@router.get("/me", response_model=UserOut)
async def read_me(user: CurrentUser) -> UserOut:
    return UserOut.model_validate(user)


@router.patch("/me", response_model=UserOut)
async def update_me(data: UserUpdate, user: CurrentUser, db: DbSession) -> UserOut:
    if data.display_name is not None:
        user.display_name = data.display_name.strip()
    await db.commit()
    await db.refresh(user)
    return UserOut.model_validate(user)


@router.patch("/me/preferences", response_model=PreferencesOut)
async def update_preferences(
    data: PreferencesUpdate, user: CurrentUser, db: DbSession
) -> PreferencesOut:
    prefs = user.preferences
    if prefs is None:
        prefs = UserPreference(user_id=user.id)
        db.add(prefs)

    changes = data.model_dump(exclude_unset=True)
    if changes.get("city_id") is not None and await db.get(City, changes["city_id"]) is None:
        raise HTTPException(status_code=422, detail="Unknown city_id")
    for field, value in changes.items():
        setattr(prefs, field, value)

    await db.commit()
    await db.refresh(prefs)
    return PreferencesOut.model_validate(prefs)


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
async def delete_me(user: CurrentUser, db: DbSession) -> Response:
    """Permanently deletes the account and all personal data (cascades)."""
    await UserRepository(db).delete(user)
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/me/points", response_model=PointsOut)
async def my_points(user: CurrentUser, db: DbSession) -> PointsOut:
    """Points balance (learning rewards). Points are not money."""
    balance, recent = await points_balance(db, user)
    return PointsOut(
        balance=balance,
        recent=[PointsEntry(points=e.points, reason=e.reason, reference_id=e.reference_id,
                            created_at=e.created_at) for e in recent],
    )
