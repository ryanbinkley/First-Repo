# Editions and each reader's mix

The owner's brief and decisions (Dec. 6, 2026), what's built, and the plan for the rest: what to measure,
where to keep it, and how to turn it into each reader's editions.

## Decided

- **Editions.** The reader chooses:
  - two a day (recommended): the **Early Edition**, at a time they pick between 7 and 11 a.m., and the
    **Late Edition**, between 3 and 7 p.m., 8 stories each;
  - or one **Daily Edition**, 16 stories, in the morning (or the afternoon; see the next point).
- **Suggesting one edition.** A reader of two editions who regularly engages much less with one of them is
  offered a single Daily Edition at the time of the other: in the morning if the Late Edition is the weak one,
  in the afternoon if the Early Edition is. A suggestion only; the reader decides.
- **Edition size follows the reader.** A reader who keeps tapping **More** gets 9, 10, 11 stories, as many as
  their behavior says they want.
- **The aim:** at the end of the day the reader feels they got a full accounting of the news, as if they'd
  finished the paper. That takes a mix of sections, kinds of story and subjects. Some readers will want four
  stories in the morning and four in the afternoon. Some will read only the headline of a story they already
  know.
- **The order of an edition:**
  1. **The homepage's top three stories the reader hasn't read**, whatever else is saved or scored. Big news
     comes first, even when it's three stories on one event. *(Built.)*
     - A top-three story the reader swiped past on the edition (never opened) can lead one more edition; after
       that it doesn't come back. One they opened doesn't come back as a top story. *(Built Dec. 12, 2026.)*
       To revisit with tester data: see below.
  2. **Saved stories** from the last edition. A saved story gets one turn in an edition. If it isn't read
     there, it leaves the editions and stays in the Saved Edition. *(Built.)*
  3. **The mix** of three sources, each reader's own:
     - what they told us they want (onboarding);
     - what their behavior shows;
     - the editors' judgment, as homepage position.
- **Read stories never come back** in an edition. *(Built.)*
- **Stories seen don't keep coming back.** A story whose card the reader saw and swiped past isn't put in a
  later edition or in More of Today (a top-three story gets one more turn: above). One they opened isn't put
  in an edition again, read or not. A card they never got to doesn't count. (The owner, Dec. 12, 2026, on two
  features in three editions running: "Why do they keep coming up.") *(Built.)*
