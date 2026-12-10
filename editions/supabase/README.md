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

- **readers:** one row per phone: app version, model, edition plan and times (`plan`, `early_at`, `late_at`,
  `daily_at`), `onboarding_version` (once they've been through onboarding), `settings` (`reminders`: the editions with a reminder on; `notifications`:
  whether the phone allows them, `allowed`, `denied` or `not asked`), and
  `feedback_phone`, the ID its feedback notes carry (so notes and reading data can be put side by side). Two
  fields are ours, set in the dashboard, never by the phone: `label` (who the tester is) and `subscriber_id`
  (once they sign in through the paywall).
- **events:** everything the phone records, each with its own ID made on the phone, so a batch sent twice is
  kept once. `kind` names it, `data` holds the details (see below).
- **editions** and **edition_stories:** each edition a reader got, and each story in it with its reasons
  ("Why this story").
- **art_bank:** ADN photos that stand in for missing art, with their framing, subjects, a general "File photo"
  caption, the place a photo is from (`places`: used for stories about it and statewide stories; none: any
  Alaska story), what ties it there (`markings`: a name on a vehicle, uniform or sign, or a landmark), the other
  hospitals or campuses whose stories it can't go on (`not_if_named`) and the subjects it must never stand in for
  (`not_for`). Phones read every photo that isn't rejected; only we change it. The first set, loaded Dec. 6,
  2026, has the owner's own framings and notes.
  - **Scenery** (`use` = scenery, from Dec. 10, 2026): Alaska scenery with no news in it, behind the end of an
    edition, a different photo each day. `light` says which edition: morning (morning and midday, for the
    Early Edition) or evening (afternoon and evening, for the Late). The phone reads the approved ones.

## What the phone records

The app's `EventRecorder` (`Editions/App/EventRecorder.swift`) keeps a log on the phone and sends it in
batches: when the app opens or goes to the background, and every 50 events.

| Event | When | Details |
|---|---|---|
| `edition_started` | an edition is made and shown (also a row in `editions`, with each story's reasons in `edition_stories`); `kind` is `early`, `late`, `daily`, `more_of_today`, `saved` or `clippings` | `kind`, `size` |
| `edition_resumed` | the reader comes back to their edition before the next one's time (its stories not yet read) | `kind`, `size` |
| `card_shown` | a story's card is on screen in the edition | `position` |
| `story_opened` | the reader goes into a story | `position`, or `detour` for a Rabbit Hole story |
| `story_left` | the reader leaves it | `read`, `furthest`, `words`, `seconds`, `seconds_reading`, `pace`, `counts_as_read`, `finished` |
| `story_read` | it first counts as read (two-thirds of it read) | `words` |
| `saved`, `unsaved`, `clipped`, `unclipped` | Save or Clip | |
| `more_tapped` | More of today | `edition_size` |
| `edition_end` | the reader reaches the edition's end | `size`, `read` |
| `app_opened`, `app_left` | the app comes to the front, or goes to the background | |
| `editions_changed` | the reader changes their editions in "Your editions" | `plan`, `reminders`, each edition's time (`early`, `late` or `daily`: "7:00 a.m.") |
| `reminder_opened` | a tap on an edition's reminder | `edition` |
| `photo_shown` | a photo is on screen behind the edition's card or a story's, once per photo and place each time the app starts (from build 175) | `photo`, `place` (`edition` or `story`), `kind`, `framing` (`auto`, `hand` or `plain`: not analyzed yet) |
| `onboarding_started` | a new reader's first launch, or "Rate stories again" | `onboarding` (the version, "1a" or "1b"), `again` |
| `story_rated` | "How interesting is this?" answered, on onboarding's cards or at a story’s end (from build 178) | `rating` (`up`, `meh`, `down`), `source` (`onboarding` or `story_end`), `topic`, `place`, `wire`, `onboarding`; on onboarding's cards `slot` (the kind of story it stood for) and `position` |
| `onboarding_finished` | the reader is through the ratings and Your editions | `onboarding`, `rated`, `shown` |
| `onboarding_postponed` | no connection for the stories to rate: on to the edition, onboarding again next launch | |
| `photo_reframed` | a tester reframes a photo by hand in a feedback note | `photo`, `place` (`edition` or `story`), `screen`, `photo_size`, `kind`, `region`; the framing chosen (`zoom`, `focus_x`, `focus_y`, or `back_to_app`) beside the app's own (`app_zoom`, `app_focus_x`, `app_focus_y`, `app_fills`) and its `reasons` |

A card shown and not opened is a story swiped past (for the top-three repeat rule).

## Reports

`reports.framing_trend` (a view, in a schema the app's API doesn't serve): how often the automatic photo
framing needed fixing, build by build: stories opened, photos shown with the app's framing, framings fixed by
hand (`photo_reframed`, each photo once), fixes per 100 photos and per 10 stories, and how far off the app
was (the median move of the middle of the screen and change of zoom, for the photos fixed). The owner asked
for it to see the framing improve as they test (Dec. 10, 2026).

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
