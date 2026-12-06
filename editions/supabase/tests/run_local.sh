#!/usr/bin/env bash
# Spin up a throwaway PostgreSQL, apply the Editions migrations and run the access tests.
#
#   editions/supabase/tests/run_local.sh
#
# Needs PostgreSQL 15+ server binaries (initdb, pg_ctl) and psql. Run as a normal user (not root).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PGBIN="${PGBIN:-$(dirname "$(command -v initdb 2>/dev/null || ls /usr/lib/postgresql/*/bin/initdb | tail -1)")}"
DIR="$(mktemp -d)"; PORT="${PORT:-54331}"
"$PGBIN/initdb" -D "$DIR/db" -U postgres -A trust >/dev/null
"$PGBIN/pg_ctl" -D "$DIR/db" -o "-p $PORT -k $DIR" -l "$DIR/log" -w start >/dev/null
trap '"$PGBIN/pg_ctl" -D "$DIR/db" -m immediate stop >/dev/null 2>&1; rm -rf "$DIR"' EXIT
PSQL=(psql -h "$DIR" -p "$PORT" -U postgres -d postgres -v ON_ERROR_STOP=1 -q)
"${PSQL[@]}" -f "$HERE/supabase_stub.sql"
for m in "$HERE"/../migrations/*.sql; do "${PSQL[@]}" -f "$m"; done
"${PSQL[@]}" -At -f "$HERE/test_security.sql"
