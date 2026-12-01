# BinBuddy – AI Waste Management Assistant

**Presentation link:** https://drive.google.com/file/d/1MaR8SjBk791MdYt3K1fyq1vToBRFljmR/view?usp=sharing

Flutter (Android) + FastAPI + PostgreSQL/pgvector + Docker.
Waste is classified into India's four source-segregation streams under the
Solid Waste Management Rules, 2026: **wet, dry, sanitary, special care**
(plus a "needs separation" flag for mixed items).

**Current status: all features implemented (Phases 1–7).** Backend fully tested here; the Flutter app passes
static checks but is compiled for the first time on the developer's PC.

| Feature | Status |
|---|---|
| Accounts (optional): register (user/collector), login, auto token refresh, logout, delete account, profile with points | Backend tested; app written + tests |
| Ask BinBuddy chat (topic-restricted, knowledge base, sources General/Local, history when logged in) | Backend tested; app written + tests |
| Talk to BinBuddy voice (device speech recognition + voices, replay/stop, read-aloud) | App written + tests (fake mic/voice) |
| Scan Waste: photo/gallery → object, material, 4 streams, confidence, explanation, disposal, recyclability, separation; asks a question when unsure; report wrong result; photo never stored, EXIF/GPS removed | Backend tested (real images); app written + tests |
| Collector Support: city + material + kg + condition → transparent price breakdown, estimated points (not credited, no payment promised); admin price management API | Backend tested; app written + tests |
| Learn: 5 lessons + quizzes (EN/HI), instant feedback, progress, points once per lesson | Backend tested; app written + tests |
| Sample mode (no AI key): chat shows knowledge-base text; scanner asks what the item is made of. Always labelled "Sample mode" | Tested |

**Backend tests: 61 passing.** Real Gemini calls are tested only against a simulated API until a key is configured.

---|---|
| Phase 3B app: "Talk to BinBuddy" (big mic button, live transcript, spoken answer, stop/replay, type instead, conversation shown as text), 🔊 read-aloud on chat answers, speaking speed in Settings. Uses the phone's own speech recognition and voices (free) | Written with 8 new tests using fake mic/voice; **not yet compiled**. Hindi voice depends on what the phone/browser has installed; the app says so when missing |
| Phase 3A backend: chatbot with topic restriction, curated knowledge base (18 entries, pgvector search), guest chat (not stored) + logged-in history, Gemini provider | 31 backend tests passing (Gemini tested against a simulated API; **not yet called with a real key**) |
| Phase 3A app: "Ask BinBuddy" chat screen (suggestions, sources tag General/Local, sample-mode banner, errors + retry, clear) | Written with 4 widget tests; **not yet compiled** |
| Phase 2: splash, language choice, 3-page intro, home (5 features + 4 waste types), bottom nav (Home/Learn/Settings), settings (language, text size, intro again, system check) | Written with 6 widget tests; **not yet compiled**. Chat/voice/scan/collector/learn open honest "coming in phase N" screens |
| Database schema (20 tables) + Alembic migration | Done, tested (up/down/drift) on PostgreSQL 16 + pgvector |
| Auth: register, login, refresh rotation, logout, delete account | Done, 14 automated tests passing |
| Rate limiting, Argon2 hashing, JWT | Done, tested |
| Seed data (12 cities, 22 materials, 8 **sample** prices) | Done. Prices are invented placeholders, `is_verified=false` |
| Docker Compose | Config validated; **not yet run on a Docker daemon** |
| Flutter system-check app (EN/HI) | Written; **not yet compiled**, first run is on your machine |
| AI (chat, voice, vision) | Not started. Phases 3–4 |

---

## 1. Ubuntu prerequisites (one time)

```bash
sudo apt update
sudo apt install -y curl git unzip xz-utils zip libglu1-mesa \
    openjdk-17-jdk android-sdk-platform-tools-common python3.12 python3.12-venv
```

* `openjdk-17-jdk`: Java, needed by the Android build (Gradle). If `flutter doctor`
  later asks for a different JDK version, install that one instead.
* `android-sdk-platform-tools-common`: udev rules so Ubuntu lets `adb` talk to your phone.

**Docker Engine** (official repository, not the snap):
```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER      # run docker without sudo
# log out and back in, then:
docker run hello-world
docker compose version
```

## 2. Flutter SDK + Android SDK without Android Studio

