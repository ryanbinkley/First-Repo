# Editions and each reader's mix

The owner's brief and decisions (Dec. 6, 2026), what's built, and the plan for the rest: what to measure,
where to keep it, and how to turn it into each reader's editions.

## Decided

- **Editions.** The reader chooses:
  - two a day (recommended): the **Early Edition**, at a time they pick between 7 and 11 a.m., and the
    **Late Edition**, between 3 and 7 p.m., 8 stories each;
  - or one **Daily Edition** in the morning, 16 stories.
- **Edition size follows the reader.** A reader who keeps tapping **More** gets 9, 10, 11 stories, as many as
  their behavior says they want.
- **The aim:** at the end of the day the reader feels they got a full accounting of the news, as if they'd
  finished the paper. That takes a mix of sections, kinds of story and subjects. Some readers will want four
  stories in the morning and four in the afternoon. Some will read only the headline of a story they already
  know.
- **The order of an edition:**
  1. **The homepage's top three stories the reader hasn't read**, whatever else is saved or scored. Big news
     comes first, even when it's three stories on one event. *(Built.)*
  2. **Saved stories** from the last edition. A saved story gets one turn in an edition. If it isn't read
     there, it leaves the editions and stays in the Saved Edition. *(Built.)*
  3. **The mix** of three sources, each reader's own:
     - what they told us they want (onboarding);
     - what their behavior shows;
     - the editors' judgment, as homepage position.
- **Read stories never come back** in an edition. *(Built.)*
- **Between editions,** the app shows the last edition's unread stories, then fills with More of Today.
- **Onboarding** (the "ingestion engine") is how readers tell us what they want; see Onboarding below.
- **Opinion:**
  - Op-eds go in the edition like other stories, labeled **Opinion** on the card. News cards carry no
    section label.
  - Letters to the editor are gathered on one page; see Opinion and letters below.
- **Accounts** come when the app goes live: subscribers sign in through the paywall, and the data goes to a
  customer data platform (CDP), ADN's current one or one built in-house.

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
2. **Each reader's mix learned.** After each edition, the weights move a small step toward the source whose
   picks they read, within limits. The editors' judgment never drops below a floor.
3. **Across readers, on the server.**
   - Tune the starting mix and the limits.
   - Compare edition sizes and onboarding versions.
   - Find what readers like this one read.

## Onboarding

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
  - All of a day's letters are gathered into one page, one slot in the edition, "Letters to the Editor".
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
   - Early and Late, or Daily, with their times and sizes (8 or 16);
   - their names on the masthead and end card;
   - between editions, the last edition's unread stories, then More of Today.

   The reader chooses in onboarding, and can change it from the masthead.
3. **The event log on the phone,** with "Why this story" and the edition measures in feedback notes.
4. **Opinion:** the Opinion label, and the Letters page.
5. **Onboarding:** the first-launch ratings, the ratings at the end of stories, and versions.
6. **The engine:** scores and rules, each reader's mix learned, edition size from More taps.
7. **The server:** events sent, and readers joined to accounts.

## Open questions

- Before the CDP is chosen, where should events go? A small collection service ADN runs would put testers'
  data in the data set from the start.
- The Letters page's card: letters have no photos, and the edition is photo-first. What goes on its card?
- In the Late Edition, a top-three story the reader saw on the Early Edition's card and skipped is still
  unread. Show it again, or take skipping it as "I know this one"?
