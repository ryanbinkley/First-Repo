# Story engine prototype

Turns stories from the adn.com RSS feed into a swipeable, photo-first edition and a scrolling story mode, making every layout decision automatically. Built for the Dec. 3 mockups.

## Current pipeline (round 8)

Run from a working folder that has a `pipe/` subfolder for inputs and outputs.

| Step | Script | What it decides |
|---|---|---|
| 1 | `feed.py` | Reads the RSS feed (full text, photos and captions are already in it). Splits each story into paragraphs, keeping the reporter's links, and records where each photo sits. `python3 feed.py rss.xml pipe/feed.json` |
| 2 | `analyze2.py` | Finds how to frame each photo on a tall phone screen: people (faces checked for skin tone and an eye, to reject doors and roofs), otherwise the salient part of the scene. Flags textures (city aerials, crowds) that can fill the screen. `python3 analyze2.py <photo folder> pipe/roi2.json` |
| 3 | `editions.py` | Builds two editions of 8 stories (the morning edition, then "more of today"). Sets each story's tone, splits captions from credits, places a gap for each photo (the lead photo's after the opening paragraphs, the rest where they sit on adn.com) and picks related stories. Writes `pipe/editions.json`. |
| 4 | `build.py` | Writes the four interactive screens for the design canvas: plain and folded editions, and plain and folded story mode. Uses `edition-logic.js`. |
| 5 | `smoke.js` | Headless check: opens every story in both editions, scrolls it top to bottom folded and plain, and fails on any NaN or undefined value. `node smoke.js <built script>` |

Related stories need the titles of the pages each story links to. `editions.py` reads them from `pipe/linktitles.tsv` (URL, tab, title), made by fetching each linked adn.com page once and reading its `og:title`. adn.com's section and tag feeds came back empty, so a production build should use the story tags in Arc's content API instead.

`roi.json` and `roi2.json` are the framing results for the two editions' photos. `editions.py` also reads `pipe/blobs.json` and `pipe/blobs2.json`, which map each photo to its uploaded copy on the design canvas.

## Earlier rounds

`select.py`, `analyze.py` and `edition.py` built the first edition mockups (Dec. 3, rounds 1–7).

## Notes

Requires Python 3 with `opencv-contrib-python-headless` and `pillow`, and Node for the check. Story text, photos and link titles are not stored in this repository.

Known limits of the prototype: tone uses keyword rules (production would use a language model), and the photo analysis uses classic OpenCV detectors, which miss some faces.
