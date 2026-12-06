# ADN Editions on Supabase: our own light CDP

Testers' reading data and the art bank, in a Supabase project of its own (**Editions**, in the same
organization as Radar and Flight Plan, kept apart from them). The plan behind it is in
`docs/adn-app/edition-engine.md` (Our own CDP). Nothing here contains real data.

| File | What it does |
|---|---|
| `migrations/…_editions_core.sql` | Tables, access rules (row-level security), checks |
| `tests/run_local.sh` | Applies the migrations to a throwaway Postgres and runs the access tests |
| `tests/test_security.sql` | Checks who can read and write what (made-up data) |
| `tests/supabase_stub.sql` | A small stand-in for Supabase's `auth` schema, for the local tests only |

## Tables

- **readers:** one row per phone: app version, model, edition plan and times, onboarding version. Two fields
  are ours, set in the dashboard, never by the phone: `label` (who the tester is) and `subscriber_id` (once
  they sign in through the paywall).
- **events:** everything the phone records, each with its own ID made on the phone, so a batch sent twice is
  kept once. `kind` names it (`story_opened`, `story_left`, `more_tapped`...), `data` holds the details.
- **editions** and **edition_stories:** each edition a reader got, and each story in it with its reasons
  ("Why this story").
- **art_bank:** ADN photos that stand in for missing art, with their framing and subjects. Phones read every
  photo that isn't rejected; only we change it.

## Who can do what

- **Phones sign in as guests** (Supabase's anonymous sign-in), with the project's publishable key, which is
  meant to be in the app and isn't a secret. Each phone gets its own reader ID; the app keeps the sign-in in
  the keychain, so it survives deleting the app.
- A phone can add its own rows and read them back. It can't see anyone else's, can't change or delete an
  event, and can't set the fields we keep for ourselves.
- Signed-out callers get nothing.
- **We read everything** in the dashboard (Table Editor or SQL Editor).
- **Deleting a reader:** delete their user in Authentication → Users; all their data goes with it.
- The service role (for a server of ours later, for example to pass events on to ADN's CDP) reads and writes
  everything. Its key never goes in the app.

## Changing it

Add a new migration file (never edit one that's been applied), run the tests, then apply it to the project.
The applied migrations are listed in the project's `supabase_migrations.schema_migrations`; file names here
match their versions.

```bash
editions/supabase/tests/run_local.sh   # needs PostgreSQL 15+, run as a non-root user
```
