-- ADN Editions: testers' reading data and the art bank.
--
-- Each phone signs in as a guest (Supabase's anonymous sign-in) and gets its own reader ID, kept in the
-- phone's keychain so it survives deleting the app. A phone can add its own rows and read them back; it can't
-- see anyone else's, can't change or delete an event, and can't set the fields we keep for ourselves (a
-- tester's label, their subscriber ID). We read everything from the dashboard. Deleting a reader's user in
-- Authentication deletes all their data.

-- Readers: one row per phone (per guest sign-in), later joined to a subscriber account.
create table public.readers (
  id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  app_version text check (length(app_version) <= 40),
  device text check (length(device) <= 60),                  -- the model only, e.g. "iPhone 16 Pro"
  plan text check (plan in ('two', 'daily')),               -- two editions a day, or one
  early_at time, late_at time, daily_at time,                -- the times they chose
  onboarding_version text check (length(onboarding_version) <= 40),
  settings jsonb not null default '{}' check (pg_column_size(settings) <= 4096),
  -- Ours, not the phone's:
  label text,                                                -- who the tester is, set in the dashboard
  subscriber_id text                                         -- once they sign in through the paywall
);

-- Events: everything the phone records (an edition shown, a story opened, how far it was read, a More tap,
-- a rating...). Made on the phone with their own IDs, so a batch sent twice is kept once.
create table public.events (
  id uuid primary key,
  reader_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  at timestamptz not null,                                   -- when it happened, by the phone's clock
  received_at timestamptz not null default now(),
  kind text not null check (kind ~ '^[a-z][a-z0-9_]{1,39}$'),
  story_id text check (length(story_id) <= 80),
  edition_id uuid,
  app_version text check (length(app_version) <= 40),
  data jsonb not null default '{}' check (pg_column_size(data) <= 8192)
);
create index events_reader_at on public.events (reader_id, at);
create index events_kind_at on public.events (kind, at);
create index events_story on public.events (story_id) where story_id is not null;

-- Editions: each edition a reader was given, and each story in it with the reasons it was picked
-- ("Why this story").
create table public.editions (
  id uuid primary key,
  reader_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  kind text not null check (kind in ('early', 'late', 'daily', 'more_of_today', 'saved', 'clippings')),
  started_at timestamptz not null,
  size int not null check (size between 0 and 200),
  received_at timestamptz not null default now()
);
create index editions_reader_started on public.editions (reader_id, started_at);

create table public.edition_stories (
  edition_id uuid not null references public.editions (id) on delete cascade,
  position int not null check (position between 0 and 199),
  reader_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  story_id text not null check (length(story_id) <= 80),
  reasons jsonb not null default '{}' check (pg_column_size(reasons) <= 4096),
  primary key (edition_id, position)
);
create index edition_stories_story on public.edition_stories (story_id);

-- The art bank: ADN photos that stand in for a story's missing art (see docs/adn-app/art-bank.md). Kept here,
-- not in the app, so it can change without a new build. Phones read every photo that isn't rejected.
create table public.art_bank (
  photo_id text primary key,
  subject text not null,                                     -- its main subject
  subjects text[] not null default '{}',                     -- other subjects and keywords it can stand in for
  use text not null check (use in ('news', 'letters', 'both')),
  url text not null,                                         -- its adn.com resizer address, without a size
  width int not null check (width > 0),
  height int not null check (height > 0),
  zoom real not null default 1,                              -- times the size that just covers the screen
  focus_x real not null default 0.5,                         -- the point of the photo put in the middle of
  focus_y real not null default 0.5,                         --   the open space above the card (0–1)
  caption text not null,                                     -- the general "file photo" caption shown
  status text not null default 'proposed' check (status in ('proposed', 'approved', 'rejected')),
  note text,
  updated_at timestamptz not null default now()
);

-- Kept up to date on every change.
create function public.touch_updated_at() returns trigger language plpgsql set search_path = '' as
$$ begin new.updated_at := now(); return new; end $$;
create trigger readers_touch before update on public.readers for each row execute function public.touch_updated_at();
create trigger art_bank_touch before update on public.art_bank for each row execute function public.touch_updated_at();

-- Access. Nothing for signed-out callers; signed-in phones only the columns and rows that are theirs.
alter table public.readers enable row level security;
alter table public.events enable row level security;
alter table public.editions enable row level security;
alter table public.edition_stories enable row level security;
alter table public.art_bank enable row level security;

revoke all on public.readers, public.events, public.editions, public.edition_stories, public.art_bank
  from public, anon, authenticated;
revoke all on function public.touch_updated_at() from public, anon, authenticated;

-- The service role (for a server of ours later, e.g. passing events on to ADN's CDP) reads and writes all.
grant select, insert, update, delete on public.readers, public.events, public.editions, public.edition_stories,
  public.art_bank to service_role;

grant select on public.readers to authenticated;
grant insert (app_version, device, plan, early_at, late_at, daily_at, onboarding_version, settings)
  on public.readers to authenticated;
grant update (app_version, device, plan, early_at, late_at, daily_at, onboarding_version, settings)
  on public.readers to authenticated;
create policy readers_own_select on public.readers for select to authenticated using (id = auth.uid());
create policy readers_own_insert on public.readers for insert to authenticated with check (id = auth.uid());
create policy readers_own_update on public.readers for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

grant select on public.events to authenticated;
grant insert (id, at, kind, story_id, edition_id, app_version, data) on public.events to authenticated;
create policy events_own_select on public.events for select to authenticated using (reader_id = auth.uid());
create policy events_own_insert on public.events for insert to authenticated with check (reader_id = auth.uid());

grant select on public.editions to authenticated;
grant insert (id, kind, started_at, size) on public.editions to authenticated;
create policy editions_own_select on public.editions for select to authenticated using (reader_id = auth.uid());
create policy editions_own_insert on public.editions for insert to authenticated with check (reader_id = auth.uid());

grant select on public.edition_stories to authenticated;
grant insert (edition_id, position, story_id, reasons) on public.edition_stories to authenticated;
create policy edition_stories_own_select on public.edition_stories for select to authenticated
  using (reader_id = auth.uid());
create policy edition_stories_own_insert on public.edition_stories for insert to authenticated
  with check (reader_id = auth.uid()
    and exists (select 1 from public.editions e where e.id = edition_id and e.reader_id = auth.uid()));

grant select on public.art_bank to authenticated;
create policy art_bank_usable on public.art_bank for select to authenticated using (status <> 'rejected');
