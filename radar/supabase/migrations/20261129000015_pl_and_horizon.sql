-- Income statements by period (actual + budget, group totals only) for the month-end outlook.
-- Each year says how its periods run: '544' (5-4-4 weeks per quarter, through 2026) or 'monthly' (calendar months, from 2027).

create table public.pl_years (
  year       int primary key check (year between 2000 and 2100),
  calendar   text not null check (calendar in ('544', 'monthly')),
  file_name  text not null default '',
  sha256     text not null default '',
  loaded_by  uuid default auth.uid(),
  loaded_at  timestamptz not null default now()
);
create table public.pl_values (
  year    int not null references public.pl_years (year) on delete cascade,
  period  int not null check (period between 1 and 12),
  kind    text not null check (kind in ('act', 'bud')),
  grp     text not null check (grp in ('rev_circ', 'rev_other', 'rev_events', 'payroll', 'benefits', 'other_exp', 'da', 'net')),
  amount  numeric(14,2) not null,
  primary key (year, period, kind, grp)
);
alter table public.pl_years enable row level security;
alter table public.pl_values enable row level security;
create policy read on public.pl_years  for select to authenticated using (public.is_member());
create policy read on public.pl_values for select to authenticated using (public.is_member());
grant select on public.pl_years, public.pl_values to authenticated;     -- written only through load_pl()
create trigger audit after insert or update or delete on public.pl_years for each row execute function public.log_change('year', 'calendar');

-- Replace one year's figures (a new export of the same year supersedes the old one).
create function public.load_pl(p_year int, p_calendar text, p_file jsonb, p_values jsonb) returns jsonb
  language plpgsql security definer set search_path = public as $$
declare v_n int;
begin
  if not public.can_edit() then raise exception 'Only Radar editors can load income statements' using errcode = '42501'; end if;
  if jsonb_typeof(p_values) <> 'array' or jsonb_array_length(p_values) = 0 then raise exception 'No figures in that file'; end if;
  perform public.set_via('pl-load');
  insert into pl_years (year, calendar, file_name, sha256) values (p_year, p_calendar, coalesce(p_file ->> 'name', ''), coalesce(p_file ->> 'sha256', ''))
  on conflict (year) do update set calendar = excluded.calendar, file_name = excluded.file_name, sha256 = excluded.sha256,
    loaded_by = auth.uid(), loaded_at = now();
  delete from pl_values where year = p_year;
  insert into pl_values (year, period, kind, grp, amount)
  select p_year, (v ->> 0)::int, v ->> 1, v ->> 2, round((v ->> 3)::numeric, 2) from jsonb_array_elements(p_values) v;
  get diagnostics v_n = row_count;
  return jsonb_build_object('year', p_year, 'values', v_n);
end $$;

create function public.pl_bundle() returns jsonb
  language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_member() then raise exception 'Members only' using errcode = '42501'; end if;
  return jsonb_build_object(
    'years', coalesce((select jsonb_agg(jsonb_build_object('year', year, 'calendar', calendar, 'file', file_name, 'at', loaded_at) order by year) from pl_years), '[]'),
    'values', coalesce((select jsonb_agg(jsonb_build_array(year, period, kind, grp, amount)) from pl_values), '[]'));
end $$;
revoke all on function public.load_pl(int, text, jsonb, jsonb), public.pl_bundle() from public, anon;
grant execute on function public.load_pl(int, text, jsonb, jsonb), public.pl_bundle() to authenticated;

create view reporting.pl_by_period as
  select y.year, y.calendar, v.period, v.kind, v.grp, v.amount from public.pl_values v join public.pl_years y using (year);
grant select on reporting.pl_by_period to radar_readonly, radar_hub;
