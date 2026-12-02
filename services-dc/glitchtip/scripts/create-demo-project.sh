#!/usr/bin/env bash
#
# create-demo-project.sh — creates a "rails-demo" project in GlitchTip and saves
# its DSN as RAILS_DEMO_DSN in .env, so the rails-demo service can report to it.
#
# - Uses the organization given as $1 (slug), else the first existing one.
# - If no organization exists, creates "demo" and makes the first superuser its owner
#   (run ./scripts/make-admin.sh first).
# - Safe to rerun: it reuses the team, project and key it already created.
#
# Usage: ./scripts/create-demo-project.sh [org-slug]
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

if ! docker compose ps --status running --services 2>/dev/null | grep -qx web; then
    echo "ERROR: the 'web' service is not running. Start it with: docker compose up -d" >&2
    exit 1
fi

PY='
import os
from django.contrib.auth import get_user_model
from apps.organizations_ext.models import Organization, OrganizationUser
from apps.teams.models import Team
from apps.projects.models import Project, ProjectKey

slug = os.environ.get("DEMO_ORG", "")
org = Organization.objects.filter(slug=slug).first() if slug else Organization.objects.order_by("id").first()
if org is None:
    su = get_user_model().objects.filter(is_superuser=True).first()
    if su is None:
        print("RESULT=NOUSER"); raise SystemExit
    org = Organization.objects.create(name="demo", slug="demo")
    org.add_user(su)

team, _ = Team.objects.get_or_create(organization=org, slug="rails-demo")
project = Project.objects.filter(organization=org, slug="rails-demo").first() or Project.objects.create(
    organization=org, name="rails-demo", slug="rails-demo"
)
team.projects.add(project)
team.members.add(*OrganizationUser.objects.filter(organization=org))
key = ProjectKey.objects.filter(project=project).first() or ProjectKey.objects.create(project=project)
print("RESULT=%s %s %s" % (key.public_key, project.id, org.slug))
'

LINE=$(docker compose exec -T -e DEMO_ORG="${1:-}" web ./manage.py shell -c "$PY" \
    | grep -E '^RESULT=' | tail -1 | cut -d= -f2-)

if [ -z "$LINE" ] || [ "$LINE" = "NOUSER" ]; then
    echo "ERROR: no organization exists and no superuser to own one." >&2
    echo "Run ./scripts/make-admin.sh you@example.com first, or pass an existing org slug." >&2
    exit 1
fi

read -r KEY PROJECT_ID ORG_SLUG <<<"$LINE"
# Host "web" is the GlitchTip service name on the compose network (what rails-demo can reach).
DSN="http://${KEY}@web:8000/${PROJECT_ID}"

touch .env
{ grep -v '^RAILS_DEMO_DSN=' .env || true; echo "RAILS_DEMO_DSN=${DSN}"; } > .env.tmp
mv .env.tmp .env

echo "==> Project 'rails-demo' ready in organization '${ORG_SLUG}'"
echo "==> Saved RAILS_DEMO_DSN to .env"
echo "==> Next: docker compose --profile demo up -d --build rails-demo"
