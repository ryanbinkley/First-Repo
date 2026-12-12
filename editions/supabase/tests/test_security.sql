-- Access tests for the Editions database. Run after the stub and the migrations (see run_local.sh).
-- Each block raises an exception (and stops the run) if a rule is broken. All data here is made up.
\set ON_ERROR_STOP on
set client_min_messages = warning;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'), ('00000000-0000-0000-0000-0000000000b2');
insert into public.art_bank (photo_id, subject, use, url, width, height, caption, status) values
  ('P1', 'Police', 'news', 'https://example.com/p1.jpg', 3000, 2000, 'File photo: a patrol car', 'approved'),
  ('P2', 'Wildlife', 'both', 'https://example.com/p2.jpg', 2000, 3000, 'File photo: a moose', 'proposed'),
  ('P3', 'Courts', 'news', 'https://example.com/p3.jpg', 3000, 2000, 'File photo: a courthouse', 'rejected');
insert into public.art_bank (photo_id, subject, use, url, width, height, caption, status, light) values
  ('P4', 'Scenery', 'scenery', 'https://example.com/p4.jpg', 3000, 2000, 'A sunset', 'approved', 'evening');
do $$ begin
  begin insert into public.art_bank (photo_id, subject, use, url, width, height, caption) values ('P5', 'Scenery', 'scenery', 'u', 1, 1, 'c');
    raise exception 'FAIL: scenery without its light';
  exception when check_violation then null; end;
  begin insert into public.art_bank (photo_id, subject, use, url, width, height, caption, light) values ('P6', 'Police', 'news', 'u', 1, 1, 'c', 'morning');
    raise exception 'FAIL: a light on a photo that is not scenery';
  exception when check_violation then null; end;
end $$;

create or replace function pg_temp.act_as(id text) returns void language plpgsql as $$
begin perform set_config('request.jwt.claims', json_build_object('sub', id, 'role', 'authenticated')::text, false); end $$;

-- 1. Signed-out callers get nothing ----------------------------------
set role anon;
do $$ begin
  begin perform 1 from public.events; raise exception 'FAIL: anon can read events';
  exception when insufficient_privilege then null; end;
  begin perform 1 from public.art_bank; raise exception 'FAIL: anon can read the art bank';
  exception when insufficient_privilege then null; end;
  begin insert into public.events (id, at, kind) values (gen_random_uuid(), now(), 'opened');
        raise exception 'FAIL: anon can add an event';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 2. A reader adds their own rows; IDs come from their sign-in ---------
select pg_temp.act_as('00000000-0000-0000-0000-0000000000a1'); set role authenticated;
do $$ declare n int; begin
  insert into public.readers (app_version, device, plan, early_at, late_at, feedback_phone)
    values ('1.0 (160)', 'iPhone', 'two', '07:30', '16:30', 'ab12cd34');
  insert into public.events (id, at, kind, story_id, data) values
    ('10000000-0000-0000-0000-000000000001', now(), 'story_opened', 'S1', '{"from":"edition"}'),
    ('10000000-0000-0000-0000-000000000002', now(), 'story_left', 'S1', '{"read":0.7}');
  -- The same batch sent again is kept once.
  insert into public.events (id, at, kind, story_id) values ('10000000-0000-0000-0000-000000000001', now(), 'story_opened', 'S1')
    on conflict (id) do nothing;
  if (select count(*) from public.events) <> 2 then raise exception 'FAIL: a resent event was kept twice'; end if;
  insert into public.editions (id, kind, started_at, size) values ('20000000-0000-0000-0000-000000000001', 'morning', now(), 8);
  insert into public.edition_stories (edition_id, position, story_id, reasons) values
    ('20000000-0000-0000-0000-000000000001', 0, 'S1', '{"rule":"top three","rank":1}');
  -- Story IDs are the stories' links, often longer than 80 characters.
  insert into public.events (id, at, kind, story_id) values
    ('10000000-0000-0000-0000-000000000003', now(), 'story_left', 'https://example.com/news/2026/12/01/' || repeat('a', 110));
  insert into public.edition_stories (edition_id, position, story_id) values
    ('20000000-0000-0000-0000-000000000001', 1, 'https://example.com/news/2026/12/01/' || repeat('b', 110));
  if (select reader_id from public.events limit 1) <> '00000000-0000-0000-0000-0000000000a1' then
    raise exception 'FAIL: event not tied to the reader'; end if;
  -- Upsert of their own reader row (what the phone does on each launch).
  insert into public.readers (app_version) values ('1.0 (161)')
    on conflict (id) do update set app_version = excluded.app_version;
  if (select app_version from public.readers) <> '1.0 (161)' then raise exception 'FAIL: reader row not updated'; end if;
end $$;

