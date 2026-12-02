#!/usr/bin/env bash
#
# make-admin.sh — give a user instance-admin (superuser) rights in GlitchTip.
#
#   - If a user with EMAIL already exists, it is promoted to superuser + staff.
#   - Otherwise a new superuser is created with `manage.py createsuperuser`.
#     It prompts for a password, or set ADMIN_PASSWORD for a non-interactive run.
#
# Usage:
#   ./scripts/make-admin.sh you@example.com
#   ADMIN_PASSWORD='s3cret' ./scripts/make-admin.sh you@example.com
#
# Requires the stack to be running (`docker compose up -d`).
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

EMAIL="${1:-}"
if [ -z "$EMAIL" ]; then
    echo "Usage: $0 <email>" >&2
    exit 1
fi

if ! docker compose ps --status running --services 2>/dev/null | grep -qx web; then
    echo "ERROR: the 'web' service is not running. Start it with: docker compose up -d" >&2
    exit 1
fi

# The email is passed as an environment variable, never interpolated into code.
PY='
import os
from django.contrib.auth import get_user_model
u = get_user_model().objects.filter(email__iexact=os.environ["ADMIN_EMAIL"]).first()
if u: u.is_superuser = u.is_staff = True; u.save(); print("RESULT=PROMOTED")
else: print("RESULT=MISSING")
'

RESULT=$(docker compose exec -T -e ADMIN_EMAIL="$EMAIL" web ./manage.py shell -c "$PY" \
    | grep -E '^RESULT=' | tail -1 | cut -d= -f2)

case "$RESULT" in
    PROMOTED)
        echo "==> $EMAIL is now a superuser. Log in at the /admin/ path of your GlitchTip URL."
        ;;
    MISSING)
        echo "==> No user $EMAIL found. Creating a superuser."
        if [ -n "${ADMIN_PASSWORD:-}" ]; then
            docker compose exec -T \
                -e DJANGO_SUPERUSER_PASSWORD="$ADMIN_PASSWORD" \
                web ./manage.py createsuperuser --noinput --email "$EMAIL"
        else
            docker compose exec web ./manage.py createsuperuser --email "$EMAIL"
        fi
        echo "==> Superuser $EMAIL created."
        ;;
    *)
        echo "ERROR: could not determine the user state (is the database up?)." >&2
        exit 1
        ;;
esac
