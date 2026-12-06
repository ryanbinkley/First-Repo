# Editions and each reader's mix: a proposal

The owner's brief (Dec. 6, 2026), and a first proposal for what to measure, where to keep it and how to turn
it into each reader's editions. For discussion; nothing here is built yet.

## The brief

- **Editions.** The reader chooses two a day (recommended), the **Early Edition** and the **Late Edition**, or
  one **Daily Edition** in the morning. The Early Edition arrives at a time the reader picks between 7 and 11
  a.m., the Late Edition between 3 and 7 p.m.
- **Eight stories each**, a number that may change with readers' behavior.
- **The goal:** stories that engage the reader enough to read all eight. Readers who often tap **More** at
  the end are a good sign.
- **Order of an edition:**
  1. Stories the reader saved, from the last edition. A saved story that isn't read on this second showing
     leaves the editions and stays in the Saved Edition. (The app works this way today.)
  2. Then a mix of three sources:
     - what the reader told us they want (onboarding);
     - what their behavior shows they want;
     - the editors' judgment, as homepage position.
- **The mix is each reader's own.** It's tuned from that reader's data, and the way it's tuned will itself be
  adjusted over time.

## What to measure

Read means two-thirds of the way through the text, as the app counts it today. "Shown" is a story put in an
edition.

### 1. Each story shown in an edition

This is the main unit. Every other measure is built from it.

| Measure | What it tells us |
|---|---|
| Context: edition (Early, Late, Daily), slot 1–8, why it was picked (saved, stated, behavior, editors), its homepage position then, section, topics, places, author, staff or wire, length, photo or not, age when delivered | What was offered, so every outcome below can be tied back to the source that chose it |
| Time on its card before moving on; swiped past without opening | Interest from the headline and photo alone, and skips |
| Opened or not, and how soon after the edition was opened | The headline's pull |
| Furthest point reached (0–100%); read (two-thirds); finished (reached the author card) | Depth: the strongest everyday signal |
| Reading time against the time its length needs | Reading or skimming |
| How they left: read to the end, swiped to the next story partway, back to the edition, left the app | Where a story lost them |
| Save, clip, unsave, unclip | Strong interest, kept for later |
| Gallery opened; Rabbit Hole links opened, and their topics; links in the text opened | Curiosity beyond the story itself |
| A saved story read on its second showing, or not | Whether saving predicts reading |
| (Later) Share; "less like this" | Strongest positive and negative signals; neither control exists yet |

### 2. Each edition

| Measure | What it tells us |
|---|---|
| Delivered at; notification opened (once there are notifications); opened at, or never | Whether the timing suits them |
| Stories seen, opened and read, out of 8 (completion) | **The main goal** |
| The last slot reached, if they stopped early | Where editions lose readers |
| Reached the end card; tapped **More of Today**; stories read after it | Appetite beyond eight: the edition-size signal |
| Sessions and total time in the edition | Effort and habit |
| Visits to the Saved and Clippings editions | How much they use the bins |

### 3. Each reader over time

| Measure | What it tells us |
|---|---|
| Their choices: one or two editions, delivery times, and any changes | What they asked for |
| Onboarding answers: topics, sections, places, kinds of story (news, features, opinion, sports…) | The "stated" source of the mix |
| Editions opened of those delivered (last 7 and 28 days), streaks, when they actually read compared with the delivery time | Habit, and whether to suggest another time |
| Completion and More taps, trending | Whether the mix is getting better for them |

### 4. What the engine works out from these

These are derived from the measures above, not recorded directly.

- **Interest scores** per topic, section, place, author and kind of story. They come from opens, depth, saves,
  clips and Rabbit Hole picks, with recent behavior counting most (for example, a two-week half-life).
- **How well each source predicts what they read.** For stated, behavior and editors' picks: does that source
  rank the stories they read above the ones they skipped? This is what sets each reader's mix.
- **Fatigue:** topics they open less often after seeing a lot of them.
- **Edition size:** steady More taps leave room for more stories; steady stops before eight call for a
  different order first, then perhaps fewer stories.

## Where to keep it (recommendation)

- **On the phone:** a log of events, each with a time, edition, story, kind and value. It goes in a small
  local database, a few hundred events a day at most. The reader's profile (interest scores and their mix) is
  worked out from it on the phone. This works without accounts or a server, and the reader's history stays on
  their phone.
- **On a server ADN controls:** an anonymous reader ID and the events, or daily summaries of them. This is how
  defaults are tuned across readers, how edition sizes are compared, and how a reader's mix can follow them to
  a new phone. It needs a privacy policy line and the App Store's privacy label. With no tracking across other
  companies' apps, iOS's tracking prompt isn't needed.
- **Story tags:** to match stories with what readers want, every story needs its section, topics and places.
  ADN's content API (read access is already set up) carries sections and tags. Places (Anchorage
  neighborhoods, Mat-Su, Kenai, Bush Alaska…) may need a list of our own.

## The engine, in stages (recommendation)

1. **Rules on the phone, explained.** Each candidate story gets a score:
   - score = stated weight × stated match + behavior weight × behavior match + editors' weight × homepage
     position.
   - Rules apply on top of the score: saved stories first; at most so many from one section; one slot to try
     something outside their usual (so the mix keeps learning and doesn't narrow).
   - Each pick carries its reasons ("why this story"), shown in feedback notes as the framing's are, so the
     rules can be tuned from notes.
   - A new reader starts mostly from onboarding and the editors, with behavior counting more as their data
     grows.
2. **Each reader's mix learned.** After each edition, the weights move a small step toward the source whose
   picks they actually read, within limits, so the editors' judgment never drops below a floor.
3. **Across readers, on the server:** tune the starting mix and the limits, compare edition sizes, and find
   what readers like this one read.

## Open questions

- Is the ingestion engine the onboarding questions, or something more?
- Should the biggest news (the homepage's top story or two) always make the edition, whatever the mix?
- Whose server, and should a reader's mix follow them to a new phone (accounts)?
- When the reader opens the app before an edition's time, do they see the last one, with More of Today?
