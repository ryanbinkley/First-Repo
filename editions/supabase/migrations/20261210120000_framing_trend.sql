-- How often the automatic photo framing needed fixing, build by build, to see it improve as the owner tests
-- (the owner, Dec. 10, 2026). Each framing fixed in a feedback note is a `photo_reframed` event, with the
-- app's framing and the one set by hand; from build 175 the phone also records each photo it shows
-- (`photo_shown`, once per photo and place each time the app starts), so fixes can be counted per photo seen.
-- Before 175, stories opened stand in for photos seen.
--
-- In a schema of its own, which the app's API doesn't serve: only the database's owner reads it.
create schema if not exists reports;
revoke all on schema reports from public, anon, authenticated;

create or replace view reports.framing_trend with (security_invoker = true) as
with ev as (
  select e.*, substring(e.app_version from '\((\d+)\)')::int as build
  from public.events e
  where e.app_version ~ '\(\d+\)'
),
builds as (
  select build, min(at) as first_seen, max(at) as last_seen, count(distinct reader_id) as readers
  from ev group by build
),
shown as (
  select build,
         count(distinct (reader_id, data->>'place', data->>'photo'))
           filter (where data->>'framing' = 'auto') as photos_seen,
         count(distinct (reader_id, data->>'place', data->>'photo'))
           filter (where data->>'framing' = 'hand') as photos_framed_by_hand
  from ev where kind = 'photo_shown' group by build
),
opened as (
  select build, count(distinct (reader_id, story_id)) as stories_opened
  from ev where kind = 'story_opened' group by build
),
fixes as (
  select build, reader_id, data->>'place' as place, data->>'photo' as photo,
         sqrt(power((data->>'focus_x')::float8 - (data->>'app_focus_x')::float8, 2)
            + power((data->>'focus_y')::float8 - (data->>'app_focus_y')::float8, 2)) as shift,
         abs(ln((data->>'zoom')::float8 / nullif((data->>'app_zoom')::float8, 0))) as zoom_change
  from ev
  where kind = 'photo_reframed' and data ? 'zoom' and data ? 'app_zoom'
),
fixed as (
  select build,
         count(distinct (reader_id, place, photo)) as reframes,
         count(distinct (reader_id, place, photo)) filter (where place = 'edition') as on_edition,
         percentile_cont(0.5) within group (order by shift) as median_shift,
         percentile_cont(0.5) within group (order by zoom_change) as median_zoom_change
  from fixes group by build
)
select b.build,
       b.first_seen,
       b.last_seen,
       b.readers,
       coalesce(o.stories_opened, 0) as stories_opened,
       s.photos_seen,
       coalesce(f.reframes, 0) as reframes,
       coalesce(f.on_edition, 0) as reframes_on_edition,
       round(100.0 * coalesce(f.reframes, 0) / nullif(s.photos_seen, 0), 1) as reframes_per_100_photos,
       round(10.0 * coalesce(f.reframes, 0) / nullif(o.stories_opened, 0), 1) as reframes_per_10_stories,
       -- How far off the app was, for the photos fixed: the middle of the screen moved by this share of the
       -- photo's size, and the zoom changed by this much (either way).
       round((100 * f.median_shift)::numeric, 1) as median_shift_pct,
       round((100 * (exp(f.median_zoom_change) - 1))::numeric, 1) as median_zoom_change_pct,
       s.photos_framed_by_hand
from builds b
left join shown s using (build)
left join opened o using (build)
left join fixed f using (build)
order by b.build;

revoke all on reports.framing_trend from public, anon, authenticated;
