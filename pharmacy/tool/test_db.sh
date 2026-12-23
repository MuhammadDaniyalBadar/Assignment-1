#!/bin/bash
# Fresh local Postgres with the real migration, on port 54999. Only auth.uid() is faked.
set -e
cd "$(dirname "$0")/.."
B=$(ls -d /usr/lib/postgresql/*/bin | tail -1); D=/tmp/pharmacy_pg
run() { if [ "$(id -u)" = 0 ]; then su postgres -c "$1"; else bash -c "$1"; fi; }
run "$B/pg_ctl -D $D stop -m immediate" >/dev/null 2>&1 || true
rm -rf $D
run "$B/initdb -D $D -U postgres -A trust" >/dev/null
run "$B/pg_ctl -D $D -o '-p 54999 -k /tmp' -l $D/log -w start" >/dev/null
P="psql -h /tmp -p 54999 -U postgres -q -v ON_ERROR_STOP=1"
$P <<'SQL'
create role anon; create role authenticated;
create schema auth; grant usage on schema auth to authenticated, anon;
create function auth.uid() returns uuid language sql stable
  as $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
SQL
$P -f supabase/migrations/0001_init.sql
