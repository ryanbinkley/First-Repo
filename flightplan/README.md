# Flight Plan — the rolling budget

A companion to Radar. Radar watches cash week by week; Flight Plan keeps a rolling plan by month and
category: **engines** that run on a formula from their own history, **boosters** that are named, dated items
with an owner and a confidence, and **thrust** (revenue) against **drag** (expense).

It works on a monthly and quarterly rhythm:

- **Monthly check-in** after each close: how the month landed, engines whose trend moved (accept, adjust or
  keep the old plan), boosters in the next 90 days, anything new.
- **Quarterly session** in five steps: Debrief → Pre-flight → Boosters → Review changes → Lock & file. Locking
  files a frozen *flight plan* with its briefing.
- **Plan of record**: locked once a year on Dec 31, at the plan as it stands then, for MBOs. It starts equal to
  the projection and only drifts as the year unfolds. Years before Flight Plan use that year's budget.

| File | What it is |
|---|---|
| `app.html` | The whole app (one page, no build step). Same look and sign-in as Radar. |
| `build.py` | Makes an offline file with data embedded, or the hosted page connected to Supabase. |
| `chart-bg.jpg` | Faint background: a crop of the FAA Anchorage Sectional (public domain U.S. government chart). |
| `sample-data.json` | A **fictional** company for trying it out and for tests. |
| `tools/make_sample.py` | Regenerates the sample data. |
| `tools/sample_to_sql.py` | Loads the sample into a *test* database to check `fp_state()` against the app. |

The database is Radar's Supabase project, migration
[`20261130000016_flight_plan.sql`](../radar/supabase/migrations/20261130000016_flight_plan.sql); its rules are in
[`radar/supabase/README.md`](../radar/supabase/README.md#flight-plan-migration-16).

## How the numbers are made

- **Actuals** are kept by account line and period (from the same income statement export Radar loads).
  Each line belongs to a category; re-mapping a line re-expresses history. When a statement is loaded, the
  person loading it confirms the last closed period (suggested: the last one whose actuals reach half its
  budget); early postings in open months are kept but the plan uses its projection for them.
- **Engines on autopilot** follow their trend: seasonality from their own full years (up to three), the level
  of the last 12 months (actuals ÷ seasonal weight, as totals), and half of last year's growth carried forward
  (capped at ±20%). If the last three months break from the year by more than half, and they are not a seasonally
  quiet stretch, that is treated as a course change.
- **Set the plan** (pre-flight, the category panel, or a monthly decision) overrides the trend for chosen
  months: a total spread like the trend, an amount each month, or a % above or below the trend. Every change
  writes a logbook entry with its source, basis and confidence.
- **Boosters** add their confidence-adjusted amount (Contracted 95%, Committed 80%, Planned 60%, Idea 30%);
  the best case is shown as upside, never in the plan. Booster lines are lumpy (events, elections), so a booster
  category with no boosters for a year follows the average of the same months in the last two years until
  boosters are entered.
- **Likely range**: each month still ahead adds a typical miss that grows with how far ahead it is (root-sum-
  square). It starts at 15% of an average month's EBITDA and calibrates itself from past flight plans' misses.

## Try it offline

```bash
python3 flightplan/build.py flightplan/sample-data.json flight-plan.html   # open the file in a browser
```

Changes stay in the page; **Save a copy** downloads them.

## Hosted version

```bash
python3 flightplan/build.py --cloud https://<project>.supabase.co <publishable-key> docs/flightplan/index.html
```

People sign in with their Radar account (same members and roles). Add the page's address to Supabase →
Authentication → URL Configuration → Redirect URLs.

Real categories, account lines and figures live only in the database, never in this repository.
