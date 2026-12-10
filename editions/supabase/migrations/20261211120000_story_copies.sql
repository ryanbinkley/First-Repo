-- The story service's copies (functions/story): adn.com stories a story links to that the phone doesn't have,
-- fetched from ADN's content API when a reader is in the story that links to them, and kept so the next
-- reader gets them at once. A copy is fetched again when it's a day old; one no one has asked for in 30 days
-- goes. `status`: `ok` (the story, as an RSS item shaped like adn.com's section feeds'), `missing` (the
-- content API has nothing at that address) or `not_story` (a gallery, a video or a page, or moved).
--
-- In a schema of its own, which the app's API doesn't serve: only the function (as the database's owner)
-- reads and writes it.
create schema if not exists stories;
revoke all on schema stories from public, anon, authenticated;

create table stories.copies (
  address text primary key check (address ~ '^https://www\.adn\.com/[a-z0-9/-]+/\d{4}/\d{2}/\d{2}/[a-z0-9-]+/$'),
  status text not null check (status in ('ok', 'missing', 'not_story')),
  item text check ((status = 'ok') = (item is not null)),
  fetched_at timestamptz not null default now(),
  asked_at timestamptz not null default now(),
  asks integer not null default 0
);

revoke all on stories.copies from public, anon, authenticated;
alter table stories.copies enable row level security;
