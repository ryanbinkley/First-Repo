-- Flight Plan: the rolling budget, a companion to Radar in the same project, with the same members and roles.
-- Same rules as Radar: money is numeric(14,2); every change goes to change_log; access is by membership.
--   viewer  reads everything
--   editor  edits the current plan (values, boosters, suggestions), writes logbook entries, loads income statements,
--           and maps account lines to categories while the categories are still open
--   admin   also locks a quarter's flight plan, locks a year's plan of record (once), and locks the categories
-- Frozen things: the logbook (append-only), every locked flight plan / plan of record and its values.

-- =====================================================================
-- Settings, categories, account lines
-- =====================================================================
create table public.fp_settings (
  id                    smallint primary key default 1 check (id = 1),
  session               text not null default '' check (session = '' or session ~ '^\d{4}-Q[1-4]$'),  -- session being prepared
  actuals_through_year  int,
  actuals_through       int check (actuals_through between 1 and 12),   -- last period with actuals loaded
  categories_locked_at  timestamptz,
  updated_at            timestamptz not null default now()
);
insert into public.fp_settings (id) values (1);

create table public.fp_categories (
  code        text primary key check (code ~ '^[A-Z][A-Z0-9-]{1,23}$'),
  name        text not null check (length(name) between 1 and 80),
  side        text not null check (side in ('thrust', 'drag', 'both', 'below')),
  kind        text not null check (kind in ('engine', 'lever', 'booster', 'noncash')),
  owner       text not null default '',
  what        text not null default '',
  formula     text not null default '',
  sort        int not null default 0,
  active      boolean not null default true,
  updated_at  timestamptz not null default now()
);
comment on table public.fp_categories is 'Engines (formula / trend), engine + lever, boosters (named items) and non-cash, on the thrust (revenue), drag (expense), both, or below-the-line side.';

create table public.fp_lines (
  dept      text not null,
  account   text not null,
  name      text not null default '',
  pub       text not null default '',
  part      text not null check (part in ('rev', 'exp')),          -- revenue or expense side of the income statement
  category  text references public.fp_categories (code) on update cascade,   -- null = not mapped yet
  primary key (dept, account)
);

-- Income statement by account line and period: actual and that year's budget.
-- Through 2026 periods are 5-4-4 weeks; from 2027 they are calendar months. `days` lets the app compare like with like.
create table public.fp_actuals (
  year     int not null check (year between 2000 and 2100),
  period   int not null check (period between 1 and 12),
  days     int not null check (days between 28 and 42),
  dept     text not null,
  account  text not null,
  act      numeric(14,2),
  bud      numeric(14,2),
  primary key (year, period, dept, account),
  foreign key (dept, account) references public.fp_lines on update cascade
);
create index on public.fp_actuals (dept, account);

-- =====================================================================
-- Plan versions: the working draft, locked flight plans, plans of record
-- =====================================================================
create table public.fp_versions (
  id          bigint generated always as identity primary key,
  kind        text not null check (kind in ('draft', 'flight_plan', 'plan_of_record')),
  label       text not null,
  session     text not null default '',          -- flight plan: '2026-Q4'
  year        int,                               -- plan of record: the year it covers
  locked_at   timestamptz,
  locked_by   uuid,
  briefing    text not null default '',
  boosters    jsonb not null default '[]',       -- booster list as it stood at the lock
  created_at  timestamptz not null default now(),
  check ((kind = 'draft') = (locked_at is null)),
  check ((kind = 'plan_of_record') = (year is not null)),
  check (kind <> 'flight_plan' or session ~ '^\d{4}-Q[1-4]$')
);
create unique index fp_one_draft on public.fp_versions ((kind)) where kind = 'draft';
create unique index fp_one_plan_of_record_per_year on public.fp_versions (year) where kind = 'plan_of_record';
create unique index fp_one_flight_plan_per_session on public.fp_versions (session) where kind = 'flight_plan';
insert into public.fp_versions (kind, label) values ('draft', 'Current plan');

