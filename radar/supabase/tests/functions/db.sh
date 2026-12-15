#!/usr/bin/env bash
# Start a throwaway Postgres on port 54331 with Radar's migrations and a few made-up people (run as a normal user,
# e.g. `su postgres -c "bash -s" < db.sh`). Stop it with: pg_ctl -D /tmp/radar-mailtest-db/db stop
set -euo pipefail
R="${RADAR_SUPABASE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd)}"
PGBIN="${PGBIN:-$(dirname "$(command -v initdb 2>/dev/null || ls /usr/lib/postgresql/*/bin/initdb | tail -1)")}"; DIR=/tmp/radar-mailtest-db
rm -rf $DIR; mkdir -p $DIR
$PGBIN/initdb -D $DIR/db -U postgres -A trust -E UTF8 --no-locale >/dev/null
$PGBIN/pg_ctl -D $DIR/db -o "-p 54331 -k $DIR -c listen_addresses=127.0.0.1" -l $DIR/log -w start >/dev/null
P="psql -h $DIR -p 54331 -U postgres -d postgres -v ON_ERROR_STOP=1 -q"
$P -f $R/tests/supabase_stub.sql
for m in $R/migrations/*.sql; do $P -f $m; done
$P <<SQL
insert into auth.users values ('00000000-0000-0000-0000-00000000000a', 'admin@example.com'), ('00000000-0000-0000-0000-00000000000e', 'editor@example.com'),
  ('00000000-0000-0000-0000-00000000000f', 'viewer@example.com'), ('00000000-0000-0000-0000-00000000000b', 'stranger@example.com');
insert into public.members (user_id, email, role) values ('00000000-0000-0000-0000-00000000000a', 'admin@example.com', 'admin'),
  ('00000000-0000-0000-0000-00000000000e', 'editor@example.com', 'editor'), ('00000000-0000-0000-0000-00000000000f', 'viewer@example.com', 'viewer');
insert into public.email_recipients (email) values ('reader@example.org');
SQL
echo started
