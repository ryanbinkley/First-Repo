-- Last week's projections (migration 18). Run after test_security.sql (it reuses its test people).
\set ON_ERROR_STOP on
set client_min_messages = warning;
create or replace function pg_temp.act_as(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', (select id from auth.users where email = who), 'email', who)::text, false);
  perform set_config('request.headers', '{"x-radar-via":"radar"}', false);
end $$;

-- two plan copies for the same week (the later one counts) and one of Radar's
do $$ declare a uuid; b uuid; m uuid; l1 uuid := (select id from forecast_lines order by key limit 1);
                l2 uuid := (select id from forecast_lines order by key offset 1 limit 1); begin
  insert into forecast_snapshots (as_of, starting_cash, kind, taken_at) values ('2030-01-04', 100, 'plan', now() - interval '1 day') returning id into a;
  insert into forecast_snapshots (as_of, starting_cash, kind, taken_at) values ('2030-01-04', 200, 'plan', now()) returning id into b;
  insert into forecast_snapshots (as_of, starting_cash, kind, taken_at) values ('2030-01-04', 200, 'machine', now()) returning id into m;
  insert into forecast_snapshot_values values (a, l1, '2030-01-11', 1), (b, l1, '2030-01-11', 5), (b, l2, '2030-01-11', 6), (b, l1, '2030-01-18', 7),
                                              (m, l1, '2030-01-11', 9);
end $$;

select pg_temp.act_as('viewer@example.com'); set role authenticated;
do $$ declare v jsonb := public.projection_snapshot('2030-01-04'); begin
  if (v -> 'plan' ->> 'startingCash')::numeric <> 200 or jsonb_array_length(v -> 'plan' -> 'rows') <> 3 then raise exception 'FAIL: plan copy %', v; end if;
  if (v -> 'machine' ->> 'startingCash')::numeric <> 200 or (v -> 'machine' -> 'rows' -> 0 ->> 2)::numeric <> 9 then raise exception 'FAIL: Radar copy %', v; end if;
  if public.projection_snapshot('2030-02-01') <> '{}'::jsonb then raise exception 'FAIL: a week with no copy should be empty'; end if;
end $$;
reset role;
select pg_temp.act_as('stranger@example.com'); set role authenticated;
do $$ begin
  begin perform public.projection_snapshot('2030-01-04'); raise exception 'FAIL: non-member read projections';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
set role anon;
do $$ begin
  begin perform public.projection_snapshot('2030-01-04'); raise exception 'FAIL: anon read projections';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select set_config('request.jwt.claims', '', false), set_config('request.headers', '', false) \g /dev/null
select 'ALL PROJECTION TESTS PASSED' as result;
