# GlitchTip (local test + test template)

Self-hosted GlitchTip 7.0.0 with PostgreSQL 19.0 and Valkey 9.2.1 via Docker Compose, plus a
containerized test suite. Based on the upstream install guide:
https://glitchtip.com/documentation/install#docker-compose

## Run
```bash
docker compose up -d                 # postgres, valkey, web
docker compose ps                    # wait for "healthy"
docker compose logs -f web
```
- UI: http://localhost:8000 (port set by `GLITCHTIP_PORT`)
- Admin: http://localhost:8000/admin/ (`ENABLE_ADMIN=True` in `.env`)

Create an admin (superuser), or promote an existing account:
```bash
./scripts/make-admin.sh you@example.com                       # prompts for a password if the user is new
ADMIN_PASSWORD='...' ./scripts/make-admin.sh you@example.com  # non-interactive
```
A superuser can use `/admin/` and create organizations. An organization owner can only manage that one org.

## Run the tests
```bash
docker compose --profile test run --rm tests
```
The `tests` service runs `tests/test_glitchtip.py` (stdlib `unittest`, no pip install) on the
compose network against `http://web:8000`. It waits for `/_health/` before running.

| Test | Needs DSN | Checks |
|---|---|---|
| health endpoint | no | `GET /_health/` returns 200 |
| home page | no | `GET /` returns HTML containing "GlitchTip" |
| API auth | no | `GET /api/0/organizations/` rejects anonymous requests |
| unknown path | no | unknown URL returns 404 |
| event ingest | yes | `POST /api/<project>/store/` accepts an event and echoes its `event_id` |

### Enable the ingest test
1. Open http://localhost:8000, log in, create an organization and a project.
2. Copy the project's DSN from the UI (in the project's client keys / DSN settings).
3. Set `GLITCHTIP_TEST_DSN` in `.env`, for example:
   `GLITCHTIP_TEST_DSN=http://<public_key>@localhost:8000/<project_id>`
4. Rerun the test command above.

The test posts directly to `TEST_BASE_URL` (the `web` service) using the key and project id
from the DSN, so the DSN host does not need to be reachable from inside the test container.

### Demo app
`rails-demo/` is a small Rails app that raises errors and runs slow requests so you can see
issues and performance data in GlitchTip. See [rails-demo/README.md](rails-demo/README.md).

### Adding tests
Add `tests/test_<name>.py` files with `unittest.TestCase` classes. The runner
discovers every `test_*.py` file in `tests/`. Keep tests read-only where possible.
Anything that writes data should use its own organization or project.

## Config
Edit `.env`. Local-test values only:
- `ENABLE_USER_REGISTRATION=False`: self-signup is closed. Create the first account with
  `./scripts/make-admin.sh`, then invite others from inside an organization. Set it to `True`
  only if you want open signup.
- `SECRET_KEY`, `POSTGRES_PASSWORD`: change for any real deployment.
- `GLITCHTIP_DOMAIN`: public URL, including scheme. Must match what you type in the browser.
- `EMAIL_URL=consolemail://`: emails go to the `web` container logs. For real SMTP use
  `smtp://user:pass@host:port`, and escape special characters per django-environ.
- `POSTGRES_VERSION`, `VALKEY_VERSION`, `GLITCHTIP_VERSION`: image tags.

The compose file adds healthchecks to `postgres`, `valkey` and `web`, which the upstream
sample does not have. Upstream sets `POSTGRES_HOST_AUTH_METHOD=trust`; this template uses
a password instead.

## Upgrade
```bash
docker compose pull
docker compose stop
docker compose up -d                 # migrations run automatically
docker compose --profile test run --rm tests
```

## Stop / reset
```bash
docker compose down        # keep data (pg-data, uploads volumes)
docker compose down -v     # wipe the database and uploads
```