-- Planned amounts by category, side and period. In the draft, a missing row means "on autopilot" (the app's trend).
create table public.fp_values (
  version_id  bigint not null references public.fp_versions (id) on delete cascade,
  category    text not null references public.fp_categories (code) on update cascade,
  part        text not null check (part in ('rev', 'exp')),
  year        int not null check (year between 2000 and 2100),
  period      int not null check (period between 1 and 12),
  amount      numeric(14,2) not null,
  primary key (version_id, category, part, year, period)
);

create table public.fp_boosters (
  id          bigint generated always as identity primary key,
  category    text not null references public.fp_categories (code) on update cascade,
  name        text not null check (length(name) between 1 and 120),
  year        int not null check (year between 2000 and 2100),
  period      int not null check (period between 1 and 12),
  part        text not null check (part in ('rev', 'exp')),
  owner       text not null default '',
  confidence  text not null check (confidence in ('contracted', 'committed', 'planned', 'idea')),
  drivers     jsonb not null default '[]' check (jsonb_typeof(drivers) = 'array'),   -- [[label, quantity, $ each], ...]
  basis       text not null default '',
  active      boolean not null default true,
  updated_at  timestamptz not null default now()
);
create function public.fp_conf_weight(c text) returns numeric language sql immutable as $$
  select case c when 'contracted' then 0.95 when 'committed' then 0.80 when 'planned' then 0.60 else 0.30 end $$;
create function public.fp_booster_amount(d jsonb) returns numeric language sql immutable as $$
  select coalesce(round(sum((x ->> 1)::numeric * (x ->> 2)::numeric), 2), 0) from jsonb_array_elements(d) x $$;

-- =====================================================================
-- Logbook (append-only) and monthly suggestions
-- =====================================================================
create table public.fp_log (
  id          bigint generated always as identity primary key,
  at          timestamptz not null default now(),
  user_id     uuid default auth.uid(),
  who         text not null default '',                  -- owner the entry is about / who gave the basis
  via         text not null check (via in ('pre-flight', 'suggestion', 'booster', 'monthly', 'pl-load', 'categories', 'lock', 'sql')),
  category    text references public.fp_categories (code) on update cascade,
  what        text not null check (length(what) between 1 and 300),
  source      text not null check (source in ('actual', 'estimate', 'target', 'suggestion')),
  basis       text not null default '',
  confidence  int check (confidence between 0 and 100),
  flag        text not null default '',
  supersedes  bigint references public.fp_log (id),
  session     text not null default ''                   -- the flight plan the entry went into, e.g. '2026-Q4'
);
create index on public.fp_log (at desc);
create index on public.fp_log (category, at desc);

create table public.fp_suggestions (
  id          bigint generated always as identity primary key,
  year        int not null,
  period      int not null check (period between 1 and 12),   -- the close that produced it
  category    text references public.fp_categories (code) on update cascade,
  text        text not null,
  impact      text not null default '',
  status      text not null default 'open' check (status in ('open', 'accepted', 'adjusted', 'rejected')),
  decided_by  uuid,
  decided_at  timestamptz
);

-- =====================================================================
-- Frozen rules
-- =====================================================================
create trigger fp_log_append_only before update or delete on public.fp_log for each row execute function public.forbid_change();
create trigger fp_log_no_truncate before truncate on public.fp_log for each statement execute function public.forbid_change();

create function public.fp_guard_version() returns trigger language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'Plan versions cannot be deleted';
  end if;
  if old.kind <> 'draft' or new.kind <> 'draft' or new.locked_at is not null then
    raise exception 'A locked plan cannot be changed';
  end if;
  return new;
end $$;
create trigger fp_versions_frozen before update or delete on public.fp_versions for each row execute function public.fp_guard_version();

-- Values of a locked version can only be written once, by the lock function itself (it sets app.fp_locking for its transaction).
create function public.fp_guard_values() returns trigger language plpgsql as $$
declare v_kind text;
begin
  select kind into v_kind from public.fp_versions where id = coalesce(new.version_id, old.version_id);
  if v_kind <> 'draft' and not (tg_op = 'INSERT' and current_setting('app.fp_locking', true) = 'on') then
    raise exception 'A locked plan cannot be changed';
  end if;
  return coalesce(new, old);
end $$;
create trigger fp_values_frozen before insert or update or delete on public.fp_values for each row execute function public.fp_guard_values();

create trigger fp_settings_touch before update on public.fp_settings for each row execute function public.touch_updated_at();
create trigger fp_categories_touch before update on public.fp_categories for each row execute function public.touch_updated_at();
create trigger fp_boosters_touch before update on public.fp_boosters for each row execute function public.touch_updated_at();

-- Audit (change_log). Bulk loads of actuals and the values written at a lock are summarised elsewhere (logbook, version row).
create trigger audit after insert or update or delete on public.fp_settings    for each row execute function public.log_change('id');
create trigger audit after insert or update or delete on public.fp_categories  for each row execute function public.log_change('code', 'name');
create trigger audit after update or delete on public.fp_lines                 for each row execute function public.log_change('dept', 'account', 'category');
create trigger audit after insert on public.fp_versions                        for each row execute function public.log_change('id', 'kind', 'label');
create trigger audit after insert or update or delete on public.fp_boosters    for each row execute function public.log_change('id', 'name');
create trigger audit after insert or update or delete on public.fp_suggestions for each row execute function public.log_change('id', 'status');
create trigger audit after insert or update or delete on public.fp_values for each row
  when (current_setting('app.fp_locking', true) is distinct from 'on')
  execute function public.log_change('category', 'part', 'year', 'period');

-- =====================================================================
-- Row-level security
-- =====================================================================
create function public.fp_categories_open() returns boolean language sql stable as $$
  select categories_locked_at is null from public.fp_settings where id = 1 $$;

alter table public.fp_settings    enable row level security;
alter table public.fp_categories  enable row level security;
alter table public.fp_lines       enable row level security;
alter table public.fp_actuals     enable row level security;
alter table public.fp_versions    enable row level security;
alter table public.fp_values      enable row level security;
alter table public.fp_boosters    enable row level security;
alter table public.fp_log         enable row level security;
alter table public.fp_suggestions enable row level security;

do $$
declare t text;
begin
  foreach t in array array['fp_settings', 'fp_categories', 'fp_lines', 'fp_actuals', 'fp_versions', 'fp_values', 'fp_boosters', 'fp_log', 'fp_suggestions'] loop
    execute format('create policy read on public.%I for select to authenticated using (public.is_member())', t);
  end loop;
end $$;

-- categories: editors while open, admins any time
create policy add on public.fp_categories for insert to authenticated with check (public.can_edit() and (public.fp_categories_open() or public.is_admin()));
create policy edit on public.fp_categories for update to authenticated
  using (public.can_edit() and (public.fp_categories_open() or public.is_admin())) with check (public.can_edit() and (public.fp_categories_open() or public.is_admin()));
create policy remove on public.fp_categories for delete to authenticated using (public.can_edit() and (public.fp_categories_open() or public.is_admin()));
-- account lines: mapping changes only (lines themselves arrive with the income statements)
create policy edit on public.fp_lines for update to authenticated
  using (public.can_edit() and (public.fp_categories_open() or public.is_admin())) with check (public.can_edit() and (public.fp_categories_open() or public.is_admin()));
-- the current plan's values
create policy add on public.fp_values for insert to authenticated with check (public.can_edit() and version_id = (select id from public.fp_versions where kind = 'draft'));
create policy edit on public.fp_values for update to authenticated
  using (public.can_edit() and version_id = (select id from public.fp_versions where kind = 'draft'))
  with check (public.can_edit() and version_id = (select id from public.fp_versions where kind = 'draft'));
create policy remove on public.fp_values for delete to authenticated using (public.can_edit() and version_id = (select id from public.fp_versions where kind = 'draft'));
-- boosters and suggestions
create policy add on public.fp_boosters for insert to authenticated with check (public.can_edit());
create policy edit on public.fp_boosters for update to authenticated using (public.can_edit()) with check (public.can_edit());
create policy remove on public.fp_boosters for delete to authenticated using (public.can_edit());
create policy add on public.fp_suggestions for insert to authenticated with check (public.can_edit());
create policy edit on public.fp_suggestions for update to authenticated using (public.can_edit()) with check (public.can_edit());
-- logbook: editors write their own entries; locks are written only by the lock functions
create policy add on public.fp_log for insert to authenticated
  with check (public.can_edit() and user_id = auth.uid() and via not in ('lock', 'pl-load', 'sql'));

grant select on public.fp_settings, public.fp_categories, public.fp_lines, public.fp_actuals, public.fp_versions,
  public.fp_values, public.fp_boosters, public.fp_log, public.fp_suggestions to authenticated;
grant insert, update, delete on public.fp_categories, public.fp_values, public.fp_boosters to authenticated;
grant update (category) on public.fp_lines to authenticated;
grant insert, update on public.fp_suggestions to authenticated;
grant insert on public.fp_log to authenticated;

-- =====================================================================
-- Functions for the app
-- =====================================================================

-- Everything the app needs in one call. Actuals arrive summed by category (null category = not mapped yet).
create function public.fp_state() returns jsonb
  language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_member() then raise exception 'Members only' using errcode = '42501'; end if;
  return jsonb_build_object(
    'role', public.my_role(),
    'settings', (select to_jsonb(s) - 'id' from fp_settings s where id = 1),
    'categories', coalesce((select jsonb_agg(to_jsonb(c) - 'updated_at' order by c.sort, c.code) from fp_categories c), '[]'),
    -- each line with its last-12-period actual (used to spread a category's plan back onto account lines for SBS)
    'lines', coalesce((select jsonb_agg(jsonb_build_array(l.dept, l.account, l.name, l.pub, l.part, l.category,
        coalesce((select sum(a.act) from fp_actuals a, fp_settings s
                   where s.id = 1 and a.dept = l.dept and a.account = l.account
                     and a.year * 12 + a.period between s.actuals_through_year * 12 + s.actuals_through - 11
                                                    and s.actuals_through_year * 12 + s.actuals_through), 0))
        order by l.dept, l.account) from fp_lines l), '[]'),
    'actuals', coalesce((select jsonb_agg(jsonb_build_array(category, part, year, period, days, act, bud))
      from (select l.category, l.part, a.year, a.period, max(a.days) days, sum(a.act) act, sum(a.bud) bud
              from fp_actuals a join fp_lines l using (dept, account)
             group by l.category, l.part, a.year, a.period) x), '[]'),
    'versions', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'kind', kind, 'label', label, 'session', session, 'year', year,
        'locked_at', locked_at, 'briefing', briefing, 'boosters', boosters) order by id) from fp_versions), '[]'),
    'values', coalesce((select jsonb_agg(jsonb_build_array(version_id, category, part, year, period, amount)) from fp_values), '[]'),
    'boosters', coalesce((select jsonb_agg(to_jsonb(b) - 'updated_at' order by b.year, b.period, b.id) from fp_boosters b where active), '[]'),
    'log', coalesce((select jsonb_agg(to_jsonb(g) - 'user_id' order by g.at desc) from fp_log g), '[]'),
    'suggestions', coalesce((select jsonb_agg(to_jsonb(x) order by x.id) from fp_suggestions x), '[]'));
