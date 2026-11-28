-- Cash trail: the last N closed weeks for the cash scan chart.
-- For each week: actual ending cash, and what the plan and Radar said that week would end at,
-- one week before (and the plan four weeks before).

create function public.cash_trail(p_weeks int default 13) returns jsonb
  language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not public.is_member() then raise exception 'Members only' using errcode = '42501'; end if;
  with act as (
    select c.week_ending,
           c.start_cash + sum(case when l.kind = 'in' then a.amount when l.kind = 'out' then -a.amount else 0 end) as a_end
      from week_closes c join weekly_actuals a on a.week_ending = c.week_ending join forecast_lines l on l.id = a.line_id
     group by c.week_ending, c.start_cash
     order by c.week_ending desc
     limit greatest(1, least(coalesce(p_weeks, 13), 52))
  ),
  snap as (
    select distinct on (as_of, kind) id, as_of, kind, starting_cash from forecast_snapshots
     where as_of >= (select min(week_ending) from act) - 28
     order by as_of, kind, taken_at desc
  ),
  fv as (
    select s.id, s.kind, s.as_of, s.starting_cash, v.week_ending,
           sum(case when l.kind = 'in' then v.amount when l.kind = 'out' then -v.amount else 0 end) as net
      from snap s join forecast_snapshot_values v on v.snapshot_id = s.id join forecast_lines l on l.id = v.line_id
     group by s.id, s.kind, s.as_of, s.starting_cash, v.week_ending
  ),
  fe as (
    select kind, as_of, week_ending, starting_cash + sum(net) over (partition by id order by week_ending) as f_end from fv
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'week', a.week_ending,
           'actual', round(a.a_end, 2),
           'plan',  (select round(f_end, 2) from fe where kind = 'plan'    and fe.week_ending = a.week_ending and as_of = a.week_ending - 7),
           'radar', (select round(f_end, 2) from fe where kind = 'machine' and fe.week_ending = a.week_ending and as_of = a.week_ending - 7),
           'plan4', (select round(f_end, 2) from fe where kind = 'plan'    and fe.week_ending = a.week_ending and as_of = a.week_ending - 28))
         order by a.week_ending), '[]')
    into v from act a;
  return v;
end $$;
revoke all on function public.cash_trail(int) from public, anon;
grant execute on function public.cash_trail(int) to authenticated;
