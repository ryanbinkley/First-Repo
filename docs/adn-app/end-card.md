# The end card: a surprise each time (proposed, Dec. 10, 2026)

The owner, Dec. 10, 2026: "Let's use the end card which is empty now, to gamify engagement. We could show them
their streaks, or praise their engagement, say how many words they read today, praise them for understanding
their commonality better, thank them for supporting ADN, also remind them that tune in this afternoon or
tomorrow, could have one sentence with the weather, or things to look ahead to. Can you propose a list of uses,
as many as you can including these and others you think of. We can delight them with a surprise at the end each
time." ("Commonality" is read here as the reader's community.)

Today the end card says "You're caught up." with a More button, over the day's scenery.

## Decisions (Dec. 10, 2026)

The owner: "I like a lot of these. Let's hold off on games and puzzles for now, but I'd like to build them into a
v2 so remember that. For badges, let's wait as well, we might want a more formal reader recognition system but
it needs some thought. I like the idea of a postcard you can send to a friend, which tells them about the app.
Let's start trying these and measure engagement."

- **Version 2:** games and puzzles (41 the question on today's edition, 42 the weekly news quiz, 50 a puzzle).
- **Waiting:** badges (52), for a reader recognition system to be thought through.
- **The postcard** is the day's scenery as a picture to send a friend, with a line about the app (51 and 24).
  **No link until launch** (the owner: "No link until launch, then we'll decide where it goes later"): the
  message names the app, and where a link goes is decided at launch (`Postcard.appLink`).
- **Built first (version 1):** 1 words read, 4 the streak, 11 the places read about (in words; the map comes
  later), 19 meet the reporter, 22 and 51 the postcard to send, 25 the next edition, 30 saved for later, 31 the
  weather, 32 the daylight, 57 how was today's edition. Weather and daylight are Anchorage's until readers can
  choose their town.

## Measuring it

What the phone records (events, with the reader's random id; nothing about who they are):

- `edition_end`: the reader reached the end card. With the surprise shown (`surprise`, or `none`), the ones it
  could have shown (`candidates`), whether it was held out (`held_out`), the words read today and the streak.
- `end_card_left`: how long the end card was on screen (`seconds`), when the reader moved on or left the app.
- `end_card_tapped`: a tap on the card (`action`: more, postcard, saved, rate_up, rate_meh, rate_down).
- `postcard_sent`: the share sheet closed after a postcard: sent or not (`completed`), and with which app.
- `edition_rated`: the answer to "How was today's edition?".
- Already there: `edition_started`, `card_shown`, `more_tapped`, `reminder_opened`, `app_opened`.

What to watch, for each surprise:

1. **Finishing:** editions read to the end card, of editions started. The main measure; the surprise is its
   reward.
2. **Taps and time:** end cards whose surprise was tapped, and the time on the card.
3. **Coming back:** readers who open their next edition, and how soon. The one that matters most.
4. **Habit:** days read a week, and how long streaks last.
5. **Postcards:** sent per 100 end cards; later, links opened and installs.

Fair comparisons: the surprise is picked at random among those the reader can use that day, and the
candidates are recorded, so each surprise is compared with the others it could have been. Once the app is
public, a tenth of end cards are plain (`EditionStore.endHoldOut`), the baseline. With a few testers the
numbers say whether each surprise works at all; differences between them need a few hundred readers.

The report, in the Editions database (added Dec. 10, 2026; only the database's owner reads it):

- `reports.end_card_finishing`: by build, the day's editions started, readers, and how many were read to the
  end card. The builds before the surprise are the baseline.
- `reports.end_card`: by build, surprise and hold-out: end cards, readers, the share whose surprise was tapped,
  the share who tapped More, the median time on the card, the share who started their next edition within 24
  hours and how many hours later, and postcards sent.

## The card

- **"You're caught up."** stays at the top: the edition has an end, and finishing it is the win.
- **One surprise**, different each time (the list below).
- **A footer line:** when the next edition comes, and one sentence of weather.
- **More**, as now.

## The list

Numbered so the owner can pick. Source says where each comes from: **phone** (what the phone already
records), **public** (free public data), **profiles** (needs story profiles, edition-engine.md), **ADN** (needs
ADN's people or rights).

### Your reading

1. Words read today, with a feel for the size ("about 40 pages of a paperback"). Phone.
2. Minutes read today and this week. Phone.
3. Stories read to the end today. Phone.
4. A streak: days in a row with an edition, forgiving (a missed day a week doesn't break it). Phone.
5. Both editions: "Early and Late, five days running." Phone.
6. Milestones: the 10th, 100th and 1,000th story; 100,000 words; a month; a year. Phone.
7. Personal bests: the longest story read to its end. Phone.
8. Early bird or night owl: "Caught up before 7 a.m. three days this week." Phone.
9. The week in reading, on the week's last edition: stories, words, sections, places. Phone.
10. The year in Editions, in December. Phone.

### Knowing your community

11. Places read about today, lit on a small map of Alaska (the owner liked a map as a background). Phone.
12. The map filling in: "You've read about 34 Alaska communities this year." Phone.
13. Range: "Five sections today: politics, the outdoors, business, sports, opinion." Phone.
14. Curiosity: "You read one outside your usual mix." Phone.
15. The Rabbit Hole: "Three stories deep on the port." Phone.
16. Following a story through its updates: "Four stories on the school budget." Profiles.
17. "Today's stories quoted 23 Alaskans." Profiles.

### The people who make it

18. Thanks for supporting local news, with something specific: "This week ADN reporters covered 14
    communities." Phone (from the stories), wording by ADN.
19. Meet the reporter: one of today's authors, headshot and a line of their bio (the author cards have them).
    Phone.
20. "Today's edition: nine journalists", their headshots in a row. Phone.
21. A line from an editor about today's edition. ADN.
22. About the photo: the scenery's place and photographer. Phone.
23. Subscribe, or give a subscription, for readers who don't subscribe (once the app knows). ADN.
24. Send the edition, or a story, to a friend. Phone.

### Coming up

25. The next edition: "The Late Edition comes at 4 p.m.", with its reminder switch; tomorrow's Early. Phone.
26. A teaser the editors set: "Tonight's Assembly vote will be in the Late Edition." ADN.
27. Things to look ahead to: this weekend's events, games, festivals. ADN.
28. Deadlines that matter: the PFD application, voter registration, election day. Public.
29. Countdowns: the solstice, Iditarod, Fur Rondy, the State Fair, PFD payday. Public.
30. Saved for later: "Three stories waiting." Phone.

### Outside today, in one sentence

31. The weather for the reader's town. Public (National Weather Service).
32. Daylight: "5 minutes 41 seconds more daylight than yesterday." Phone (worked out on the phone).
33. Sunrise and sunset. Phone.
34. Tonight's aurora forecast. Public (UAF Geophysical Institute).
35. Tides, and bore tide days on Turnagain Arm. Public (NOAA).
36. An earthquake people felt: "A 4.1 shook near Willow at 3 a.m." Public (USGS, Alaska Earthquake Center).
37. Air quality and wildfire smoke. Public.
38. Roads and passes in winter. Public (511).
39. The avalanche forecast, in winter, for outdoors readers. Public (avalanche center).
40. Salmon counts in season. Public (Fish and Game).

### Play and surprise

41. One question about today's edition, with a streak of right answers. Profiles.
42. A weekly news quiz, five questions. Profiles.
43. This day in Alaska history, from ADN's archive. ADN.
44. An Alaska fact. ADN (written and checked).
45. A word in an Alaska Native language, only with a language program as partner. ADN.
46. ADN's photo of the week. ADN.
47. A one-tap reader poll, with tomorrow's results. Phone, server.
48. A line from today's letters to the editor. Phone.
49. On weekends, a recipe or trail from the food and outdoors sections. Phone.
50. A puzzle, if ADN has rights to one. ADN.
51. Postcards: each day's scenery goes into an album, "12 of 31 Alaska postcards", with new sets by season.
    Phone.
52. Badges with Alaska names: Cheechako (the first week), Sourdough (a year), Bush pilot (ten rural
    communities), Iron Dog (a 30-day streak). Phone.
53. Celebrations: first snow, the solstice, PFD day, the Iditarod finish; the card changes for the day. Phone.
54. The reader's anniversary with Editions. Phone.
55. "4,812 Alaskans finished today's edition", only when the number is large. Server.
56. The story most readers read that this reader skipped. Server.

### Tell us (and tune the editions)

57. "How was today's edition?", one tap; it feeds the reader's mix. Phone.
58. "What should ADN cover?", a tip to the newsroom. ADN.
59. "More on the port?", from what they read. Phone.
60. Why these stories: "This week leans outdoors and Mat-Su. Change it." Phone.

## How the card picks

- **Earned first:** a milestone, a streak or a badge reached today.
- **Then the timely:** a deadline, a celebration, a quake people felt, a strong aurora night.
- **Then the rotation:** never the same kind two days running.
- **By edition:** the Early Edition leans to the day ahead (weather, daylight, what's on), the Late to the day
  read (words, places, thanks) and tomorrow.
- **Learning:** the phone records the end card seen and its surprise tapped, so the rotation learns what
  readers like, and what each reader likes.

## Rules

- **Calm and finite.** It praises finishing; it never pushes for more reading. Streaks forgive a missed day;
  nothing scolds.
- **True.** Every number is from the phone's own record, never rounded up.
- **Private.** Worked out on the phone; counts of readers only when large; nothing is shown to anyone else.
- **Sources.** Weather, tides, quakes, aurora and fish counts are public. The archive, puzzles, comics and
  editors' lines need ADN.

## First batch (recommended)

Built from what the phone has and free public data: 1 words read, 4 streak, 11 places on the map, 19 meet the
reporter, 22 about the photo, 25 the next edition, 31 weather and 32 daylight, 51 postcards, 57 how was today's
edition.
