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
| `functions/story/` | The story service (below): `index.ts` answers the phone, `convert.ts` writes a story in the feeds' shape, `convert_test.ts` tests it on made-up stories |
| `functions/feedback/` | The feedback relay (below): `index.ts` takes a Feedback button note from the phone and adds it to the private feedback repo; `note.ts` checks it and writes the issue; `note_test.ts` tests that on made-up notes |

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
| `edition_started` | an edition is made and shown; one made ready in the background, once the app is opened (also a row in `editions`, with each story's reasons in `edition_stories`); `kind` is `early`, `late`, `daily`, `more_of_today`, `saved` or `clippings`; or `posts`, a tester's look at the stories with posts, which has no row in `editions` (from build 316) | `kind`, `size`; `ready_minutes`: how long before it had been made ready in the background, if it was (from build 312) |
| `edition_resumed` | the reader comes back to their edition before the next one's time (its stories not yet read) | `kind`, `size` |
| `edition_loaded` | an edition was made from stories just fetched: how long the reader waited, and for what (from build 304) | in seconds: `stories` (all of the feeds), of which `homepage` (the homepage feed) and `art` (lead photos the feed didn't give); `photo` (the wait for the first photo), and that photo's `download` and `look` (being analyzed), if it was done; `ready` (whether it was, before the edition showed) |
| `background_refresh` | iOS woke the app to make an edition ready (`EditionRefresh`); not the reader's doing, so not use of the app (from build 312) | `result` (`made`, `had it` or `no stories`), `edition`, `photos` (framed), `minutes` (after the edition's time), `seconds` (it took) |
| `card_shown` | a story's card is on screen in the edition | `position` |
| `story_opened` | the reader goes into a story | `position`, or `detour` for a Rabbit Hole story |
| `rabbit_hole_back` | the way back to the edition, on a story down The Rabbit Hole | `place` (`top`: the card above the story; `bottom`: the one under the author's card) |
| `linked_stories` | the story service answered for the stories a story links to that the phone didn't have | `asked`, `found` |
| `post_loaded` | the reader came near a post from X or Instagram in a story (from build 312) | `site` (`x` or `instagram`), `came` (the live post was ready to show; else the reader went on or left first), `stage` (how far it got: `none`, `page`, `script` or `no script`, `frame`), `seconds` |
| `post_video` | a video in a post from X or Instagram was asked to play (from build 327) | `site`, `outcome` (`playing`; `waiting`, still not playing after 10 seconds; `refused` by iOS, `error`, or `left`, the reader left before it played), `side` (the short side of the version shown, in pixels; 0 if not known), `seconds` (since it was asked) |
| `link_opened` | a link tapped in the app | `address`, `in_app` (the story opened in the app; false: the page opened in the browser inside the app) |
| `video_played` | the reader opened a story's video in the player | `seconds` (its length), `stream` (`hls`, or `mp4`) |
| `story_left` | the reader leaves it | `read`, `furthest`, `words`, `seconds`, `seconds_reading`, `pace`, `counts_as_read`, `finished` |
| `story_read` | it first counts as read (two-thirds of it read) | `words` |
| `saved`, `unsaved`, `clipped`, `unclipped` | Save or Clip | |
| `share_opened` | Share: the share sheet opened with the story's link (whether it was sent isn't known) | |
| `feed_stopped` | The homepage feed had stopped (adn.com published well past its last build), so the editions follow adn.com's latest stories; once per stop | `feed`, `hours` (since its last build) |
| `more_tapped` | More of today | `edition_size` |
| `edition_end` | the reader reaches the edition's end | `size`, `read` |
| `app_opened`, `app_left` | the app comes to the front, or goes to the background | `app_left`: `wake`, whether iOS was asked to wake the app for the next edition (`asked`; `off` or `restricted`: Background App Refresh is off; `refused`; `not yet`) (from build 312) |
| `editions_changed` | the reader changes their editions in "Your editions" | `plan`, `reminders`, each edition's time (`early`, `late` or `daily`: "7:00 a.m.") |
| `reminder_opened` | a tap on an edition's reminder | `edition` |
| `photo_shown` | a photo is on screen behind the edition's card or a story's, once per photo and place each time the app starts (from build 175) | `photo`, `place` (`edition` or `story`), `kind`, `framing` (`auto`, `hand` or `plain`: not analyzed yet) |
| `photo_came` | the reader waited a second or more for a photo on screen (from build 333) | `small` (seconds until something showed: a small version, or the photo; left out if nothing did), `full` (seconds until the photo itself, or until the reader left), `came` (`false`: they left first) |
| `onboarding_started` | a new reader's first launch, or "Rate stories again" | `onboarding` (the version, "1a" or "1b"), `again` |
| `story_rated` | "How interesting is this?" answered, on onboarding's cards or at a story’s end (from build 178) | `rating` (`up`, `meh`, `down`), `source` (`onboarding` or `story_end`), `topic`, `place`, `wire`, `onboarding`; on onboarding's cards `slot` (the kind of story it stood for) and `position` |
| `onboarding_finished` | the reader is through the ratings and Your editions | `onboarding`, `rated`, `shown` |
| `onboarding_postponed` | no connection for the stories to rate: on to the edition, onboarding again next launch | |
| `photo_reframed` | a tester reframes a photo by hand in a feedback note | `photo`, `place` (`edition` or `story`), `screen`, `photo_size`, `kind`, `region`; the framing chosen (`zoom`, `focus_x`, `focus_y`, or `back_to_app`) beside the app's own (`app_zoom`, `app_focus_x`, `app_focus_y`, `app_fills`) and its `reasons` |

A card shown and not opened is a story swiped past: the phone doesn't put it in a later edition, except a top-three story, which can lead one more.

## Reports

`reports.framing_trend` (a view, in a schema the app's API doesn't serve): how often the automatic photo
framing needed fixing, build by build: stories opened, photos shown with the app's framing, framings fixed by
hand (`photo_reframed`, each photo once), fixes per 100 photos and per 10 stories, and how far off the app
was (the median move of the middle of the screen and change of zoom, for the photos fixed). The owner asked
for it to see the framing improve as they test (Dec. 10, 2026).

## The feedback relay

- **The function** (`functions/feedback`, an Edge Function, deployed without Supabase's own sign-in check: it
  checks the phone's guest sign-in itself, as the story service does). The Feedback button's notes come to it
  from TestFlight builds, and it adds each to the private feedback repo on GitHub: the screenshot and
  feedback.json in `notes/<id>/`, never over files already there, and an issue labeled `new` naming the guest's
  reader ID. That's all it can do; the GitHub key is among its secrets, not in the app (`docs/FEEDBACK.md`).
- **Its settings**, the function's secrets: `FEEDBACK_GITHUB_TOKEN`, a fine-grained GitHub key for the feedback
  repo alone (Contents and Issues, read and write); `FEEDBACK_REPO` only for another repo than
  ryanbinkley/editions-feedback. Without the key it answers 503 and notes wait on the phones.
- **Deploying:** `supabase functions deploy feedback --no-verify-jwt`, or through the management API, as the story
  service (metadata `{"entrypoint_path": "index.ts", "name": "feedback", "verify_jwt": false}`, files `index.ts`
  and `note.ts`). Version 5 deployed Dec. 23, 2026: a note a phone sends again, never having got the answer to its
  first try, is answered with the issue it already has, not filed twice (feedback #169).
- **Checking it:** `GET /functions/v1/feedback` answers `{"ready": true}` once the key reaches the repo.

## The story service

The adn.com stories a story links to that the phone doesn't have (older than the section feeds' four weeks, or
in a section it didn't fetch) come from ADN's content API, written as the section feeds write stories, so they
open in the app in its own format (the owner, Dec. 10, 2026). The phone asks while the reader is in the story
that links to them (`EditionStore.fetchLinks`), at most 12 at a time, signed in as its guest.

- **The function** (`functions/story`, an Edge Function, deployed without Supabase's own sign-in check: it
  checks the phone's sign-in itself) fetches each story by its address, converts it (`convert.ts`; on 47 of
  adn.com's stories of Dec. 10, 2026 the app reads it as it reads the feeds' copy) and keeps it in
  **stories.copies**, in a schema of its own the app's API doesn't serve. A copy is used for a month, wire
  stories too (the owner, Dec. 10, 2026: ADN's terms allow it), then fetched again; a story from the last
  month, which may still be updated, is fetched again after a day (`keepFor` in `convert.ts`). One no one has
  asked for in 30 days goes. An address the content API doesn't know is kept as `missing` for a day.
- **Live since Dec. 10, 2026** (version 2, with the month): checked signed in as a throwaway guest (deleted
  after), four older stories in 0.9 seconds, again from the copies in 0.3.
- **Its settings**, the function's secrets (Edge Functions, Secrets, in the dashboard), both from ADN:
  `ARC_CONTENT_API`, the content API's story address, and `ARC_API_TOKEN`, its read-only key. Without them
  the function answers that it isn't set up, and links open in the browser inside the app, as before.
- **Videos** (feedback #94): adn.com's feeds leave a story's videos out. `{"videos": [addresses]}` answers the
  videos in those stories (at most 20 at a time) from the same copies: each video's adaptive stream, an MP4 of
  at most 720 lines, its picture and its length (`videos` in `convert.ts`, kept in a comment at the end of the
  copy's item, which the app's reader passes over). The phone asks for its edition's stories as it makes the
  edition (and now its feed's stories as they come), and for a story it opens down The Rabbit Hole
  (`EditionStore.fetchVideos`); a story with a video
  gets a "Watch the video" button under its byline, which opens the system's player over the app. Copies made
  before videos came (without `<!--editions:2-->` at their end) are made again when asked for. Checked on Dec.
  11, 2026 against a local database and the content API: eight homepage stories in 0.6 seconds, 5 ms from the
  copies; the two with the day's video (the video post and the story it came with) answered it.
- **Sections and tags** (Dec. 15, 2026): adn.com's feeds leave out the sections a story is published to (it's
  often in more than the one its address names) and the editors' tags, which mark running events and series
  ("2026 elections") and which only some stories have. Each copy's item carries them as RSS categories
  (`<category domain="section">/politics</category>`, `<category domain="tag">…</category>`; `topics` in
  `convert.ts`), and the videos answer adds `"topics": {address: {"sections": […], "tags": […]}}`. The phone
  asks about the feed's stories as they come, 20 at a time, keeps what it learns, and uses the sections for a
  story's topic and place (`StoryTraits`). Copies made before (without `<!--editions:4-->`) are made again when
  asked for. ADN offered to add the tags to the feeds or build a feed from the content API; this needs neither.
- **Deploying:** `supabase functions deploy story --no-verify-jwt`, or through the management API
  (`POST /v1/projects/{ref}/functions/deploy?slug=story` with `index.ts` and `convert.ts`, metadata
  `{"entrypoint_path": "index.ts", "name": "story", "verify_jwt": false}`). Version 4, with sections and tags,
  went live Dec. 15, 2026.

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