end $$;

-- Load one year's income statement by account line (a new export of the same year replaces it).
-- p_lines:  [[dept, account, name, pub, 'rev'|'exp'], ...]   (new lines arrive unmapped)
-- p_values: [[period, days, dept, account, act, bud], ...]
-- p_through: the last closed period in the file. Left out, it is the last period whose actuals reach half its budget
-- (an open month often has early postings, so "any actuals" is not enough).
create function public.fp_load_actuals(p_year int, p_file jsonb, p_lines jsonb, p_values jsonb, p_through int default null) returns jsonb
  language plpgsql security definer set search_path = public as $$
declare v_n int; v_new int; v_last int;
begin
  if not public.can_edit() then raise exception 'Only editors can load income statements' using errcode = '42501'; end if;
  if jsonb_typeof(p_values) <> 'array' or jsonb_array_length(p_values) = 0 then raise exception 'No figures in that file'; end if;
  if p_through is not null and p_through not between 1 and 12 then raise exception 'Actuals-through must be a period from 1 to 12'; end if;
  perform public.set_via('pl-load');
  insert into fp_lines (dept, account, name, pub, part)
  select l ->> 0, l ->> 1, coalesce(l ->> 2, ''), coalesce(l ->> 3, ''), l ->> 4 from jsonb_array_elements(p_lines) l
  on conflict (dept, account) do nothing;
  get diagnostics v_new = row_count;
  delete from fp_actuals where year = p_year;
  insert into fp_actuals (year, period, days, dept, account, act, bud)
  select p_year, (v ->> 0)::int, (v ->> 1)::int, v ->> 2, v ->> 3, round((v ->> 4)::numeric, 2), round((v ->> 5)::numeric, 2)
    from jsonb_array_elements(p_values) v;
  get diagnostics v_n = row_count;
  v_last := coalesce(p_through, (select max(period) from (
              select period, sum(abs(coalesce(act, 0))) a, sum(abs(coalesce(bud, 0))) b from fp_actuals where year = p_year group by period) x
            where a > 0 and a >= 0.5 * b));
  -- moves forward on its own; a stated cutoff can also correct the current year back
  if v_last is not null and ((p_year, v_last) > (coalesce((select actuals_through_year from fp_settings), 0), coalesce((select actuals_through from fp_settings), 0))
                             or (p_through is not null and p_year = (select actuals_through_year from fp_settings))) then
    update fp_settings set actuals_through_year = p_year, actuals_through = v_last where id = 1;
  end if;
  insert into fp_log (via, what, source, basis, who)
  values ('pl-load', format('%s income statement loaded (%s figures%s)', p_year, v_n, case when v_new > 0 then format(', %s new account lines to map', v_new) else '' end),
          'actual', coalesce(p_file ->> 'name', ''), coalesce(auth.jwt() ->> 'email', ''));
  return jsonb_build_object('year', p_year, 'figures', v_n, 'newLines', v_new, 'actualsThrough', v_last);
