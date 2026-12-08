-- "Weeks of each fiscal period" schedules (migration 20). Run after test_security.sql (it reuses its test people).
\set ON_ERROR_STOP on
set client_min_messages = warning;
create or replace function pg_temp.act_as(who text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', (select id from auth.users where email = who), 'email', who)::text, false);
  perform set_config('request.headers', '{"x-radar-via":"radar"}', false);
end $$;

-- an editor saves one the way the browser does (week numbers sent as "months"); Radar reads it back as "weeks"
select pg_temp.act_as('editor@example.com'); set role authenticated;
do $$ begin perform public.save_radar('[
  {"t":"line","key":"t_carriers","name":"Test carriers","kind":"out","note":"","sort":999},
  {"t":"schedule","key":"t_carriers","from":null,"rule":{"freq":"period","amount":14000,"weeks":[1,3],"months":[1,3]}},
  {"t":"schedule","key":"t_carriers","from":"2027-06-04","rule":{"freq":"period","amount":15000,"weeks":[2],"months":[2],"shift":1}}
]'::jsonb); end $$;
do $$ declare l jsonb; begin
  select x into l from jsonb_array_elements(public.radar_state() -> 'lines') x where x ->> 'id' = 't_carriers';
  if l -> 'rule' <> '{"freq":"period","amount":14000,"weeks":[1,3]}'::jsonb then raise exception 'FAIL: rule read back as %', l -> 'rule'; end if;
  if l -> 'changes' -> 0 -> 'rule' <> '{"freq":"period","amount":15000,"weeks":[2],"shift":1}'::jsonb then
    raise exception 'FAIL: change read back as %', l -> 'changes'; end if;
end $$;

-- week numbers must be 1-5 and there must be at least one
do $$ begin
  begin perform public.save_radar('[{"t":"schedule","key":"t_carriers","from":"2027-07-02","rule":{"freq":"period","amount":1,"months":[]}}]');
    raise exception 'FAIL: period schedule without weeks accepted';
  exception when check_violation then null; end;
  begin perform public.save_radar('[{"t":"schedule","key":"t_carriers","from":"2027-07-02","rule":{"freq":"period","amount":1,"months":[6]}}]');
    raise exception 'FAIL: week 6 accepted';
  exception when check_violation then null; end;
  begin perform public.save_radar('[{"t":"schedule","key":"t_carriers","from":"2027-07-02","rule":{"freq":"fortnightly","amount":1}}]');
    raise exception 'FAIL: unknown schedule type accepted';
  exception when check_violation then null; end;
end $$;
reset role;

-- monthly schedules still read back months, not weeks; reporting shows the weeks in their own column
do $$ begin
  if exists (select 1 from jsonb_array_elements(public.radar_state() -> 'lines') x
              where x -> 'rule' ->> 'freq' = 'monthly' and (x -> 'rule' ? 'weeks')) then raise exception 'FAIL: monthly rule has weeks'; end if;
  if (select period_weeks from reporting.line_schedules where line_key = 't_carriers' and effective_from is null) <> '{1,3}'::smallint[]
     or (select months from reporting.line_schedules where line_key = 't_carriers' and effective_from is null) <> '{}'::smallint[] then
    raise exception 'FAIL: reporting view'; end if;
end $$;

-- tidy up so later tests see the sample data as loaded
do $$ begin perform set_config('app.via', 'test', false); end $$;
delete from public.line_schedules where line_id = (select id from public.forecast_lines where key = 't_carriers');
delete from public.forecast_lines where key = 't_carriers';
\echo 'fiscal period schedules: all checks passed'
