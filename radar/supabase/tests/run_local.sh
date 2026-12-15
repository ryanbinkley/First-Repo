#!/usr/bin/env bash
# Spin up a throwaway PostgreSQL, apply the migrations, load a data file, run the
# security tests, and print radar_state() as JSON.
#
#   radar/supabase/tests/run_local.sh [data.json] > state.json
#
# Needs PostgreSQL 15+ server binaries (initdb, pg_ctl) and psql. Run as a normal user (not root).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; RADAR="$(cd "$HERE/../.." && pwd)"
DATA="${1:-$RADAR/sample-data.json}"
PGBIN="${PGBIN:-$(dirname "$(command -v initdb 2>/dev/null || ls /usr/lib/postgresql/*/bin/initdb | tail -1)")}"
DIR="$(mktemp -d)"; PORT="${PORT:-54329}"
"$PGBIN/initdb" -D "$DIR/db" -U postgres -A trust -E UTF8 --no-locale >/dev/null   # UTF-8, as on Supabase
"$PGBIN/pg_ctl" -D "$DIR/db" -o "-p $PORT -k $DIR" -l "$DIR/log" -w start >/dev/null
trap '"$PGBIN/pg_ctl" -D "$DIR/db" -m immediate stop >/dev/null 2>&1; rm -rf "$DIR"' EXIT
PSQL=(psql -h "$DIR" -p "$PORT" -U postgres -d postgres -v ON_ERROR_STOP=1 -q)
"${PSQL[@]}" -f "$HERE/supabase_stub.sql" >&2
for m in "$HERE"/../migrations/*.sql; do "${PSQL[@]}" -f "$m" >&2; done
python3 "$RADAR/tools/seed_from_json.py" "$DATA" | "${PSQL[@]}" >&2
"${PSQL[@]}" -At -c "select jsonb_pretty(public.radar_state())"   # state as loaded, before the tests add test rows
"${PSQL[@]}" -f "$HERE/test_security.sql" >&2
# Bank inbox: security, and that the database reads a BAI2 file exactly as the browser does (needs node for that part)
EXPECTED=""
if command -v node >/dev/null; then
  "${PSQL[@]}" -At -c "select public.radar_state() -> 'importRules'" > "$DIR/rules.json"
  node "$HERE/bai2_parity.js" "$RADAR/dashboard.html" "$HERE/sample.bai2" "$DIR/rules.json" > "$DIR/expected.json"
  EXPECTED="$DIR/expected.json"
fi
"${PSQL[@]}" -v bai2="$HERE/sample.bai2" -v expected="$EXPECTED" -f "$HERE/test_bank_inbox.sql" >&2
"${PSQL[@]}" -f "$HERE/test_projection.sql" >&2
"${PSQL[@]}" -f "$HERE/test_email_list.sql" >&2
"${PSQL[@]}" -f "$HERE/test_fiscal_period.sql" >&2
"${PSQL[@]}" -f "$HERE/test_email_sending.sql" >&2