- **New means the last three days.** A story published more than three days before goes in an edition only
  when nothing newer is left to fill it, at the end; never in More of Today, never as a top story. adn.com's
  latest stories follow the homepage's, so there's more to draw from (the owner, Dec. 11, 2026: "there are
  old stories included in my edition. Why is that?"). *(Built.)*
- **Lasting content is spread across the day's editions.** Letters, advice columns and the like don't go
  stale by afternoon, so a reader of two editions gets them in both, not all at once: ten letters in the
  morning go five in the Early Edition and five in the Late; three advice columns go over the two editions.
  The aim is that readers see all of what they engage with, spread over the day. A Daily Edition reader gets
  them all in the one edition.
- **Advice columns** are included for readers who engage with them (onboarding is the first sign), and left
  out for those who don't.
- **Between editions,** the app shows the last edition's unread stories, then fills with More of Today.
- **Onboarding** (the "ingestion engine") is how readers tell us what they want; see Onboarding below.
- **Opinion:**
  - Op-eds go in the edition like other stories, labeled **Opinion** on the card. News cards carry no
    section label.
  - Letters to the editor are gathered on one page; see Opinion and letters below.
- **Accounts** come when the app goes live: subscribers sign in through the paywall, and the data goes to a
  customer data platform (CDP), ADN's current one or one built in-house.
- **Our own light CDP for testing first** (hundreds of testers), plugged into ADN's CDP later. Public release
  may need something sturdier; see Our own CDP below.
- **A bank of stock art** for stories that come without real art; see `art-bank.md`.

## The main measure: engagement

The everyday test is simple: **did they finish the edition, or tap More?** "Finished" means they reached the
end card, having seen every story, whether or not they read each one.

Engagement adds three things to that:
- **thoroughness:** how much of the edition they got through;
- **promptness:** how quickly they got through it, in one sitting or over a few hours;
- **consistency:** whether they do it edition after edition.

A starting definition, to be tuned once there's data:

- **Thoroughness of an edition** = (stories seen + stories read) ÷ (2 × the edition's size), plus 0.25 if they
  tapped More.
  - Seeing a story's card counts for half. Reading it (two-thirds of its text, below) counts for the rest.
  - So a reader who takes some stories from the headline alone still scores well.
- **Promptness:**
  - 1 if they finished in their first sitting;
  - 0.75 if they finished within three hours of opening the edition;
  - 0.5 if they finished later that day;
  - 0 if they didn't finish.
- **Engagement** = the average of thoroughness × promptness over every edition delivered in the last 14
  days. An edition never opened counts as 0, which builds consistency in.
- **Engaged readers** are those above a line we set from the data.
- **Churn:** how often readers at each level of engagement cancel or stop opening the app. This needs the
  paywall's cancellations joined to the app's data. It is the check that engagement is the right goal.

## Reading: depth and pace (built)

A story isn't simply read or unread. The app keeps, for each story, how far into it the reader got and how much
of it they actually read (`EditionsCore/Reading.swift`):

- **The text is divided into 20 parts**, 5% each.
- **Reading credit.** While text is on screen, each second is shared among the words on screen. The most a
  reader can take in is 15 words a second (900 a minute). That's three or four times a usual pace, and faster
  than skimming.
- **A part counts as read** once 85% of it has been on screen that long.
- **Fast flings don't count.** A fling down to The Rabbit Hole moves the text past in a fraction of a second,
  so it reads nothing. Scrolling steadily much faster than 900 words a minute reads nothing either. Before,
  a fling past two-thirds of the text counted the story as read and took it out of the Saved Edition.
- **Read** = two-thirds of the text read (14 of its 20 parts), wherever in the story those parts are.
- **Also kept for each story:**
  - the furthest point reached;
  - whether the reader reached the end of the text;
  - time spent with text on screen;
  - pace, in words a minute.
- **Feedback notes** carry a Reading line for the story on screen. For example: "73% of the text on screen,
  70% read (about 310 words a minute); counts as read".
- **For now, one approximation:** words are taken to be spread evenly down the text, with photos counted as
  text.

## What to measure

### 1. Each story shown in an edition

This is the main unit. Every other measure is built from it.

| Measure | What it tells us |
|---|---|
| Context: edition (Early, Late, Daily), slot, why it was picked (top three, saved, stated, behavior, editors, a try outside their usual), each source's score and the reader's mix at the time, its homepage position, section, topics, places, author, staff or wire, length, photo or not, age when delivered | What was offered and why, so every outcome below can be tied back to the source that chose it, and any pick can be explained |
| Time on its card before moving on; swiped past without opening | Interest from the headline and photo alone, and skips |
| Opened or not, and how soon after the edition was opened | The headline's pull |
| Depth (built): the furthest point reached, which of the 20 parts were read, read (two-thirds), reached the end | How engaged they were, not only whether they read it |
| Pace (built): time with the text on screen, words a minute | Reading or skimming |
| How they left: read to the end, flung past the rest of the text to The Rabbit Hole, swiped to the next story partway, back to the edition, left the app | Where a story lost them; a fling past the rest is a bored reader, not a finished one |
| Save, clip, unsave, unclip | Strong interest, kept for later |
| Gallery opened; Rabbit Hole links opened, and their topics; links in the text opened | Curiosity beyond the story itself |
| A saved story read on its turn, or not | Whether saving predicts reading |
| Rating, during the onboarding period: up, meh, down | What they want to see, said outright |
| (Later) Share; "less like this" | Strongest positive and negative signals; neither control exists yet |

### 2. Each edition

| Measure | What it tells us |
|---|---|
| Delivered at; notification opened (once there are notifications); opened at, or never | Whether the timing suits them |
| Stories seen, opened and read, out of the edition's size | Thoroughness |
| Finished (reached the end card), and when: first sitting, within hours, later | **The main goal**, and promptness |
| The last slot reached, if they stopped early | Where editions lose readers |
| Tapped **More of Today**; stories seen and read after it | Appetite beyond the edition: its size grows from this |
| Sittings and total time in the edition | Effort and habit |
| Visits to the Saved and Clippings editions | How much they use the bins |

### 3. Each reader over time

| Measure | What it tells us |
|---|---|
| Their choices: two editions or one, delivery times, and any changes | What they asked for |
| Onboarding ratings (and any questions we ask) | The "stated" source of the mix |
| Editions opened of those delivered (last 7 and 28 days), streaks, when they actually read compared with the delivery time | Habit, and whether to suggest another time |
| Engagement, trending; edition size | Whether the mix is working for them |
| Cancelled or stopped opening the app, and when | Churn, against engagement |

An engagement engine that notices a reader drifting away and nudges them comes later. It will use these same
measures.

### 4. What the engine works out from these

These are derived from the measures above, not recorded directly.

- **Interest scores** per topic, section, place, author and kind of story. They come from:
  - ratings;
  - opens and depth;
  - saves and clips;
  - Rabbit Hole picks.

  Recent behavior counts most, with a two-week half-life to start.
- **How well each source predicts what they read.** For stated, behavior and editors' picks: does that source
  rank the stories they read above the ones they skipped? This is what sets each reader's mix.
- **Fatigue:** topics they open less often after seeing a lot of them.
- **Edition size:**
  - Steady More taps add a story. To start: one more when they tap More and read at least one more story in
    three of their last five editions.
  - Steady stops before the end call for a better order first.

## Where to keep it

The data must outlast the app on any one phone. A reader who deletes the app or stops subscribing stays in the
data set.

- **On the phone:** the working copy.
  - A log of events, each with a time, edition, story, kind and value.
  - From it, the reader's profile (interest scores, their mix and their edition size).
  - It works offline, and the phone builds each edition from it.
- **On a server:** every event is sent there too, under an anonymous install ID, and it is the record.
  - When readers sign in through the paywall, the install ID is joined to their subscriber ID.
  - From then on their history follows the account to a new phone.
  - It stays in the data set if they delete the app or cancel, and is deleted on request under the privacy
    policy.
  - Events are shaped the way CDPs take them ("identify" a reader, "track" an event with its properties), so
    the same stream can go to ADN's CDP or to one built in-house.
  - This needs a privacy policy line and the App Store's privacy label. There's no tracking across other
    companies' apps, so iOS's tracking prompt isn't needed.
- **Story tags:**
  - Every story needs its section, topics and places.
  - ADN's content API carries sections and tags.
  - Places (Anchorage neighborhoods, Mat-Su, Kenai, Bush Alaska…) may need a list of our own.
  - Found (Dec. 15, 2026, from ADN): not every story has tags. The editors use them to group stories about
    special events and topics (an election, the Olympics, a column like Open & shut), not for subjects like
    sports, education or the budget. Every story is published to one or more sections, which can stand in for
    tags. The phone now gets both from the content API through the story service (`Story.sections`,
    `Story.tags`), so ADN builds nothing: the owner, "if we can get the same info without him having to build
    something, then let's just do that". The sections sharpen each story's topic and place; the tags are what
    the story profiles' storylines (below) can start from.

## Our own CDP (for testing, then release)

A light service of our own, for hundreds of testers, built so it can grow or hand its data to ADN's CDP.

- **What it does:**
  - takes in events from the phones, in batches, whenever they're online;
  - keeps each reader's identity: an install ID now, joined to their subscriber ID once they sign in;
  - keeps every edition each reader got, with each story's reasons ("Why this story");
  - answers questions about the data: by reader, by story, by edition, by version of onboarding;
  - deletes a reader's data on request;
  - later, sends the same events on to ADN's CDP.
- **How:** a Postgres database on **Supabase**, which the owner already uses (Radar and Flight Plan run
  there). Editions gets a project of its own in the same organization, so readers' data stays apart from
  Radar's. The phones send events straight to it through an insert-only entry, under row-level security, so
  no server of our own is needed at first.
  - Tables: readers, events, editions (with each story's reasons), and story tags.
  - Hundreds of testers send a few hundred events a day each, tens of megabytes a day: small for Postgres.
  - At public release (tens of thousands of readers), the same design holds with the events table split by
    month. Past that, raw events would go to a data warehouse or to ADN's CDP, in the same shape.
- **The phone** keeps its own log, sends it in batches, and keeps anything not yet sent until it is.
- **Built (Dec. 6):** the project, its tables (readers, events, editions with each story's reasons, the art
  bank) and access rules, tested locally and against the project: each phone signs in as a guest, adds its
  own rows and reads only those. See `editions/supabase/README.md`.
- **The app's side, built (Dec. 6):** the phone keeps its log in a file until it's sent, and sends it in
  batches (when the app opens or goes to the background, and every 50 events). It records each edition with
  each story's reasons, cards seen, stories opened and left (how much was read, how long), stories counted
  as read, Save, Clip, More taps, reaching the end of an edition, and opening and leaving the app. Its row
  carries the ID its feedback notes carry, so notes and reading data can be put side by side.

## Revisit with tester data

Rules set by judgment, to check once testers' data comes in:

- **A top-three story shown again after being swiped past.** How often is it swiped past the second time too?
  If often, change the rule (for example, show it only once).
- **Reading:** the fastest pace counted as reading (900 words a minute), and how much of a part must be read
  (85%).
- **Engagement:** the weights in thoroughness and promptness, and the line for "engaged".
- **Edition size:** the rule for adding a story after More taps.
- **Onboarding:** how many stories to rate, which ones, and how long the rating period runs.
- **The editors' share of each story's score:** a third to start (the owner asked for this to be checked).
  With a month of testers' data, replay their editions with the editors at a fifth, a third and a half, and
  see which ranks the stories they read highest; also check that big news still reaches readers whose own
  scores point away from it.
- **Suggesting one edition:** how much weaker one edition must be, and for how long, before we suggest it.

## Why this story

Every story put in an edition carries its reasons, kept with its "shown" event:
- the rule or source that placed it;
- each source's score and weight;
- the reader's mix at that moment.

So any pick can be traced for any reader: on the server by reader and story, and during testing in the feedback
note for that story, as a "Why this story" line beside the photo's framing reasons.

## The engine, in stages

1. **Rules on the phone, explained.**
   - The top three first, then saved stories.
   - Every other candidate gets a score: stated weight × stated match + behavior weight × behavior match +
     editors' weight × homepage position.
   - Rules on top of the score:
     - at most so many stories from one section;
     - a spread of sections and kinds of story, so the edition reads as the day's news;
     - one slot for something outside their usual, so the mix keeps learning and doesn't narrow.
   - A new reader starts from onboarding and the editors. Behavior counts more as their data grows.
   - **The starting mix:** the editors' order is a third of each story's score, the reader's own (ratings,
     then behavior) two-thirds (the owner, Dec. 10, 2026: "at least to start"; to verify, below). Version 1
     of onboarding weighs one "Very" more than that (it puts a story ahead of every story not rated); the
     third applies from stage 2.
2. **Each reader's mix learned.** After each edition, the weights move a small step toward the source whose
   picks they read, within limits. The editors' judgment never drops below a floor.
3. **Across readers, on the server.**
   - Tune the starting mix and the limits.
   - Compare edition sizes and onboarding versions.
   - Find what readers like this one read.

## Story profiles (proposed, Dec. 10, 2026)

The phone knows two things about a story now: its topic and its place, from its adn.com address and the
places it names. That's enough for onboarding, but too coarse to learn a reader by: "politics" covers both
the Legislature's budget fight and a city council race.

**The proposal:** read each story once, on the server, when it's published, and write a profile of it from
fixed lists of answers, the same profile for every reader. The phone gets the profiles with the stories, and
each reader's taste is learned against the parts of the profile.

### What a profile holds

| Part | Examples | Why it matters |
|---|---|---|
| Subject, broad and specific | politics, then the state budget, the PFD, the Anchorage Assembly | "Politics" is too wide to learn from |
| Storyline | the ongoing story it's a chapter of: a school district's budget gap, this year's Iditarod | A reader following a story gets each chapter; one who isn't doesn't get every update |
| Places, finer | the town or neighborhood (Spenard, Wasilla, Bethel); where it happens and where it matters | Readers care about their own corner |
| People and organizations | the Assembly, the school district, a coach, a musher, each with their role | Names readers follow |
| Kind | breaking news, update, explainer, feature, profile, investigation, analysis, column, review, guide, obituary | Some readers love features; others want only the news |
| Tone | serious or light, grim or hopeful | An edition's balance; readers who skip grim news |
| Stakes for the reader | money (taxes, the PFD, prices), safety, getting around (closures, weather), none | "What affects me" may predict reading better than subject |
| How long it lasts | today only, this week, lasting | Lasting stories spread across the day's editions (Decided, above) |
| Depth | length, how dense with numbers | Readers who finish long stories, or don't |
| Who it's for | parents, outdoors people, business owners, Alaska Native communities, newcomers | Audiences that cut across subjects |
| Origin | staff, wire or contributor; the author | Known already |

Start with six: subject (both levels), storyline, place, kind, tone and stakes. The rest come in only if
they earn their place (below).

### How it's made

- **A job on the server**, in the Editions project, reads each new story: its headline, text, captions,
  section, and the editors' tags where adn.com has them. Claude fills in the profile from the fixed lists,
  with a one-line reason for each part, and the profile goes into the database. Story text stays on the
  server, never in the public repo.
- **The lists are ours**, so one story's profile compares with another's. The storyline is the one free
  part: a new story is matched to the storylines already open before a new one is started.
- **The phone's own reading** (the address and the places named) stays as the fallback when a story has no
  profile yet.
- **Checking:** 50 recent stories are profiled; the owner marks each part right or wrong on a page; the
  instructions are fixed until the profiles agree with the owner. Then a spot check each week.
- **Cost:** about 100 stories a day. With a large Claude model, roughly $3 to $4 a day; with a small one, a
  few dollars a month. Both run on the same 50 stories, and the comparison decides.
- **To settle first:** that ADN is fine with its stories' text going to Anthropic's API for this, and an API
  key for the job.

### How it shapes each reader's editions

- Each part is something a reader has a score for, from their ratings and their behavior, as topics and
  places are now.
- **Fine parts lean on broad ones** while there's little to go on: reading three stories on the school budget
  raises "the school budget" most, and education and Anchorage a little. A fine score counts on its own once
  there's enough behind it, so a new reader isn't judged on one story.
- **Storylines:** a reader who has read the earlier chapters gets the next one; one who has skipped two
  chapters isn't given a third.
- **"Why this story"** can say it plainly: "you've read every chapter of the school budget story", "you
  read explainers to the end".
- **Onboarding** can choose its 8 to cover kinds and tones, not only sections.
- **An edition's spread** ("a spread of sections and kinds of story", above) uses the profile's kind and
  tone.

### Which parts earn their place

Each part is tested by replay on testers' data: with it, are the stories they read ranked above the ones they
skipped, better than without it? A part that doesn't help is left out of the ranking (kept in the profile,
for the next test).

## Onboarding

### Version 1 (built, Dec. 10, 2026)

- **First launch:** 8 stories as their edition cards over their photos, "How interesting is this?" (the owner's
  words), answered Not really, Somewhat or Very (left to right, thumbs down to thumbs up). Back (or a swipe right) changes an answer; Skip goes on. Then
  Your editions, then the first edition, already ranked by the answers.
- **Which 8:** one each of politics, the outdoors, sports, a place outside Anchorage, opinion, business,
  national and world news, and last arts and food (version "1a") or an advice column ("1b"), half the readers
  each. Stories with a photo from the last four days, from the homepage after its top three, then adn.com's
  latest stories; not crime or tragedy. A kind the feed doesn't have is filled by a kind not yet in the 8.
- **What a story is about** (the phone works it out, as adn.com's feeds carry no tags): its topic from the
  section in its address, its place from the section or the places it names first, and whether it's a wire
  story. Since Dec. 15, with the other sections a story is published to, from the content API (see Story
  tags): one filed under plain Alaska news, or under a place, takes its topic from them, and one with no place
  in its address can take its place from them. On that day's homepage, 7 of 32 stories had only Alaska news
  from their address.
- **Ranking:** after the top three and saved stories, each story's place in the editors' order and the reader's
  interest in its topic and place, together (an answer counts for a little, more answers for more). One slot
  goes to a story outside what the reader rated. "Why this story" names the answers behind each.
- **The onboarding period:** for two weeks, a story ends with the same question, under the author card, when
  the reader has rated fewer than 3 stories of its topic (or rated that story already). Your editions has
  "Rate stories again".
- **Recorded:** `story_rated` (each answer, with the story's topic, place and the kind it stood for),
  `onboarding_started`, `onboarding_finished`, and the reader's version on their row (`onboarding_version`).
- **Not yet:** ratings from what readers read (the behavior side), and versions with 5 or 10 stories.

### The plan

- **First launch:**
  - The reader rates 5 to 10 recent stories (from the last few days), chosen to cover sections, kinds of
    story and places.
  - Each story has three choices: up, meh, down.
  - The question is "Is this what you want to see?", not "Do you like this story?"
- **The onboarding period:**
  - For the first week or two, the same three choices sit at the end of each story, below the author card.
  - We ask less often as the engine learns, and stop when the reader's interest scores have settled.
  - The ratings are the "stated" source.
- **Versions to test** (each reader's version is kept with their events, so the versions can be compared on
  engagement after two and four weeks):
  - how many stories to rate at first: 5, 8 or 10;
  - which stories: the editors' top, a spread across sections, or each one picked from the answers so far;
  - ratings alone, or with a question or two (topics, places);
  - how long the onboarding period runs.

## Opinion and letters

- **Op-eds** go in the edition's flow like any story, with **Opinion** where the card would show a section.
- **Letters to the editor:**
  - Letters are gathered into one page, one slot in the edition, "Letters to the Editor". With two editions,
    each edition's page holds its share of the day's letters (see "Lasting content" above).
  - The page has one photo, from the art bank, matching the subject of its first letter; we choose which
    letter goes first (see `art-bank.md`).
  - Each letter has its headline, text and signer.
  - A short break separates letters, the same as the break before the author card.
  - Reading is measured letter by letter.
  - We start this way and see how readers take it.
- **The feed's markers:**
  - Opinion pieces are in adn.com's opinion section; the app already uses that to rank them.
  - How letters are marked in the content API is still to be confirmed.

## Build order

1. **Done:**
   - reading depth and pace, so a fling no longer counts as read;
   - the top three first;
   - read stories never put in an edition again.
2. **The editions:**
   - Early and Late, or Daily, with their times and sizes (8 or 16); *(built)*
   - a reminder when each is ready, on or off for each, at the reader's times; *(built)*
   - their names on the masthead and end card; *(built)*
   - between editions, the last edition's unread stories, then More of Today; *(built)*
   - the top-three repeat rule, and stories swiped past or opened not coming back; *(built)*
   - letters and advice columns spread across the day's editions.

   The reader chooses in onboarding, and can change it from the masthead. *(Built: Your editions is
   onboarding's last step.)*

### How the editions work (built)

- **When:** two a day to start with, the Early Edition at 7 a.m. and the Late at 5 p.m., each with a reminder.
  The reader changes them in **Your editions**, opened from the edition's name on the masthead: two a day or
  one, each time to the minute within its hours (Early 7 to 11 a.m., Late 3 to 7 p.m., Daily either), and each
  reminder on or off. The phone asks to allow notifications the first time Done is tapped there.
- **An edition lasts until the next one's time.** It's made when the reader first opens the app in its time,
  from the homepage then, and kept on the phone. Coming back to it shows its stories not yet read; new stories
  from adn.com go to More of Today. An edition made from stories fetched before its time (the phone's last
  feed, while adn.com answers) is made again from the new ones, and its saved stories get their turn back.
- **The next edition** comes when the app opens after its time, or from a tap on its reminder. If the reader is
  in the app when it comes, the end card offers it ("Your Late Edition is ready"); otherwise the end card says
  when it comes.
- **Changing the times:** a new plan (two or one) brings its edition at once. A new time for the edition on
  screen keeps it until the next edition's time; a time that makes the other edition due now brings that one.
- **Reminders** are made on the phone, one a day at each edition's time, so they come without a connection;
  they're set again at each launch and whenever the times change. One that comes while the app is open shows as
  a banner.
3. **The event log on the phone,** with "Why this story" in feedback notes. *(Built.)*
4. **Opinion and art:** the Opinion label, the Letters page, and the art bank.
5. **Onboarding:** the first-launch ratings, the ratings at the end of stories, and versions. *(Version 1
   built.)*
6. **The engine:** scores and rules, each reader's mix learned, edition size from More taps, and the
   suggestion of one edition at the reader's stronger time.
7. **Our CDP:** events sent, readers joined to accounts, and the questions above answerable from it.

## Open questions

- Our CDP: Supabase, its own Editions project (created Dec. 6).
- The art bank's questions, in `art-bank.md`.