-- 3. ...and can't write for anyone else, or set our fields --------------
do $$ begin
  begin insert into public.events (id, reader_id, at, kind) values (gen_random_uuid(), '00000000-0000-0000-0000-0000000000b2', now(), 'x_y');
        raise exception 'FAIL: wrote an event for another reader';
  exception when insufficient_privilege then null; end;
  begin update public.readers set label = 'me'; raise exception 'FAIL: reader set their label';
  exception when insufficient_privilege then null; end;
  begin update public.readers set subscriber_id = 'X'; raise exception 'FAIL: reader set a subscriber ID';
  exception when insufficient_privilege then null; end;
  begin insert into public.events (id, at, kind, received_at) values (gen_random_uuid(), now(), 'x_y', now() - interval '1 day');
        raise exception 'FAIL: reader set received_at';
  exception when insufficient_privilege then null; end;
end $$;

-- 4. Events can't be changed or deleted -------------------------------
do $$ begin
  begin update public.events set kind = 'other'; raise exception 'FAIL: reader changed an event';
  exception when insufficient_privilege then null; end;
  begin delete from public.events; raise exception 'FAIL: reader deleted an event';
  exception when insufficient_privilege then null; end;
  begin delete from public.readers; raise exception 'FAIL: reader deleted their reader row';
  exception when insufficient_privilege then null; end;
end $$;

-- 5. Bad input is refused ------------------------------------------------
do $$ begin
  begin insert into public.events (id, at, kind) values (gen_random_uuid(), now(), 'Drop Table');
        raise exception 'FAIL: odd event kind accepted';
  exception when check_violation then null; end;
  begin insert into public.events (id, at, kind, data) values (gen_random_uuid(), now(), 'big', jsonb_build_object('x', repeat(md5(random()::text), 400)));
        raise exception 'FAIL: oversized event accepted';
  exception when check_violation then null; end;
  begin insert into public.editions (id, kind, started_at, size) values (gen_random_uuid(), 'weekly', now(), 8);
        raise exception 'FAIL: unknown edition kind accepted';
  exception when check_violation then null; end;
end $$;

-- 6. The art bank: read-only, rejected photos hidden ----------------------
do $$ begin
  if (select count(*) from public.art_bank) <> 3 then raise exception 'FAIL: reader sees % bank photos, not 3', (select count(*) from public.art_bank); end if;
  if (select light from public.art_bank where photo_id = 'P4') <> 'evening' then raise exception 'FAIL: reader cannot read the scenery light'; end if;
  if exists (select 1 from public.art_bank where status = 'rejected') then raise exception 'FAIL: rejected photo visible'; end if;
  if exists (select 1 from public.art_bank where places <> '{}' or not_for <> '{}') then raise exception 'FAIL: places and not_for not empty by default'; end if;
  if exists (select 1 from public.art_bank where markings <> '' or not_if_named <> '{}') then raise exception 'FAIL: markings and not_if_named not empty by default'; end if;
  if exists (select 1 from public.art_bank where light is not null and use <> 'scenery') then raise exception 'FAIL: light set on a photo that is not scenery'; end if;
  begin update public.art_bank set zoom = 2; raise exception 'FAIL: reader changed the art bank';
  exception when insufficient_privilege then null; end;
  begin insert into public.art_bank (photo_id, subject, use, url, width, height, caption) values ('P9', 'x', 'news', 'u', 1, 1, 'c');
        raise exception 'FAIL: reader added to the art bank';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 7. Another reader sees none of it, and can't add to the first one's edition --
select pg_temp.act_as('00000000-0000-0000-0000-0000000000b2'); set role authenticated;
do $$ begin
  if (select count(*) from public.events) <> 0 then raise exception 'FAIL: reader B sees A''s events'; end if;
  if (select count(*) from public.readers) <> 0 then raise exception 'FAIL: reader B sees A''s reader row'; end if;
  if (select count(*) from public.editions) <> 0 then raise exception 'FAIL: reader B sees A''s editions'; end if;
  if (select count(*) from public.edition_stories) <> 0 then raise exception 'FAIL: reader B sees A''s edition stories'; end if;
  begin insert into public.edition_stories (edition_id, position, story_id) values ('20000000-0000-0000-0000-000000000001', 5, 'S9');
        raise exception 'FAIL: reader B added to A''s edition';
  exception when insufficient_privilege then null; end;
  -- An event with A's event ID is ignored, not taken over.
  insert into public.events (id, at, kind) values ('10000000-0000-0000-0000-000000000001', now(), 'story_opened') on conflict (id) do nothing;
end $$;
reset role;

-- 7b. The framing report: readers can't see it; it counts each photo and fix once ---------------
set role anon;
do $$ begin
  begin perform 1 from reports.framing_trend; raise exception 'FAIL: anon can read the framing report';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.act_as('00000000-0000-0000-0000-0000000000a1'); set role authenticated;
do $$ begin
  begin perform 1 from reports.framing_trend; raise exception 'FAIL: a reader can read the framing report';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