```bash
# Flutter: download the latest *stable* Linux archive from
# https://docs.flutter.dev/install/archive  then:
mkdir -p ~/development && tar -xf ~/Downloads/flutter_linux_*-stable.tar.xz -C ~/development

# Android command-line tools: download "Command line tools only" (Linux) from
# https://developer.android.com/studio#command-line-tools-only  then:
mkdir -p ~/Android/Sdk/cmdline-tools
unzip ~/Downloads/commandlinetools-linux-*.zip -d ~/Android/Sdk/cmdline-tools
mv ~/Android/Sdk/cmdline-tools/cmdline-tools ~/Android/Sdk/cmdline-tools/latest
```

Add to the end of `~/.bashrc`, then run `source ~/.bashrc`:
```bash
export ANDROID_HOME=$HOME/Android/Sdk
export PATH=$HOME/development/flutter/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH
```

Install the SDK packages and accept licences:
```bash
flutter doctor -v        # note the "Android SDK version" / build-tools it asks for
sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0"   # use the versions doctor reports
flutter config --android-sdk $ANDROID_HOME
flutter doctor --android-licenses
flutter doctor           # Android toolchain ✓, VS Code ✓. "Android Studio not installed" is fine.
```

## 3. VS Code extensions

Dart, Flutter, Python, Pylance, Ruff, Container Tools (Docker), SQLTools +
SQLTools PostgreSQL Driver, YAML, DotENV, Error Lens, Thunder Client.

```bash
code --install-extension Dart-Code.flutter --install-extension ms-python.python \
     --install-extension charliermarsh.ruff --install-extension ms-azuretools.vscode-containers \
     --install-extension mtxr.sqltools --install-extension mtxr.sqltools-driver-pg \
     --install-extension redhat.vscode-yaml --install-extension mikestead.dotenv \
     --install-extension usernamehw.errorlens --install-extension rangav.vscode-thunder-client
```
(The Flutter extension installs the Dart extension automatically.)

## 4. Phone setup (USB debugging)

1. Phone **Settings → About phone** → tap **Build number** 7 times.
2. **Settings → Developer options** → enable **USB debugging**.
3. Connect by USB, unlock the phone, accept **"Allow USB debugging?"**.
4. Check: `adb devices` should list the phone as `device`.
   If it shows `no permissions`: `sudo usermod -aG plugdev $USER`, log out/in, reconnect.
5. `flutter devices` should list it too.

## 5. Run the backend

```bash
cd binbuddy
cp .env.example .env
python3 -c "import secrets; print(secrets.token_urlsafe(48))"   # paste into JWT_SECRET_KEY
# also set POSTGRES_PASSWORD (letters/numbers only) and update it inside DATABASE_URL

docker build --network=host -t binbuddy-api ./backend   # build the API image (uses the PC's network; avoids DNS problems)
docker compose up -d                  # starts Postgres + API, runs migrations
docker compose logs -f api            # wait for "Application startup complete", Ctrl+C to leave
docker compose exec api python -m app.seed      # cities, materials, sample prices, lessons + quizzes
docker compose exec api python -m app.seed_knowledge   # load the chatbot knowledge base
docker compose exec api python -m app.create_admin you@example.com "Your Name"   # optional
```

Check: open http://localhost:8000/health → `{"status":"ok","database":"ok",...}`
and http://localhost:8000/docs for the interactive API (try **auth/register**, then click
**Authorize**, paste the `access_token`, and call **users/me**).

Useful commands:
```bash
docker compose ps                     # what's running
docker compose down                   # stop (data is kept in the pgdata volume)
docker compose down -v                # stop AND delete the database (careful)
docker compose exec db psql -U binbuddy -d binbuddy    # SQL shell, \dt lists tables
```
If port 5432 is already used by a local PostgreSQL, set `POSTGRES_PORT=5433` in `.env`.

### Turning on real AI (Gemini)

Without a key the chatbot runs in **sample mode** (`LLM_PROVIDER=mock`): it finds the matching
knowledge entry and shows it, clearly labelled "Sample mode", and refuses off-topic questions
with a simple keyword check.

