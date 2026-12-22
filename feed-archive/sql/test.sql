-- Checks the tables and save_feed on a throwaway Postgres, with stand-ins for Supabase's own parts:
--   sed '/^create extension/d' archive.sql > /tmp/a.sql; psql -f test_stub.sql -f /tmp/a.sql -f test.sql
\set ON_ERROR_STOP 1
insert into feed_archive.runs default values; insert into feed_archive.runs default values;
do $$
declare a jsonb := '{"link":"a","title":"A","published":"2026-12-05T01:38:22.000Z","item":"one"}';
  b jsonb := '{"link":"b","title":"B","published":null,"item":"two"}';
begin
  assert feed_archive.save_feed(1, 'x', null, jsonb_build_array(b, a, b)) = 2, 'two new, the repeat once';
  assert (select array_agg(v.link order by n) from feed_archive.listings l, unnest(version_ids) with ordinality t(id, n)
          join feed_archive.versions v using (id) where run_id = 1) = '{b,a,b}', 'the feed''s order';
  assert feed_archive.save_feed(2, 'x', null, jsonb_build_array(a, b || '{"item":"two, edited"}')) = 1, 'only the edit';
  assert (select count(*) from feed_archive.versions where link = 'b') = 2, 'both versions kept';
  assert feed_archive.save_feed(2, 'empty', null, '[]') = 0, 'an empty feed';
  assert not has_schema_privilege('anon', 'feed_archive', 'usage'), 'closed to the app''s public key';
  assert not has_schema_privilege('authenticated', 'feed_archive', 'usage'), 'closed to signed-in readers';
end $$;
select 'ok';
