async def test_health(client):
    r = await client.get("/health")
    assert r.status_code == 200
    assert r.json()["database"] == "ok"


async def test_register_returns_tokens_and_creates_preferences(client, registered):
    assert registered["token_type"] == "bearer"
    me = await client.get("/api/v1/users/me",
                          headers={"Authorization": f"Bearer {registered['access_token']}"})
    assert me.status_code == 200
    body = me.json()
    assert body["email"] == "asha@example.com"  # normalised to lower case
    assert body["role"] == "user"
    assert body["preferences"]["language_code"] == "hi"


async def test_duplicate_email_rejected(client, registered):
    r = await client.post("/api/v1/auth/register", json={
        "email": "asha@example.com", "password": "another123", "display_name": "A2"})
    assert r.status_code == 409


async def test_cannot_self_register_as_admin(client):
    r = await client.post("/api/v1/auth/register", json={
        "email": "x@example.com", "password": "abc12345", "display_name": "X", "role": "admin"})
    assert r.status_code == 422


async def test_weak_password_and_unsupported_language_rejected(client):
    r = await client.post("/api/v1/auth/register", json={
        "email": "y@example.com", "password": "onlyletters", "display_name": "Y"})
    assert r.status_code == 422
    r = await client.post("/api/v1/auth/register", json={
        "email": "z@example.com", "password": "abc12345", "display_name": "Z",
        "language_code": "gu"})  # Gujarati not enabled in v1
    assert r.status_code == 422


async def test_login(client, registered):
    ok = await client.post("/api/v1/auth/login",
                           json={"email": "ASHA@example.com", "password": "recycle123"})
    assert ok.status_code == 200
    bad = await client.post("/api/v1/auth/login",
                            json={"email": "asha@example.com", "password": "wrong1234"})
    assert bad.status_code == 401
    unknown = await client.post("/api/v1/auth/login",
                                json={"email": "nobody@example.com", "password": "x1234567"})
    assert unknown.status_code == 401
    assert bad.json()["detail"] == unknown.json()["detail"]  # no account enumeration


async def test_protected_route_requires_valid_token(client):
    assert (await client.get("/api/v1/users/me")).status_code == 401
    r = await client.get("/api/v1/users/me", headers={"Authorization": "Bearer not-a-jwt"})
    assert r.status_code == 401


async def test_refresh_rotation_and_reuse_detection(client, registered):
    old = registered["refresh_token"]
    r1 = await client.post("/api/v1/auth/refresh", json={"refresh_token": old})
    assert r1.status_code == 200
    new = r1.json()["refresh_token"]
    assert new != old

    # Re-using the old (rotated) token is rejected and revokes every session.
    reuse = await client.post("/api/v1/auth/refresh", json={"refresh_token": old})
    assert reuse.status_code == 401
    after = await client.post("/api/v1/auth/refresh", json={"refresh_token": new})
    assert after.status_code == 401


async def test_logout_revokes_refresh_token(client, registered):
    rt = registered["refresh_token"]
    assert (await client.post("/api/v1/auth/logout", json={"refresh_token": rt})).status_code == 204
    assert (await client.post("/api/v1/auth/refresh", json={"refresh_token": rt})).status_code == 401
