-- A schedule that follows the fiscal calendar: "weeks 1 and 3 of each fiscal period" (e.g. carrier checks).
-- Every-other-week schedules drift after each 5-week period; this one restarts at the top of every period.
-- The week numbers (1-5) are kept in line_schedules.months, so save_radar needs no change: the browser sends
-- them as "months" and radar_state() hands them back as "weeks".

alter table public.line_schedules drop constraint if exists line_schedules_freq_check;
alter table public.line_schedules add constraint line_schedules_freq_check
  check (freq in ('weekly', 'biweekly', 'monthly', 'period', 'none'));
alter table public.line_schedules add constraint period_needs_weeks
  check (freq <> 'period' or (cardinality(months) > 0 and months <@ array[1,2,3,4,5]::smallint[]));
comment on column public.line_schedules.months is
  'monthly: limit to these months (empty = every month). period: the weeks of each fiscal period it is paid (1-5).';

create or replace function public.schedule_json(s public.line_schedules) returns jsonb
  language sql immutable as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'freq',   s.freq,
    'amount', s.amount,
    'anchor', case when s.freq = 'biweekly' then s.anchor end,
    'day',    case when s.freq = 'monthly' then case when s.last_week then to_jsonb('last'::text) else to_jsonb(s.day_of_month) end end,
    'months', case when s.freq = 'monthly' then to_jsonb(s.months) end,
    'weeks',  case when s.freq = 'period' then to_jsonb(s.months) end,
    'shift',  nullif(s.shift_weeks, 0)))
$$;

-- reporting: show the period weeks in their own column rather than as months
create or replace view reporting.line_schedules as
  select l.key as line_key, l.name as line_name, s.effective_from, s.freq, s.amount, s.anchor,
         s.day_of_month, s.last_week, case when s.freq = 'period' then '{}'::smallint[] else s.months end as months,
         s.shift_weeks, case when s.freq = 'period' then s.months end as period_weeks
    from public.line_schedules s join public.forecast_lines l on l.id = s.line_id;