end $$;

-- Lock the quarter's flight plan: freezes the full projected grid the app sends, the booster list and the briefing.
-- p_values: [[category, part, year, period, amount], ...]
create function public.fp_lock_flight_plan(p_session text, p_label text, p_briefing text, p_values jsonb) returns bigint
  language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  if not public.is_admin() then raise exception 'Only an admin can lock a flight plan' using errcode = '42501'; end if;
  if jsonb_typeof(p_values) <> 'array' or jsonb_array_length(p_values) = 0 then raise exception 'Nothing to lock'; end if;
  perform public.set_via('lock');
  perform set_config('app.fp_locking', 'on', true);
  insert into fp_versions (kind, label, session, locked_at, locked_by, briefing, boosters)
  values ('flight_plan', p_label, p_session, now(), auth.uid(), coalesce(p_briefing, ''),
          coalesce((select jsonb_agg(to_jsonb(b) - 'updated_at') from fp_boosters b where active), '[]'))
  returning id into v_id;
  insert into fp_values (version_id, category, part, year, period, amount)
  select v_id, v ->> 0, v ->> 1, (v ->> 2)::int, (v ->> 3)::int, round((v ->> 4)::numeric, 2) from jsonb_array_elements(p_values) v;
  insert into fp_log (via, what, source, basis, who, session)
  values ('lock', format('%s locked', p_label), 'estimate', 'Quarterly session', coalesce(auth.jwt() ->> 'email', ''), p_session);
  perform set_config('app.fp_locking', 'off', true);
  return v_id;
