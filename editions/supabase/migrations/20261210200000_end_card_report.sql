-- How the end card's surprise does (the owner, Dec. 10, 2026: "Let's start trying these and measure engagement";
-- docs/adn-app/end-card.md, "Measuring it"). From the phone's events: `edition_end` (the end card reached, with
-- the surprise shown, the ones it could have been and whether it was held out), `end_card_left` (seconds on
-- screen), `end_card_tapped`, `postcard_sent` and `edition_started` (the reader's next edition).
--
-- In the reports schema, which the app's API doesn't serve: only the database's owner reads them.

-- Editions started and read to their end card, build by build: the main measure the surprise rewards.
create or replace view reports.end_card_finishing with (security_invoker = true) as
with ev as (
  select e.*, substring(e.app_version from '\((\d+)\)')::int as build
  from public.events e
  where e.app_version ~ '\(\d+\)'
),
started as (
  select distinct on (edition_id) edition_id, reader_id, build
  from ev
  where kind = 'edition_started' and edition_id is not null and data->>'kind' in ('early', 'late', 'daily')
  order by edition_id, at
),
ended as (
  select distinct edition_id from ev where kind = 'edition_end' and edition_id is not null
)
select s.build,
       count(*) as editions_started,
       count(distinct s.reader_id) as readers,
       count(*) filter (where e.edition_id is not null) as read_to_the_end,
       round(100.0 * count(*) filter (where e.edition_id is not null) / nullif(count(*), 0), 1) as read_to_the_end_pct
from started s
left join ended e using (edition_id)
group by s.build
order by s.build;

-- Each surprise, build by build: end cards, taps, time on the card, coming back for the next edition, postcards.
create or replace view reports.end_card with (security_invoker = true) as
with ev as (
  select e.*, substring(e.app_version from '\((\d+)\)')::int as build
  from public.events e
  where e.app_version ~ '\(\d+\)'
),
ends as (
  select distinct on (edition_id) edition_id, reader_id, build, at,
         data->>'surprise' as surprise,
         coalesce((data->>'held_out')::boolean, false) as held_out
  from ev
  where kind = 'edition_end' and edition_id is not null and data ? 'surprise'
  order by edition_id, at
),
taps as (
  select edition_id,
         count(*) filter (where data->>'action' <> 'more') as surprise_taps,
         count(*) filter (where data->>'action' = 'more') as more_taps
  from ev where kind = 'end_card_tapped' and edition_id is not null
  group by edition_id
),
dwell as (
  select edition_id, sum((data->>'seconds')::float8) as seconds
  from ev where kind = 'end_card_left' and edition_id is not null
  group by edition_id
),
sent as (
  select edition_id, count(*) filter (where (data->>'completed')::boolean) as postcards
  from ev where kind = 'postcard_sent' and edition_id is not null
  group by edition_id
),
-- The reader's next edition of the day's (not More of today), started after this end card.
next_edition as (
  select en.edition_id,
         (select min(n.at) from ev n
          where n.reader_id = en.reader_id and n.kind = 'edition_started' and n.at > en.at
            and n.edition_id is distinct from en.edition_id
            and n.data->>'kind' in ('early', 'late', 'daily')) as next_at
  from ends en
)
select en.build,
       en.surprise,
       en.held_out,
       count(*) as end_cards,
       count(distinct en.reader_id) as readers,
       round(100.0 * count(*) filter (where coalesce(t.surprise_taps, 0) > 0) / count(*), 1) as surprise_tapped_pct,
       round(100.0 * count(*) filter (where coalesce(t.more_taps, 0) > 0) / count(*), 1) as more_tapped_pct,
       round((percentile_cont(0.5) within group (order by d.seconds))::numeric, 1) as median_seconds_on_card,
       round(100.0 * count(*) filter (where nx.next_at < en.at + interval '24 hours') / count(*), 1)
         as next_edition_within_24h_pct,
       round((percentile_cont(0.5) within group (order by extract(epoch from nx.next_at - en.at) / 3600))::numeric, 1)
         as median_hours_to_next_edition,
       coalesce(sum(s.postcards), 0) as postcards_sent
from ends en
left join taps t using (edition_id)
left join dwell d using (edition_id)
left join sent s using (edition_id)
left join next_edition nx using (edition_id)
group by en.build, en.surprise, en.held_out
order by en.build, end_cards desc;

revoke all on reports.end_card_finishing, reports.end_card from public, anon, authenticated;
