-- The feed archive: adn.com's RSS feeds, saved once a day. In a schema of its own that the project's public API
-- doesn't serve; only the function (as the database's owner) and the dashboard read it. Safe to run again.
create extension if not exists pg_cron;
create extension if not exists pg_net;

create schema if not exists feed_archive;
revoke all on schema feed_archive from public, anon, authenticated;

create table if not exists feed_archive.runs (
  id bigint generated always as identity primary key,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  feeds integer,
  new_versions integer,
  errors text[] not null default '{}'
);

-- A story as the feeds had it: a new row only when something in it changed.
create table if not exists feed_archive.versions (
  id bigint generated always as identity primary key,
  link text not null,
  hash text not null,
  title text not null,
  published timestamptz,
  item text not null,                              -- the RSS item, exactly as it came
  first_seen timestamptz not null default now(),
  last_seen timestamptz not null default now(),
  unique (link, hash)
);

-- What each feed held on each run, in the feed's order (the homepage's is the editors').
create table if not exists feed_archive.listings (
  run_id bigint not null references feed_archive.runs,
  feed text not null,
  built_at timestamptz,
  version_ids bigint[] not null,
  primary key (run_id, feed)
);

alter table feed_archive.runs enable row level security;
alter table feed_archive.versions enable row level security;
alter table feed_archive.listings enable row level security;
revoke all on all tables in schema feed_archive from public, anon, authenticated;

create or replace function feed_archive.save_feed(run bigint, feed_name text, built timestamptz, items jsonb)
returns integer language plpgsql set search_path = '' as $$
declare added integer; ids bigint[];
begin
  with src as (
    select distinct on (i->>'link', md5(i->>'item')) i->>'link' as link, md5(i->>'item') as hash,
      i->>'title' as title, (i->>'published')::timestamptz as published, i->>'item' as item
    from jsonb_array_elements(items) i
  ), up as (
    insert into feed_archive.versions as v (link, hash, title, published, item)
    select link, hash, title, published, item from src
    on conflict (link, hash) do update set last_seen = now()
    returning (v.xmax = 0) as fresh
  ) select count(*) filter (where fresh) into added from up;

  select coalesce(array_agg(v.id order by t.n), '{}') into ids
  from jsonb_array_elements(items) with ordinality t(i, n)
  join feed_archive.versions v on v.link = t.i->>'link' and v.hash = md5(t.i->>'item');

  insert into feed_archive.listings values (run, feed_name, built, ids);
  return added;
end $$;
revoke all on function feed_archive.save_feed from public, anon, authenticated;

do $$ begin
  if not exists (select 1 from vault.secrets where name = 'feed_archive_key') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'feed_archive_key');
  end if;
end $$;

create or replace function feed_archive.start() returns bigint language sql set search_path = '' as $$
  select net.http_post(
    url := 'https://eetimlvehccxzxdxjxgh.supabase.co/functions/v1/feed-archive',
    headers := jsonb_build_object('content-type', 'application/json', 'x-archive-key',
      (select decrypted_secret from vault.decrypted_secrets where name = 'feed_archive_key')),
    timeout_milliseconds := 120000)
$$;
revoke all on function feed_archive.start from public, anon, authenticated;

-- 05:07 UTC: 8:07 p.m. in Anchorage in winter, 9:07 p.m. in summer.
select cron.schedule('feed-archive', '7 5 * * *', 'select feed_archive.start()');
