#!/usr/bin/env bash
#
# traffic.sh — hits the demo app's endpoints so GlitchTip has errors and
# transactions to show.
#
# Usage: ./traffic.sh [rounds]            (default 5)
#        BASE=http://localhost:3000 ./traffic.sh 20
set -uo pipefail

BASE="${BASE:-http://localhost:${RAILS_DEMO_PORT:-3000}}"
ROUNDS="${1:-5}"

PATHS=(
    /ok
    /errors/zero_division
    /errors/no_method
    /errors/custom
    /errors/context
    /errors/handled
    /errors/message
    "/errors/flaky?rate=0.3"
    "/perf/slow?ms=1200"
    "/perf/cpu?ms=600"
    /perf/spans
    /perf/external
    /logs/levels
    "/logs/burst?n=10"
)

for ((i = 1; i <= ROUNDS; i++)); do
    echo "== round $i/$ROUNDS"
    for p in "${PATHS[@]}"; do
        code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 30 "$BASE$p" || echo "ERR")
        printf '  %-28s %s\n' "$p" "$code"
    done
done
