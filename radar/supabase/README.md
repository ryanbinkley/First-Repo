# Radar on Supabase — database

This folder holds Radar's database design as migration files. Nothing here contains real data.

| File | What it does |
|---|---|
| `migrations/…01_radar_core.sql` | Tables, change log, append-only rules, row-level security |
| `migrations/…02_app_and_reporting.sql` | `radar_state()` for the app; read-only `reporting` views for Data Studio and the AI assistant |
| `migrations/…03_storage.sql` | Private `bank-files` bucket for the original CSVs |
| `migrations/…16_flight_plan.sql` | Flight Plan (the rolling budget): categories, account lines, income statements by line, plan versions, boosters, logbook, locks |
| `migrations/…17_bank_inbox.sql` | The bank inbox: the bank's daily BAI2 files are delivered by the `bank_courier` login, then read, sorted and stored inside the database |
| `migrations/…18_projection_snapshot.sql` | Last week's saved projections (yours and Radar's) for the "vs. last week" lines on Radar's summary boxes. Read-only |
| `migrations/…19_email_list.sql` | The weekly email: `email_recipients` (people who get it without being Radar users; editors manage it) and `outlook_snapshots` (the month-end outlook as published each week) |
| `migrations/…20_fiscal_period_schedule.sql` | A schedule type that follows the 5-4-4 calendar ("weeks 1 and 3 of each fiscal period"); the week numbers are kept in `line_schedules.months` and read back as `weeks` |
| `tests/run_local.sh` | Applies everything to a throwaway Postgres, loads a data file, runs the security tests |
| `tests/test_security.sql` | Checks access rules, the change log, append-only history, duplicate protection |
| `tests/test_bank_inbox.sql` | The bank inbox: what the courier can and can't do, and that the database reads `sample.bai2` exactly as the browser does (`bai2_parity.js`) |
| `tests/test_projection.sql` | Last week's projections: members only, latest copy of each kind |
| `tests/test_email_list.sql` | The email list: editors only, addresses checked and logged; the saved outlook: members read, editors write |
| `tests/test_fiscal_period.sql` | Fiscal-period schedules save and read back as weeks; week numbers must be 1-5 |
| `../tools/seed_from_json.py` | Loads an existing Radar dashboard's data into the database |

## Design rules

- **Every change is logged.** `change_log` records who, when, how (`radar`, `assistant`, `import`,
  `seed`, `sql`) and the old → new values of every insert, update and delete. It is append-only:
  nobody, not even the database owner, can edit or delete its rows without first removing the
  protection trigger (which is itself a logged schema change in Supabase).
- **Money is exact.** All amounts are `numeric(14,2)`.
- **History is frozen.** Each weekly roll-forward saves a forecast snapshot that can't be edited,
  so forecast accuracy can be measured later (`reporting.forecast_accuracy`).
- **Bank imports can't duplicate.** Each file is stored once (by hash) and each transaction has a
  unique fingerprint, so overlapping downloads are safe.
- **Access by membership.** Only people in `members` see anything: `viewer` reads, `editor` edits
  and imports, `admin` also manages members and can delete an import.
- **Schedules are effective-dated.** "This and all future weeks" adds a new `line_schedules` row with
  `effective_from`; earlier weeks keep the old schedule.

## Flight Plan (migration 16)

Flight Plan shares Radar's project, members and roles. Viewers read; editors work on the current plan
(values, boosters, suggestions), write logbook entries, load income statements and map account lines while
the categories are open; admins also lock a quarter's flight plan, lock a year's plan of record (once, on
Dec 31) and lock the categories.

- **The logbook is append-only**, like `change_log`.
- **Locked plans are frozen.** A flight plan or plan of record keeps the full projected grid it was locked
  with (categories × periods) and a snapshot of the boosters; nobody can change or delete it afterwards.
- **One plan of record per year.** It locks at the plan as it stands that day, so it starts equal to the
  projection and only drifts as the year unfolds.
- **Actuals are kept by account line** (`fp_actuals`), with each period's length in days (5-4-4 weeks per quarter;
  2027 stays on 5-4-4 and runs 53 weeks, Dec 28, 2026 to Jan 2, 2028, so its period 12 is 35 days); categories are
  applied when reading, so re-mapping a line re-expresses history.