end $$;

-- Lock a year's plan of record: the plan as it stands that day, for that year only. Once per year.
create function public.fp_lock_plan_of_record(p_year int, p_values jsonb) returns bigint
  language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  if not public.is_admin() then raise exception 'Only an admin can lock the plan of record' using errcode = '42501'; end if;
  if exists (select 1 from fp_versions where kind = 'plan_of_record' and year = p_year) then
    raise exception 'The % plan of record is already locked', p_year;
  end if;
  if jsonb_typeof(p_values) <> 'array' or jsonb_array_length(p_values) = 0 then raise exception 'Nothing to lock'; end if;
  if exists (select 1 from jsonb_array_elements(p_values) v where (v ->> 2)::int <> p_year) then
    raise exception 'The plan of record covers % only', p_year;
  end if;
  perform public.set_via('lock');
  perform set_config('app.fp_locking', 'on', true);
  insert into fp_versions (kind, label, year, locked_at, locked_by, boosters)
  values ('plan_of_record', format('Plan of record %s', p_year), p_year, now(), auth.uid(),
          coalesce((select jsonb_agg(to_jsonb(b) - 'updated_at') from fp_boosters b where active and year = p_year), '[]'))
  returning id into v_id;
  insert into fp_values (version_id, category, part, year, period, amount)
  select v_id, v ->> 0, v ->> 1, (v ->> 2)::int, (v ->> 3)::int, round((v ->> 4)::numeric, 2) from jsonb_array_elements(p_values) v;
  insert into fp_log (via, what, source, basis, who)
  values ('lock', format('Plan of record %s locked', p_year), 'estimate', 'Locked at the plan as it stood', coalesce(auth.jwt() ->> 'email', ''));
  perform set_config('app.fp_locking', 'off', true);
  return v_id;
