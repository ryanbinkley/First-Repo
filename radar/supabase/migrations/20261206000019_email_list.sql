-- The weekly email's list: people who get the Radar dashboard by email without being Radar users (Radar users
-- get it anyway). Only people who can publish (editors and admins) can see or change the list.
create table public.email_recipients (
  email     text primary key check (email = lower(email) and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  name      text not null default '' check (length(name) <= 100),
  added_by  uuid default auth.uid(),
  added_at  timestamptz not null default now()
);
comment on table public.email_recipients is 'People who get the weekly Radar email without being Radar users. Editors and admins manage the list.';

alter table public.email_recipients enable row level security;
create policy read on public.email_recipients for select to authenticated using (public.can_edit());
create policy add on public.email_recipients for insert to authenticated with check (public.can_edit());
create policy remove on public.email_recipients for delete to authenticated using (public.can_edit());
grant select, insert, delete on public.email_recipients to authenticated;

create trigger audit after insert or update or delete on public.email_recipients
  for each row execute function public.log_change('email');

-- The month-end outlook as it stood each time the update was published, so a later email can show how it moved.
create table public.outlook_snapshots (
  as_of         date not null,
  period        text not null,                -- year-period key, e.g. 2027-3
  label         text not null,
  month_end     date not null,
  expected      numeric not null,
  low           numeric,
  high          numeric,
  chance_below  numeric,
  saved_by      uuid default auth.uid(),
  saved_at      timestamptz not null default now(),
  primary key (as_of, period)
);
comment on table public.outlook_snapshots is 'The month-end outlook (beyond the 13 weeks) as published each week.';
alter table public.outlook_snapshots enable row level security;
create policy read on public.outlook_snapshots for select to authenticated using (public.is_member());
create policy add on public.outlook_snapshots for insert to authenticated with check (public.can_edit());
create policy redo on public.outlook_snapshots for update to authenticated using (public.can_edit()) with check (public.can_edit());
grant select, insert, update on public.outlook_snapshots to authenticated;