- Real categories, account lines and figures are loaded into the database only, never committed here.

## Bank inbox (migration 17)

The bank's daily BAI2 files arrive without anyone moving them: the hub's courier delivers each file to
`bank_inbox_drop(name, content)` and the database does the rest. Setup for the hub is in `../hub/BANK_FEED.md`.

- **Same reading as Radar.** `bai2_read()` is a line-for-line port of the browser's reader, and transactions are
  sorted with the same rules and given the same fingerprints. The tests compare the two on a sample file, so a
  file that arrives both ways is stored once.
- **The inbox only adds.** It never changes a transaction that's already on file, so a category chosen by hand
  stays put. Days already loaded from the CSV are skipped, as with a dropped file.
- **Originals are admins-only.** `bank_inbox` keeps each file exactly as received, which includes full account
  numbers. Transactions keep only the last four digits. Members see the logbook (`bank_feed_status()`), and the
  hub sees `reporting.bank_feed`; neither includes file contents.
- **Nothing is half-stored.** A file that can't be read is logged as `error` with the reason, and nothing from it
  is kept. A file that reads but doesn't add up (control totals, balances that don't tie, no trailer) is stored and
  logged as `needs_attention`.
- **Closing a week from the feed.** Radar loads the week's stored activity (`bank_activity()`) into the usual
  review screen and saves the categories back (`sort_bank_transactions()`).

## Setting up ADN's Supabase

1. **Create a company organization** in Supabase, signed up with a company email (ideally a shared
   finance/IT mailbox rather than one person's). Add the developer and the CFO as owners and turn on
   multi-factor authentication for everyone.
2. **Create a project** named `radar`, region **US West** (closest to Alaska).
   The **Pro plan** is recommended: daily backups, and the project never pauses for inactivity.
3. **Sign-in.** The pilot uses emailed sign-in links (on by default). In Authentication → URL Configuration
   set the **Site URL** to where Radar is hosted (e.g. `https://ryanbinkley.github.io/First-Repo/`) and add the
   same address under **Redirect URLs**. Keep **Allow new users to sign up** on so invited people
   can sign in the first time; anyone not invited only sees "No access yet".
   Later: Google sign-in (Providers → Google, OAuth client with user type **Internal** in ADN's Google Cloud).
4. **Apply the migrations** in order, with the Supabase CLI (`supabase link`, then `supabase db push`)
   or by pasting each file into the SQL editor.
5. **Load the current forecast:** `python3 radar/tools/seed_from_json.py data.json > seed.sql`, then run
   `seed.sql` in the SQL editor. (`data.json` is the data from the latest saved Radar file; ask Claude
   to extract it.)
6. **Make yourself admin** (after signing in to Radar once), in the SQL editor:
   ```sql
   insert into public.members (user_id, email, role)
   select id, email, 'admin' from auth.users where email = 'you@…';
   ```
   After that, admins add people from Radar → Settings → Access. Someone who hasn't signed in yet is
   **invited**: they get that role automatically the first time they sign in with that email.
   Or in SQL:
   ```sql
   insert into public.members (user_id, email, role)
   select id, email, 'editor' from auth.users where email = 'angela@…';
   ```
7. **Read-only access for the AI assistant / Data Studio:**
   ```sql
   alter role radar_readonly with login password '<strong password>';
   ```
   Connect with that role through Supabase's connection pooler. It can read the `reporting` views
   and nothing else. **Never** give the `service_role` key to Open WebUI or any browser code.

8. **The bank feed** (once the bank's SFTP delivery is set up):
   ```sql
   alter role bank_courier with login password '<strong password>';
   ```
   This login can only deliver files to the inbox. See `../hub/BANK_FEED.md`.

## Testing locally

```bash
radar/supabase/tests/run_local.sh radar/sample-data.json > state.json   # needs PostgreSQL 15+, run as a non-root user
```

The test uses a small stand-in for Supabase's `auth` and `storage` schemas
(`tests/supabase_stub.sql`). After the real project exists, rerun `test_security.sql` there against a
staging copy to confirm the same behavior.
