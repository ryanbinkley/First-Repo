-- The weekly email's list (migration 19). Run after test_security.sql (it reuses its test people).
\set ON_ERROR_STOP on
set client_min_messages = warning;
create or replace function pg_temp.act_as(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', (select id from auth.users where email = who), 'email', who)::text, false);
  perform set_config('request.headers', '{"x-radar-via":"radar"}', false);
end $$;

-- an editor adds and removes people; addresses must be lower case and look like an email
select pg_temp.act_as('editor@example.com'); set role authenticated;
insert into public.email_recipients (email, name) values ('reader@example.org', 'A reader'), ('second@example.org', '');
do $$ begin
  if (select count(*) from public.email_recipients) <> 2 then raise exception 'FAIL: editor should see the list'; end if;
  begin insert into public.email_recipients (email) values ('Mixed@Example.org'); raise exception 'FAIL: upper case accepted';
  exception when check_violation then null; end;
  begin insert into public.email_recipients (email) values ('not an email'); raise exception 'FAIL: bad address accepted';
  exception when check_violation then null; end;
end $$;
delete from public.email_recipients where email = 'second@example.org';
reset role;
do $$ begin
  if (select count(*) from public.change_log where table_name = 'email_recipients') <> 3 then raise exception 'FAIL: changes should be logged'; end if;
end $$;

-- a viewer can't see or change it (the list is only for people who publish)
select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ begin
  if (select count(*) from public.email_recipients) <> 0 then raise exception 'FAIL: viewer saw the list'; end if;
  begin insert into public.email_recipients (email) values ('sneaky@example.org'); raise exception 'FAIL: viewer added to the list';
  exception when insufficient_privilege then null; end;
  delete from public.email_recipients;
end $$;
reset role;
select pg_temp.act_as('stranger@example.com'); set role authenticated;
do $$ begin
  if (select count(*) from public.email_recipients) <> 0 then raise exception 'FAIL: non-member saw the list'; end if;
end $$;
reset role;
set role anon;
do $$ begin
  begin perform 1 from public.email_recipients; raise exception 'FAIL: anon read the list';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
do $$ begin
  if (select count(*) from public.email_recipients) <> 1 then raise exception 'FAIL: viewer delete should change nothing'; end if;
end $$;
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null

-- the published month-end outlook: editors save (and re-save) it, members read it, viewers can't write it
select pg_temp.act_as('editor@example.com'); set role authenticated;
insert into public.outlook_snapshots (as_of, period, label, month_end, expected, low, high, chance_below)
  values ('2030-01-04', '2030-2', 'Feb 2030', '2030-02-22', 300000, 250000, 350000, 0.02);
insert into public.outlook_snapshots (as_of, period, label, month_end, expected) values ('2030-01-04', '2030-2', 'Feb 2030', '2030-02-22', 310000)
  on conflict (as_of, period) do update set expected = excluded.expected;
reset role;
select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ begin
  if (select expected from public.outlook_snapshots where as_of = '2030-01-04') <> 310000 then raise exception 'FAIL: viewer should read the re-saved outlook'; end if;
  begin insert into public.outlook_snapshots (as_of, period, label, month_end, expected) values ('2030-01-11', '2030-2', 'x', '2030-02-22', 1);
    raise exception 'FAIL: viewer saved an outlook';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select pg_temp.act_as('stranger@example.com'); set role authenticated;
do $$ begin
  if (select count(*) from public.outlook_snapshots) <> 0 then raise exception 'FAIL: non-member read the outlook'; end if;
end $$;
reset role;
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