insert into public.events (id, reader_id, at, kind, story_id, app_version, data) values
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'story_opened', 'S1', '0.1 (175)', '{}'),
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'story_opened', 'S2', '0.1 (175)', '{}'),
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_shown', 'S1', '0.1 (175)',
   '{"photo":"https://example.com/1.jpg","place":"edition","framing":"auto"}'),
  -- The same photo again, after the app started again: counted once.
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_shown', 'S1', '0.1 (175)',
   '{"photo":"https://example.com/1.jpg","place":"edition","framing":"auto"}'),
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_shown', 'S1', '0.1 (175)',
   '{"photo":"https://example.com/1.jpg","place":"story","framing":"auto"}'),
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_shown', 'S2', '0.1 (175)',
   '{"photo":"https://example.com/2.jpg","place":"story","framing":"auto"}'),
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_shown', 'S2', '0.1 (175)',
   '{"photo":"https://example.com/3.jpg","place":"story","framing":"auto"}'),
  -- Framed by hand already: not the app's framing.
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_shown', 'S2', '0.1 (175)',
   '{"photo":"https://example.com/4.jpg","place":"story","framing":"hand"}'),
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_reframed', 'S2', '0.1 (175)',
   '{"photo":"https://example.com/2.jpg","place":"story","app_focus_x":0.5,"app_focus_y":0.5,"app_zoom":0.5,
     "focus_x":0.8,"focus_y":0.9,"zoom":1.0}'),
  -- Put back to the app's framing: not a fix.
  (gen_random_uuid(), '00000000-0000-0000-0000-0000000000a1', now(), 'photo_reframed', 'S2', '0.1 (175)',
   '{"photo":"https://example.com/3.jpg","place":"story","app_focus_x":0.5,"app_focus_y":0.5,"app_zoom":0.5,
     "back_to_app":true}');
do $$ declare r record; begin
  select * into r from reports.framing_trend where build = 175;
  if r.photos_seen <> 4 then raise exception 'FAIL: framing report counted % photos seen, not 4', r.photos_seen; end if;
  if r.photos_framed_by_hand <> 1 then raise exception 'FAIL: framing report hand framings'; end if;
  if r.stories_opened <> 2 then raise exception 'FAIL: framing report stories opened'; end if;
  if r.reframes <> 1 then raise exception 'FAIL: framing report counted % fixes, not 1', r.reframes; end if;
  if r.reframes_per_100_photos <> 25.0 then raise exception 'FAIL: framing report rate %', r.reframes_per_100_photos; end if;
  if r.reframes_per_10_stories <> 5.0 then raise exception 'FAIL: framing report rate per story'; end if;
  if r.median_shift_pct <> 50.0 then raise exception 'FAIL: framing report shift %', r.median_shift_pct; end if;
  if r.median_zoom_change_pct <> 100.0 then raise exception 'FAIL: framing report zoom %', r.median_zoom_change_pct; end if;
end $$;

-- 8. Deleting a reader's user deletes all their data ------------------------
do $$ begin
  if (select reader_id from public.events where id = '10000000-0000-0000-0000-000000000001') <> '00000000-0000-0000-0000-0000000000a1' then
    raise exception 'FAIL: reader B took over an event'; end if;
  delete from auth.users where id = '00000000-0000-0000-0000-0000000000a1';
  if exists (select 1 from public.events) or exists (select 1 from public.readers) or exists (select 1 from public.editions)
     or exists (select 1 from public.edition_stories) then raise exception 'FAIL: data left after the reader was deleted'; end if;
end $$;

-- 9. The story service's copies: only the function (the database's owner) reads and writes them ----------
set role anon;
do $$ begin
  begin perform 1 from stories.copies; raise exception 'FAIL: anon can read the story copies';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.act_as('00000000-0000-0000-0000-0000000000b2'); set role authenticated;
do $$ begin
  begin perform 1 from stories.copies; raise exception 'FAIL: a reader can read the story copies';
  exception when insufficient_privilege then null; end;
  begin insert into stories.copies (address, status) values ('https://www.adn.com/a/2026/12/01/b/', 'missing');
    raise exception 'FAIL: a reader can add a story copy';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
insert into stories.copies (address, status, item) values
  ('https://www.adn.com/alaska-news/2026/01/02/a-made-up-story/', 'ok', '<item></item>'),
  ('https://www.adn.com/politics/2025/03/04/gone/', 'missing', null);
do $$ begin
  begin insert into stories.copies (address, status, item) values ('https://example.com/2026/01/02/x/', 'ok', '<item/>');
    raise exception 'FAIL: a copy of a page that is not an adn.com story';
  exception when check_violation then null; end;
  begin insert into stories.copies (address, status) values ('https://www.adn.com/a/2026/01/02/no-item/', 'ok');
    raise exception 'FAIL: a story copy without its story';
  exception when check_violation then null; end;
  begin insert into stories.copies (address, status) values ('https://www.adn.com/a/2026/01/02/odd/', 'odd');
    raise exception 'FAIL: a story copy with an unknown status';
  exception when check_violation then null; end;
end $$;

select 'All Editions access tests passed';
