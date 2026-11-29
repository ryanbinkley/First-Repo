-- Sorting rules can require a minimum amount (e.g. event-registration deposits of $5,000 or more),
-- and each week can carry the circulation total from the circulation system's weekly cash report.

alter table public.import_rules add column min_amount numeric(14,2) check (min_amount is null or min_amount >= 0);
alter table public.week_closes add column circ_reported numeric(14,2);

create or replace function public.radar_state() returns jsonb
  language sql stable security invoker set search_path = public as $$
with st as (select * from settings where id = 1),
ln as (select * from forecast_lines where archived_at is null),
lw as (select * from week_closes where week_ending <= (select as_of from st) order by week_ending desc limit 1),
lw_snap as (
  select id from forecast_snapshots
   where as_of = (select week_ending - 7 from lw) and kind = 'plan'
   order by taken_at desc limit 1),
lw_rows as (
  select l.key,
         jsonb_build_object('forecast', coalesce(v.amount, 0), 'actual', a.amount) as row
    from ln l
    left join forecast_snapshot_values v on v.line_id = l.id and v.snapshot_id = (select id from lw_snap)
                                         and v.week_ending = (select week_ending from lw)
    left join weekly_actuals a on a.line_id = l.id and a.week_ending = (select week_ending from lw)
   where v.amount is not null or a.amount is not null)
select jsonb_build_object(
  'company',      st.company,
  'asOf',         st.as_of,
  'startingCash', st.starting_cash,
  'minCash',      st.min_cash,
  'flagMin',      st.flag_min,
  'weeks',        st.weeks,
  'osChecks',     st.os_checks,
  'updatedAt',    coalesce((select max(at) from change_log), st.updated_at),
  'lines', coalesce((
    select jsonb_agg(
             jsonb_strip_nulls(jsonb_build_object(
               'id', l.key, 'name', l.name, 'kind', l.kind, 'note', l.note,
               'rule', coalesce((select schedule_json(s) from line_schedules s where s.line_id = l.id and s.effective_from is null),
                                '{"freq":"none","amount":0}'::jsonb),
               'changes', (select jsonb_agg(jsonb_build_object('from', s.effective_from, 'rule', schedule_json(s)) order by s.effective_from)
                             from line_schedules s where s.line_id = l.id and s.effective_from is not null)))
             order by l.sort_order, l.created_at)
      from ln l), '[]'::jsonb),
  'overrides', coalesce((
    select jsonb_object_agg(k, o) from (
      select l.key as k, jsonb_object_agg(w.week_ending, w.amount) as o
        from week_overrides w join ln l on l.id = w.line_id group by l.key) x), '{}'::jsonb),
  'oneTime', coalesce((
    select jsonb_agg(jsonb_build_object('id', i.id, 'date', i.item_date, 'lineId', l.key,
                                        'description', i.description, 'amount', i.amount) order by i.item_date)
      from one_time_items i join ln l on l.id = i.line_id), '[]'::jsonb),
  'importRules', coalesce((
    select jsonb_agg(jsonb_build_object('id', r.id, 'match', r.match_text, 'dir', r.direction,
                                        'account', coalesce(r.account_last4, ''), 'min', r.min_amount,
                                        'lineId', case when r.action = 'ignore' then 'ignore' else l.key end)
                     order by r.priority)
      from import_rules r left join forecast_lines l on l.id = r.line_id), '[]'::jsonb),
  'lastWeek', (
    select jsonb_build_object('weekEnding', lw.week_ending, 'startCash', lw.start_cash,
                              'osStart', lw.os_checks_start, 'circReported', lw.circ_reported,
                              'rows', coalesce((select jsonb_object_agg(key, row) from lw_rows), '{}'::jsonb))
      from lw))
from st
$$;

create or replace function public.save_radar(p_ops jsonb) returns jsonb
  language plpgsql security invoker set search_path = public as $$
declare
  op jsonb; r jsonb; v_line uuid; v_snap uuid; n int := 0;