1. Create a key at Google AI Studio (https://aistudio.google.com/apikey).
   Note: on the free tier Google may use your prompts to improve its products.
2. In `.env`: `LLM_PROVIDER=gemini` and `GEMINI_API_KEY=<your key>`
   (optionally `GEMINI_MODEL=gemini-3.8-flash` for better answers at a higher price).
3. Apply and re-embed the knowledge base with the Gemini embedding model:
   ```bash
   docker compose up -d
   docker compose exec api python -m app.seed_knowledge
   ```
4. Test at http://localhost:8000/docs → **chat → POST /api/v1/chat/messages** with
   `{"message": "Where should I throw old batteries?"}` and an off-topic one
   like `{"message": "Tell me a joke about cricket"}` (should be politely refused).

## 6. Run the backend tests (outside Docker)

```bash
docker compose exec db psql -U binbuddy -d binbuddy -c "CREATE DATABASE binbuddy_test;"
cd backend
python3.12 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
set -a; source ../.env; set +a        # loads DATABASE_URL / TEST_DATABASE_URL / JWT key
pytest -v                             # expected: 61 passed
```

## 7. Run the Flutter app on your phone

```bash
cd frontend
chmod +x setup.sh && ./setup.sh       # run once, AND again after each project update (adds new packages/permissions)
adb reverse tcp:8000 tcp:8000         # phone's localhost:8000 → your laptop's backend (repeat after reconnecting USB)
flutter run                           # or press F5 in VS Code
flutter test                          # widget tests
```
Expected on first launch: green splash → **Choose your language** → 3 intro pages →
**Home** with 5 large feature cards and the 4 waste types. On later launches the app goes
straight to Home. Check the backend connection in **Settings → System check (for developers)**:
it should show **Server: Connected** and **Database: Connected**.
To see the first-run flow again: **Settings → Show introduction again**.

Using Wi-Fi instead of USB: change the api port in `docker-compose.yml` to `"8000:8000"`,
then `flutter run --dart-define=API_BASE_URL=http://<laptop-ip>:8000`.

## Project structure

```
binbuddy/
├── docker-compose.yml   .env.example   .gitignore   README.md
├── backend/
│   ├── Dockerfile  docker-entrypoint.sh  requirements*.txt  alembic.ini  pytest.ini
│   ├── alembic/versions/0001_initial_schema.py
│   ├── app/
│   │   ├── main.py  seed.py  create_admin.py
│   │   ├── core/          config, database, security (JWT/Argon2), rate_limit
│   │   ├── models/        users, chat, waste, collector, education, location
│   │   ├── schemas/       Pydantic request/response models
│   │   ├── repositories/  database access
│   │   ├── services/      business logic (auth now; AI, pricing later)
│   │   └── api/           deps.py + v1 routers (auth, users, meta)
│   └── tests/
└── frontend/
    ├── setup.sh  l10n.yaml
    ├── android/app/src/debug/AndroidManifest.xml
    ├── lib/ (main, app, config, core, models, services, providers, routing, features, l10n)
    └── test/
```

## API (Phase 1)

| Method | Path | Auth |
|---|---|---|
| GET | `/health` | public |
| GET | `/api/v1/meta/config` | public: languages, waste streams, guest features |
| GET | `/api/v1/meta/cities` | public |
| POST | `/api/v1/auth/register` `/login` `/refresh` `/logout` | public (rate limited) |
| GET/PATCH/DELETE | `/api/v1/users/me` | Bearer token |
| PATCH | `/api/v1/users/me/preferences` | Bearer token |
| POST | `/api/v1/chat/messages` | optional: guests send `history`, nothing stored; with token, stored (rate limited) |
| GET/DELETE | `/api/v1/chat/conversations`, `/api/v1/chat/conversations/{id}` | Bearer token (own conversations only) |
| POST | `/api/v1/scan` (multipart: image, language_code, hint) | optional; rate limited; photo not stored |
| GET / POST | `/api/v1/scan/history`, `/api/v1/scan/{id}/report` | history: token; report: owner or guest result |
| GET / POST | `/api/v1/collector/materials`, `/api/v1/collector/estimate`, `/api/v1/collector/estimates` | public; history needs token |
| GET / POST | `/api/v1/learn/lessons`, `/lessons/{slug}`, `/lessons/{slug}/quiz`, `/learn/quiz/check` | public; quiz results stored for logged-in users |
| GET | `/api/v1/users/me/points` | Bearer token |
| GET / POST / PATCH | `/api/v1/admin/prices` | **admin only** (create with `python -m app.create_admin`) |

## Notes

* **Prices:** all seeded prices are invented sample values labelled
  `SAMPLE DATA - not a market rate`. The database refuses `is_verified=true` without a `source`.
* **Rewards are points only.** No money is promised or paid.
* **Hindi strings** were written by the developer assistant and should be reviewed by a
  native speaker before release.
