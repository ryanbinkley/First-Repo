# Feed archive

Saves adn.com's RSS feeds once a day, because stories drop off them after one to four weeks. It runs inside the
Editions Supabase project, in a schema (`feed_archive`) that the app's public API doesn't serve. The saved
stories stay there: **never put story text or photos in this public repo.**

| File | What it does |
|---|---|
| `function/index.ts` | The Edge Function: reads the feeds and saves them. Needs a key kept in the project's vault |
| `function/parse.mjs` | The list of feeds, and the RSS reader (`node --test function/parse.test.mjs`) |
| `sql/archive.sql` | The tables, the key and the schedule (05:07 UTC: 8:07 p.m. in Anchorage in winter, 9:07 in summer) |
| `sql/test.sql`, `sql/test_stub.sql` | Checks for the tables on a throwaway Postgres |

- **versions:** each story's RSS item exactly as it came; a new row only when it changed.
- **listings:** what each feed held on each run, in order (the homepage's order is the editors').
- **runs:** when it ran, how many feeds and new versions, and any errors.

Photos aren't copied: the items have their addresses, captions, credits and sizes. When a section's feed is full
(100 stories), its subsections' feeds are read too. A missed day fills in on the next run.

**Checking it**, in the project's SQL editor: `select * from feed_archive.runs order by id desc limit 7;`
**Running it now:** `select feed_archive.start();`
**Stopping it:** `select cron.unschedule('feed-archive');`

**Deploying:** the function through the management API (`functions/deploy?slug=feed-archive`, with
`verify_jwt: false`, files `index.ts` and `parse.mjs`), then `sql/archive.sql` as a query. It isn't one of the
Editions migrations, so it doesn't appear in their history.
