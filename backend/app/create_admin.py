"""Create (or promote) an admin account from the command line.

Usage:  python -m app.create_admin admin@example.com "Admin Name"
The password is prompted for and never shown or stored in shell history.
"""

import asyncio
import getpass
import sys

from app.core.database import SessionLocal, engine
from app.core.security import hash_password
from app.models.enums import UserRole
from app.repositories.user_repository import UserRepository


async def main(email: str, name: str) -> None:
    password = getpass.getpass("Admin password (min 12 chars): ")
    if len(password) < 12:
        sys.exit("Password too short.")
    async with SessionLocal() as db:
        repo = UserRepository(db)
        user = await repo.get_by_email(email.lower())
        if user:
            user.role = UserRole.ADMIN
            user.password_hash = hash_password(password)
            print(f"Promoted existing user {email} to admin.")
        else:
            await repo.create(email=email.lower(), password_hash=hash_password(password),
                              display_name=name, role=UserRole.ADMIN, language_code="en")
            print(f"Created admin {email}.")
        await db.commit()
    await engine.dispose()


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit('Usage: python -m app.create_admin <email> "<display name>"')
    asyncio.run(main(sys.argv[1], sys.argv[2]))
