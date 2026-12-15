-- Sending from Radar's own address (migration 21). Run after test_security.sql and test_email_list.sql
-- (it reuses their test people and the email list's reader@example.org).
\set ON_ERROR_STOP on
set client_min_messages = warning;
create or replace function pg_temp.act_as(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', (select id from auth.users where email = who), 'email', who)::text, false);
  perform set_config('request.headers', '{"x-radar-via":"radar"}', false);
end $$;
create or replace function pg_temp.uid(who text) returns uuid language sql as $$ select id from auth.users where email = who $$;

-- Before connecting: members see "not connected"; strangers and the public can't ask
select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ begin
  if public.email_sender_status() <> '{"connected": false}'::jsonb then raise exception 'FAIL: should start not connected'; end if;
end $$;
reset role;
select pg_temp.act_as('stranger@example.com'); set role authenticated;
do $$ begin
  begin perform public.email_sender_status(); raise exception 'FAIL: non-member read the status';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
set role anon;
do $$ begin
  begin perform public.email_sender_status(); raise exception 'FAIL: anon read the status';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- Nobody signed in can reach the private schema: not editors, admins, the API's own roles or the hub
do $$ declare r text; begin
  foreach r in array array['anon', 'authenticated', 'service_role', 'radar_readonly', 'radar_hub'] loop
    if has_schema_privilege(r, 'radar_private', 'usage') then raise exception 'FAIL: % can use radar_private', r; end if;
    if has_table_privilege(r, 'radar_private.mail_sender', 'select') then raise exception 'FAIL: % can read the token table', r; end if;
    if has_function_privilege(r, 'radar_private.mail_for_send(uuid, text[])', 'execute') then raise exception 'FAIL: % can call mail_for_send', r; end if;
    if has_function_privilege(r, 'radar_private.mail_save(uuid, text, text, text)', 'execute') then raise exception 'FAIL: % can call mail_save', r; end if;
  end loop;
end $$;
select pg_temp.act_as('admin@example.com'); set role authenticated;
do $$ begin
  begin perform 1 from radar_private.mail_sender; raise exception 'FAIL: admin read the token table directly';
  exception when insufficient_privilege then null; end;
  begin perform radar_private.mail_start(auth.uid()); raise exception 'FAIL: admin called the server function directly';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- Connecting (as the Edge Function, i.e. the database owner): only admins can start; a link works once
do $$ declare s text; s2 text; v_by uuid; begin
  begin perform radar_private.mail_start(pg_temp.uid('editor@example.com')); raise exception 'FAIL: editor started a connection';
  exception when insufficient_privilege then null; end;
  s := radar_private.mail_start(pg_temp.uid('admin@example.com'));
  if length(s) < 60 then raise exception 'FAIL: link code too short: %', s; end if;
  s2 := radar_private.mail_start(pg_temp.uid('admin@example.com'));
  if s = s2 then raise exception 'FAIL: link codes repeat'; end if;
  begin perform radar_private.mail_take('not-a-code'); raise exception 'FAIL: unknown code accepted';
  exception when invalid_parameter_value then null; end;
  if radar_private.mail_take(s, false) <> pg_temp.uid('admin@example.com') then raise exception 'FAIL: check should return the starter'; end if;
  v_by := radar_private.mail_take(s);   -- checking didn't use it up
  if v_by <> pg_temp.uid('admin@example.com') then raise exception 'FAIL: wrong starter'; end if;
  begin perform radar_private.mail_take(s); raise exception 'FAIL: code used twice';
  exception when invalid_parameter_value then null; end;
  begin perform radar_private.mail_take(s, false); raise exception 'FAIL: used code passes the check';
  exception when invalid_parameter_value then null; end;
  update radar_private.mail_connect_links set expires_at = now() - interval '1 minute' where state = s2;
  begin perform radar_private.mail_take(s2); raise exception 'FAIL: expired code accepted';
  exception when invalid_parameter_value then null; end;
  begin perform radar_private.mail_save(v_by, 'radar@example.com', '', 'x'); raise exception 'FAIL: empty token saved';
  exception when invalid_parameter_value then null; end;
  perform radar_private.mail_save(v_by, 'Radar@Example.com', 'refresh-token-1', 'https://www.googleapis.com/auth/gmail.send');
end $$;
-- the change log says who connected which address, never the token
do $$ begin
  if not exists (select 1 from public.change_log where table_name = 'mail_sender' and action = 'insert' and new_row ->> 'email' = 'radar@example.com'
                   and user_email = 'admin@example.com') then raise exception 'FAIL: connection not logged'; end if;
  if exists (select 1 from public.change_log where coalesce(new_row::text, '') || coalesce(old_row::text, '') || coalesce(changed::text, '') like '%refresh-token%')
    then raise exception 'FAIL: token written to the change log'; end if;
end $$;
select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ declare j jsonb := public.email_sender_status(); begin
  if not (j ->> 'connected')::boolean or j ->> 'email' <> 'radar@example.com' or j ->> 'connectedBy' <> 'admin@example.com' then raise exception 'FAIL: status %', j; end if;
  if j::text like '%refresh%' then raise exception 'FAIL: status shows the token'; end if;
end $$;
reset role;

-- Sending: editors and admins only; every recipient must be a Radar user or on the email list
do $$ declare r record; begin
  begin perform radar_private.mail_for_send(pg_temp.uid('viewer@example.com'), array['editor@example.com']); raise exception 'FAIL: viewer may send';
  exception when insufficient_privilege then null; end;
  begin perform radar_private.mail_for_send(pg_temp.uid('stranger@example.com'), array['editor@example.com']); raise exception 'FAIL: stranger may send';
  exception when insufficient_privilege then null; end;
  begin perform radar_private.mail_for_send(pg_temp.uid('editor@example.com'), array[]::text[]); raise exception 'FAIL: no recipients accepted';
  exception when invalid_parameter_value then null; end;
  begin perform radar_private.mail_for_send(pg_temp.uid('editor@example.com'), array['viewer@example.com', 'outsider@example.net']);
    raise exception 'FAIL: unknown recipient accepted';
  exception when invalid_parameter_value then
    if sqlerrm not like '%outsider@example.net%' or sqlerrm like '%viewer@%' then raise exception 'FAIL: message should name only the unknown address: %', sqlerrm; end if;
  end;
  select * into r from radar_private.mail_for_send(pg_temp.uid('editor@example.com'), array['Viewer@Example.com', 'reader@example.org', 'admin@example.com']);
  if r.sender <> 'radar@example.com' or r.refresh_token <> 'refresh-token-1' or r.sent_by_email <> 'editor@example.com' then raise exception 'FAIL: send details %', r; end if;
  perform radar_private.mail_log(pg_temp.uid('editor@example.com'), 'editor@example.com', 'radar@example.com', array['viewer@example.com'], 'Radar · week', '2030-01-04', 'g-1', null);
end $$;

-- The send log: editors read it, viewers don't, nobody can change it
select pg_temp.act_as('editor@example.com'); set role authenticated;
do $$ begin
  if (select count(*) from public.email_sends) <> 1 then raise exception 'FAIL: editor should see the send log'; end if;
  begin insert into public.email_sends (recipients) values ('{x@example.com}'); raise exception 'FAIL: editor wrote the send log';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ begin
  if (select count(*) from public.email_sends) <> 0 then raise exception 'FAIL: viewer saw the send log'; end if;
end $$;
reset role;
do $$ begin
  begin update public.email_sends set subject = 'x'; raise exception 'FAIL: send log changed';
  exception when raise_exception then if sqlerrm not like '%append-only%' then raise; end if; end;
end $$;

-- At most 10 sends an hour
do $$ begin
  for i in 1..9 loop perform radar_private.mail_log(null, 'editor@example.com', 'radar@example.com', array['viewer@example.com'], 's', null, 'g', null); end loop;
  begin perform radar_private.mail_for_send(pg_temp.uid('editor@example.com'), array['viewer@example.com']); raise exception 'FAIL: 11th send allowed';
  exception when program_limit_exceeded then null; end;
  set session_replication_role = replica;   -- test only: age the log so the limit clears (bypasses the append-only trigger)
  update public.email_sends set sent_at = sent_at - interval '2 hours';
  set session_replication_role = origin;
  perform radar_private.mail_for_send(pg_temp.uid('editor@example.com'), array['viewer@example.com']);
end $$;

-- Google refuses the token: sending stops until an admin connects again
do $$ begin
  perform radar_private.mail_broken('Google refused Radar''s access (invalid_grant)');
  begin perform radar_private.mail_for_send(pg_temp.uid('editor@example.com'), array['viewer@example.com']); raise exception 'FAIL: sent with a refused token';
  exception when object_not_in_prerequisite_state then null; end;
end $$;
select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ declare j jsonb := public.email_sender_status(); begin
  if (j ->> 'connected')::boolean or j ->> 'problem' not like 'Google refused%' then raise exception 'FAIL: status after refusal %', j; end if;
end $$;
-- only an admin can disconnect
do $$ begin
  begin perform public.email_sender_disconnect(); raise exception 'FAIL: viewer disconnected';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.act_as('editor@example.com'); set role authenticated;
do $$ begin
  begin perform public.email_sender_disconnect(); raise exception 'FAIL: editor disconnected';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.act_as('admin@example.com'); set role authenticated;
select public.email_sender_disconnect() \g /dev/null
do $$ begin
  if public.email_sender_status() <> '{"connected": false}'::jsonb then raise exception 'FAIL: still connected after disconnect'; end if;
end $$;
reset role;
do $$ begin
  if not exists (select 1 from public.change_log where table_name = 'mail_sender' and action = 'delete' and user_email = 'admin@example.com') then
    raise exception 'FAIL: disconnect not logged'; end if;
end $$;

-- a link made by someone who is no longer an admin doesn't work
do $$ declare s text; begin
  s := radar_private.mail_start(pg_temp.uid('admin@example.com'));
  update public.members set role = 'editor' where email = 'admin@example.com';
  begin perform radar_private.mail_take(s); raise exception 'FAIL: link from a former admin worked';
  exception when insufficient_privilege then null; end;
  update public.members set role = 'admin' where email = 'admin@example.com';
end $$;

-- clean up
set session_replication_role = replica;
delete from public.email_sends;
set session_replication_role = origin;
delete from radar_private.mail_connect_links;
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
\echo 'email sending: all tests passed'
