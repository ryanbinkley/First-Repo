-- The edition the app has now (the morning edition, until the Early and Late editions are built), and the ID
-- the phone's feedback notes carry, so a tester's notes and reading data can be put side by side.
alter table public.editions drop constraint editions_kind_check;
alter table public.editions add constraint editions_kind_check
  check (kind in ('morning', 'early', 'late', 'daily', 'more_of_today', 'saved', 'clippings'));

alter table public.readers add column feedback_phone text check (length(feedback_phone) <= 40);
grant insert (feedback_phone), update (feedback_phone) on public.readers to authenticated;
