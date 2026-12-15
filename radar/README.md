# Radar — cash threat detection

Radar is a single-file dashboard for the weekly 13-week cash forecast. It replaces
the Northrim → Forecast tab workflow with:

- **Overview** – cash today, lowest projected point (with a minimum-cushion warning),
  cash in 13 weeks, and last week's actual vs. forecast.
- **13-week forecast grid** – calendar-style: click a number to change it, drag it to another
  week to move it (asks "just this week" or "this and all future weeks"). One-time items are
  amber pills you can drag or click to edit. **+ Add item** adds one-time or recurring items;
  click a line name to edit its schedule. Undo with the button or Ctrl/Cmd+Z.
  Schedules: every week, every other week, set weeks of each fiscal period (follows the 5-4-4
  calendar, so it doesn't drift after a 5-week period, e.g. carrier checks in weeks 1 and 3),
  monthly/quarterly/yearly, or none.
- **Significant future outflows** – one-time, hand-adjusted, and monthly/quarterly/yearly
  outflows over a threshold (default $10k) in the next 13 weeks.
- **Bank import** – close each week: drop the bank file, enter outstanding checks, check the figures, one button.
- **Last week vs. forecast** – the closed week's actuals against its forecast, plus *Corrections* for a late
  or corrected Cash Report figure (outstanding checks, circulation).
- **Settings & new week** – starting cash, cushion, the bank sorting rules, and a "Start next week" button
  for moving on without a bank file.

Edits are kept in the browser automatically; **Save a copy** downloads a new HTML file
with all changes baked in. Open that file next time.

## Files

| File | Purpose |
|---|---|
| `dashboard.html` | The dashboard (contains made-up sample data so it opens on its own) |
| `sample-data.json` | Example of the data format (fictional numbers) |
| `build.py` | `python3 build.py my-data.json out.html` – builds a dashboard with your data |

Real data files are **not** stored in this repository (see `.gitignore`).

## Roadmap

1. ✅ Dashboard + editable assumptions
2. ✅ Import the weekly Northrim CSV and auto-categorize into actuals
3. Supabase database (schema, change log, security tests in `supabase/`) – next: connect Radar to it
4. Direct bank connection (replaces the CSV download)
5. Open WebUI finance tools; hosting for the team

## Look & feel

Two views, toggled with the button in the top-right:
- **Scope** (default) – WWII radar CRT: phosphor green on dark, amber warnings, faint scanlines.
- **Table** – the ops-room plotting table: map paper and olive-drab ink (good for printing).

Fonts (Press Start 2P, VT323, IBM Plex) load from Google Fonts; offline it falls back to system fonts.
The sweep animation stops when the viewer's system asks for reduced motion.

## Weekly bank import

The **Bank import** tab asks for the week after the last closed one, in two steps (either order):

1. **Bank file** – the Northrim *Account Activity* CSV for that week (all accounts in one file), Excel, or BAI2.
   Each transaction is sorted by the *sorting rules* in Settings (first match wins; transfers between
   our own accounts are ignored).
2. **Outstanding checks** – end of week, from the Cash Report (O/S Checks & Wires). Blank means unchanged.
   The bank file only shows what cleared, so the change goes to the AP line to keep cash "net of O/S checks".

Radar then shows the ending cash against the forecast. **Close the week** moves Radar to that week, saves the
actuals and sets Cash today to the actual ending cash. If any transaction has no category, Radar says so
and the list opens so you can pick one.

- A file for a week that's already closed offers **Redo** (replaces that week's actuals).
- A file for a later week offers to skip the weeks in between (they keep their forecast).
- A late or corrected Cash Report figure for a closed week goes in **Last week vs. forecast → Corrections**.

## Weekly email (Publish update)

In the shared Radar, **Publish update** builds the week's dashboard as an email (summary boxes, the "since last week"
sentence, the chart, big payments in the next 4 weeks and the month-end outlook) and shows a preview.

- **Send to**: everyone with Radar access, plus an email list of people who aren't Radar users (add or remove them
  right there; only editors and admins see the list). Untick anyone who shouldn't get it this week.
- **Send from radar@adn.com** (once connected in Settings → Email) sends it straight away from Radar's own address;
  replies come to whoever sent it. Works on any device.
- **Copy & open Mail** copies the email and opens a new message in your mail app with the recipients and subject
  filled in: click in the message, paste, and send. Works on a Mac, iPhone or iPad.
- **Download for Mac Mail** saves an email file. Open it (it opens in Mail), then **Message → Send Again** (⇧⌘D)
  makes it a new message with everyone filled in. Outlook opens the same file as a draft.

Whichever way it goes out, Radar records the update once (who, when, the headline numbers) and saves that week's
month-end outlook.

## Hosted version (Supabase)

`python3 build.py --cloud <supabase-url> <publishable-key> docs/index.html` builds the connected page
(no data inside). People sign in with an emailed link; edits save live to Supabase, every change is
recorded in the change log, and other open copies update automatically. "Download backup" saves an
offline copy. The repo's `docs/` folder can be served with GitHub Pages.

### What Radar sees (Radar's own forecast)

In the hosted version Radar tests patterns in the line history against your past forecasts and suggests
per-line corrections, with the reasons; its forecast shows as the "Radar" bars on the chart. Circulation receipts and
all other deposits are judged **together** as customer receipts, because the bank import sorts some deposits
between them (one line's miss is often the other's gain). Any change is split between the two lines in proportion
to the plan, and last week's variance questions ask about the combined total too.