end $$;

-- Lock the categories after the team agrees them (admins can still change them later).
create function public.fp_lock_categories() returns void
  language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Only an admin can lock the categories' using errcode = '42501'; end if;
  perform public.set_via('categories');
  update fp_settings set categories_locked_at = now() where id = 1 and categories_locked_at is null;
  insert into fp_log (via, what, source, who) values ('lock', 'Categories locked', 'actual', coalesce(auth.jwt() ->> 'email', ''));
end $$;

-- The session being prepared (e.g. '2026-Q4'); editors set it when a new quarter's work starts.
create function public.fp_set_session(p_session text) returns void
  language plpgsql security definer set search_path = public as $$
begin
  if not public.can_edit() then raise exception 'Only editors can change the session' using errcode = '42501'; end if;
  update fp_settings set session = p_session where id = 1;
end $$;

revoke all on function public.fp_state(), public.fp_load_actuals(int, jsonb, jsonb, jsonb, int), public.fp_lock_flight_plan(text, text, text, jsonb),
  public.fp_lock_plan_of_record(int, jsonb), public.fp_lock_categories(), public.fp_set_session(text) from public, anon;
grant execute on function public.fp_state(), public.fp_load_actuals(int, jsonb, jsonb, jsonb, int), public.fp_lock_flight_plan(text, text, text, jsonb),
  public.fp_lock_plan_of_record(int, jsonb), public.fp_lock_categories(), public.fp_set_session(text),
  public.fp_conf_weight(text), public.fp_booster_amount(jsonb), public.fp_categories_open() to authenticated;

-- =====================================================================
-- Reporting views (read-only tools: Data Studio, the AI hub)
-- =====================================================================
create view reporting.fp_actuals_by_category as
  select l.category, c.name as category_name, l.part, a.year, a.period, a.days, sum(a.act) as actual, sum(a.bud) as budget
    from public.fp_actuals a join public.fp_lines l using (dept, account) left join public.fp_categories c on c.code = l.category
   group by l.category, c.name, l.part, a.year, a.period, a.days;
create view reporting.fp_plans as
  select v.id as version_id, v.kind, v.label, v.session, v.year as plan_year, v.locked_at, x.category, x.part, x.year, x.period, x.amount
    from public.fp_values x join public.fp_versions v on v.id = x.version_id;
create view reporting.fp_logbook as
  select at, who, via, category, what, source, basis, confidence, flag, session from public.fp_log;
grant select on reporting.fp_actuals_by_category, reporting.fp_plans, reporting.fp_logbook to radar_readonly, radar_hub;
