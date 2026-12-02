# Rails demo for GlitchTip

A tiny Rails app (no database) that fails and runs slowly on purpose, reporting to the local
GlitchTip through the Sentry SDK (`sentry-ruby` + `sentry-rails`). Use it to see how errors
and performance data look in the UI.

## Run
From `services-dc/glitchtip/`:
```bash
docker compose up -d                                    # GlitchTip, if not already running
./scripts/make-admin.sh you@example.com                 # only if you have no account yet
./scripts/create-demo-project.sh                        # creates project "rails-demo", saves RAILS_DEMO_DSN in .env
docker compose --profile demo up -d --build rails-demo
./rails-demo/traffic.sh 5                               # generate 5 rounds of requests
```
App: http://localhost:3000 (lists every endpoint). The script puts the project in your first
organization, or pass a slug: `./scripts/create-demo-project.sh my-org`.

## Where to look in GlitchTip
- **Issues**: one issue per error type below, with stack traces, tags, user and context.
- **Logs**: structured logs from `Sentry.logger.*`, filterable by level.
- **Performance**: one transaction per action (`DemoController#slow`, ...) with duration and spans.

## Reading the Performance page
- **Span breakdown needs DuckDB.** The compose file sets `GLITCHTIP_ENABLE_DUCKDB=True` and
  `GLITCHTIP_COLD_STORAGE_DIR` (on the `uploads` volume). With DuckDB off, the breakdown stays
  empty ("No span data") even though the transaction itself is recorded.
- **Spans appear after about 5-10 minutes.** GlitchTip promotes spans to storage on a 5-minute
  schedule and only after they are 5 minutes old. Transactions (counts, avg, p95) show up at once.
- **Spans are child steps inside a request.** `/perf/slow` only sleeps, so it has just the
  controller and render spans. `/perf/spans` shows `db.query` and `cache.get`, and
  `/perf/external` an `http.client` span.
- **The SDK skips spans to its own DSN host.** That is why `/perf/external` calls this app and
  not GlitchTip.

## Endpoints
| Path | What it does |
|---|---|
| `/ok` | fast 200, a normal transaction |
| `/errors/zero_division` | unhandled `ZeroDivisionError` (500) |
| `/errors/no_method` | unhandled `NoMethodError` on nil (500) |
| `/errors/custom` | unhandled custom error (500) |
| `/errors/context` | error with user, tags and extra context |
| `/errors/handled` | rescued and reported with `Sentry.capture_exception` (200) |
| `/errors/message` | `Sentry.capture_message` at warning level |
| `/errors/flaky?rate=0.3` | fails randomly at the given rate |
| `/logs/levels` | one log per level (trace, debug, info, warn, error, fatal) |
| `/logs/burst?n=30` | n logs with random levels and attributes |
| `/perf/slow?ms=1500` | sleeps, shows a slow transaction |
| `/perf/cpu?ms=800` | CPU-bound busy loop |
| `/perf/spans` | 12 similar fake queries (N+1 pattern) plus a cache call |
| `/perf/external` | outbound HTTP call, shows an `http.client` span |

## Config (environment, set in the compose file)
- `SENTRY_DSN`: from `RAILS_DEMO_DSN` in `.env`. Without it the SDK is disabled and the app says so.
- `SENTRY_TRACES_SAMPLE_RATE`: `1.0` traces every request. Lower it in real apps.
- `SENTRY_ENVIRONMENT`, `SENTRY_RELEASE`: shown as filters in GlitchTip.

The DSN host is `web:8000`, the GlitchTip service on the compose network, so it only works
from inside compose. Browser SDKs would use `localhost:8000`.

## Stop
```bash
docker compose --profile demo down      # also stops GlitchTip. Use `docker compose rm -sf rails-demo` for the demo only
```
