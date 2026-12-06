-- Last week's projections, yours and Radar's, for the "vs. last week" lines on Radar's summary boxes.
-- Radar saves both at every roll-forward (forecast_snapshots, kind 'plan' and 'machine'); this hands the
-- latest of each for one week to members. Read-only; nothing new is stored.

create function public.projection_snapshot(p_as_of date) returns jsonb
  language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not public.is_member() then raise exception 'Members only' using errcode = '42501'; end if;
  select coalesce(jsonb_object_agg(s.kind, jsonb_build_object(
           'startingCash', s.starting_cash,
           'rows', (select coalesce(jsonb_agg(jsonb_build_array(fv.week_ending, l.key, fv.amount) order by fv.week_ending, l.key), '[]')
                      from forecast_snapshot_values fv join forecast_lines l on l.id = fv.line_id
                     where fv.snapshot_id = s.id))), '{}')
    into v
    from (select distinct on (kind) id, kind, starting_cash from forecast_snapshots
           where as_of = p_as_of order by kind, taken_at desc) s;
  return v;
end $$;
revoke all on function public.projection_snapshot(date) from public, anon;
grant execute on function public.projection_snapshot(date) to authenticated;