begin
  if not public.can_edit() then
    raise exception 'Only Radar editors can make changes' using errcode = '42501';
  end if;
  perform public.set_via('radar');

  for op in select value from jsonb_array_elements(p_ops) loop
    n := n + 1;
    case op ->> 't'
    when 'settings' then
      insert into settings (id, company, as_of, starting_cash, min_cash, flag_min, os_checks, weeks)
      values (1, coalesce(op ->> 'company', ''), (op ->> 'asOf')::date, (op ->> 'startingCash')::numeric,
              coalesce((op ->> 'minCash')::numeric, 150000), coalesce((op ->> 'flagMin')::numeric, 10000),
              coalesce((op ->> 'osChecks')::numeric, 0), coalesce((op ->> 'weeks')::smallint, 13))
      on conflict (id) do update set company = excluded.company, as_of = excluded.as_of,
        starting_cash = excluded.starting_cash, min_cash = excluded.min_cash, flag_min = excluded.flag_min,
        os_checks = excluded.os_checks, weeks = excluded.weeks;

    when 'line' then
      insert into forecast_lines (key, name, kind, sort_order, note)
      values (op ->> 'key', op ->> 'name', op ->> 'kind', coalesce((op ->> 'sort')::int, 0), coalesce(op ->> 'note', ''))
      on conflict (key) do update set name = excluded.name, kind = excluded.kind,
        sort_order = excluded.sort_order, note = excluded.note, archived_at = null;

    when 'line_archive' then  -- lines are archived, never deleted, so history keeps its labels
      update forecast_lines set archived_at = now() where key = op ->> 'key';

    when 'schedule' then
      v_line := line_id_of(op ->> 'key'); r := op -> 'rule';
      insert into line_schedules (line_id, effective_from, freq, amount, anchor, day_of_month, last_week, months, shift_weeks)
      values (v_line, (op ->> 'from')::date, r ->> 'freq', coalesce((r ->> 'amount')::numeric, 0),
              case when r ->> 'freq' = 'biweekly' then (r ->> 'anchor')::date end,
              case when r ->> 'freq' = 'monthly' and r ->> 'day' <> 'last' then (r ->> 'day')::smallint end,
              r ->> 'freq' = 'monthly' and r ->> 'day' = 'last',
              coalesce((select array_agg(x::smallint) from jsonb_array_elements_text(r -> 'months') x), '{}'),
              coalesce((r ->> 'shift')::smallint, 0))
      on conflict on constraint line_schedules_line_id_effective_from_key do update set
        freq = excluded.freq, amount = excluded.amount, anchor = excluded.anchor, day_of_month = excluded.day_of_month,
        last_week = excluded.last_week, months = excluded.months, shift_weeks = excluded.shift_weeks;

    when 'schedule_delete' then
      delete from line_schedules where line_id = line_id_of(op ->> 'key')
        and effective_from is not distinct from (op ->> 'from')::date;

    when 'override' then
      insert into week_overrides (line_id, week_ending, amount)
      values (line_id_of(op ->> 'key'), (op ->> 'week')::date, (op ->> 'amount')::numeric)
      on conflict (line_id, week_ending) do update set amount = excluded.amount;

    when 'override_delete' then
      delete from week_overrides where line_id = line_id_of(op ->> 'key') and week_ending = (op ->> 'week')::date;

    when 'one' then
      insert into one_time_items (id, line_id, item_date, description, amount)
      values ((op ->> 'id')::uuid, line_id_of(op ->> 'key'), (op ->> 'date')::date,
              coalesce(op ->> 'description', ''), (op ->> 'amount')::numeric)
      on conflict (id) do update set line_id = excluded.line_id, item_date = excluded.item_date,
        description = excluded.description, amount = excluded.amount;

    when 'one_delete' then
      delete from one_time_items where id = (op ->> 'id')::uuid;

    when 'rule' then
      insert into import_rules (id, priority, match_text, direction, account_last4, action, line_id, min_amount)
      values ((op ->> 'id')::uuid, (op ->> 'priority')::int, coalesce(op ->> 'match', ''), coalesce(op ->> 'dir', 'any'),
              nullif(op ->> 'account', ''),
              case when op ->> 'line' = 'ignore' then 'ignore' else 'categorize' end,
              case when op ->> 'line' in ('ignore', '') or op ->> 'line' is null then null else line_id_of(op ->> 'line') end,
              nullif(op ->> 'min', '')::numeric)
      on conflict (id) do update set priority = excluded.priority, match_text = excluded.match_text,
        direction = excluded.direction, account_last4 = excluded.account_last4, action = excluded.action,
        line_id = excluded.line_id, min_amount = excluded.min_amount;

    when 'rule_delete' then
      delete from import_rules where id = (op ->> 'id')::uuid;

    when 'week' then
      insert into week_closes (week_ending, start_cash, os_checks_start, os_checks_end, circ_reported)
      values ((op ->> 'week')::date, (op ->> 'startCash')::numeric,
              coalesce((op ->> 'osStart')::numeric, 0), coalesce((op ->> 'osEnd')::numeric, 0), nullif(op ->> 'circ', '')::numeric)
      on conflict (week_ending) do update set start_cash = excluded.start_cash,
        os_checks_start = excluded.os_checks_start, os_checks_end = excluded.os_checks_end, circ_reported = excluded.circ_reported;

    when 'actual' then
      insert into weekly_actuals (week_ending, line_id, amount, source)
      values ((op ->> 'week')::date, line_id_of(op ->> 'key'), (op ->> 'amount')::numeric, coalesce(op ->> 'source', 'manual'))
      on conflict (week_ending, line_id) do update set amount = excluded.amount, source = excluded.source;

    when 'actual_delete' then
      delete from weekly_actuals where week_ending = (op ->> 'week')::date and line_id = line_id_of(op ->> 'key');

    when 'snapshot' then
      insert into forecast_snapshots (as_of, starting_cash, reason, kind)
      values ((op ->> 'asOf')::date, (op ->> 'startingCash')::numeric, coalesce(op ->> 'reason', 'weekly roll-forward'), coalesce(op ->> 'kind', 'plan'))
      returning id into v_snap;
      insert into forecast_snapshot_values (snapshot_id, line_id, week_ending, amount)
      select v_snap, line_id_of(v ->> 'key'), (v ->> 'week')::date, (v ->> 'amount')::numeric
        from jsonb_array_elements(op -> 'values') v;

    else
      raise exception 'Unknown change type "%"', op ->> 't';
    end case;
  end loop;

  return jsonb_build_object('applied', n, 'updatedAt', (select max(at) from change_log));
end $$;
