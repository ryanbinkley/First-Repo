# Story engine prototype

The prototype behind **ADN Editions**. Turns stories from the adn.com RSS feed into a swipeable, photo-first edition and a scrolling story mode, making every layout decision automatically. Built for the Dec. 3 mockups.

## Current pipeline (round 18)

Run from a working folder that has a `pipe/` subfolder for inputs and outputs.

| Step | Script | What it decides |
|---|---|---|
| 1 | `feed.py` | Reads the RSS feed (full text, photos and captions are already in it). Splits each story into paragraphs and subheads, keeping the reporter's links, bold and italics, and records where each photo sits. The feed escapes the story's own markup inside each paragraph, sometimes twice, so each paragraph is unescaped until it stops changing. Embeds (Hearken question forms, newsletter sign-ups: anything with a script, iframe or form) are left out. `python3 feed.py rss.xml pipe/feed.json` |
| 1b | `authors.py` | Reads each story's author credits (name, bio, headshot, author page) from its adn.com page, where Arc embeds them. Production would get these from Arc's author service or the app feed. `python3 authors.py <folder of saved story pages>` writes `pipe/authors.json`. |
| 2 | `analyze3.py` | Finds how to frame each photo on a tall phone screen. It finds faces with YuNet, picks the subject (the biggest face in focus, ignoring people behind the subject and faces low in the frame), and records an anchor to put in the middle of the screen: that face, or the middle of a group. It also records a box to keep in view. Five or more small faces of similar size count as a crowd, and photos without faces fall back to the salient part of the scene. It flags textures (city aerials, crowds) that can fill the screen. `python3 analyze3.py <photo folder> pipe/roi2.json <path to yunet.onnx>` |
| 3 | `editions.py` | Builds two batches of 8 stories (the morning edition, then "more of today"). The screens make each later edition from these: the reader's saved, unopened stories first, then stories they haven't seen, 8 in all. Sets each story's tone, splits captions from credits, uses the caption to pick a group's main person ("Brooke Rollins, left, is joined by…"), builds the author card (staff bio and headshot; an opinion writer's italic tagline, moved out of the story; or a wire story's names and news organization), places a gap for each photo (the lead photo's after the opening paragraphs, the rest where they sit on adn.com) and picks related stories. Writes `pipe/editions.json`. |
| 4 | `build.py` | Writes the eight interactive screens for the design canvas: plain cards, folded notes, and folded notes that stay open once unfolded, each as an edition and in story mode; and two masthead mockups (ADN Editions, and Anchorage Daily News Editions). Every screen has a `masthead` Tweak. Uses `edition-logic.js`. `python3 build.py <output folder>` |
| 5 | `smoke.js` | Headless check: opens every story in both editions, plain, folded and folded-that-stays-open, scrolls it up into its lead and down past its end, and fails on any NaN or undefined value. Then, on a fake page with fake timers: reads on from the Iditarod story, printing where The Rabbit Hole stops, where the photo fades to black and where the reader lands on the edition at the next story; checks that a trackpad's leftover momentum doesn't open that story but a fresh scroll does; reads on to the edition's end card and loads the next two editions (saved stories first, then new ones); scrolls back up a story until it folds back onto the edition, and lets go part way to check it settles; swipes anywhere in a story, checking that the other story's edition card comes in (unfolding, folded) and hands over to the edition with the same card, pose and photo; and checks that stay-open cards never fold again. `node smoke.js <built script>`, where the built script is `edition-logic.js` with `__DATA__` replaced by the editions JSON, as `build.py` does. |
| 5b | `template-check.js` | Fills every hole in a built screen's template from the logic's values (at the start, opening, reading, scrolled back up into the lead, swiping mid-article, handing over to the edition, at a story's end, on the edition at the next story, at the end card, and with each masthead) and lists any that come out undefined, or that have undefined, NaN or Infinity inside them, such as a style reading `height: undefinedpx`. `node template-check.js <built .dc.html>` |
| 6 | `anchor-check.js` | Checks that every subject photo's anchor lands on the screen's center line in story framing. `node anchor-check.js <built script>` |
| 7 | `caption-options.py` | Writes the static board comparing the four caption treatments. |

Related stories need the titles of the pages each story links to. `editions.py` reads them from `pipe/linktitles.tsv` (URL, tab, title), made by fetching each linked adn.com page once and reading its `og:title`. adn.com's section and tag feeds came back empty, so a production build should use the story tags in Arc's content API instead.

`roi.json` and `roi2.json` are the framing results for the two editions' photos. `editions.py` also reads `pipe/blobs.json` and `pipe/blobs2.json`, which map each photo to its uploaded copy on the design canvas, and `pipe/headblobs.json`, which does the same for author headshots (fetched through adn.com's image resizer, cropped square around the face).

## Earlier rounds

`select.py`, `analyze.py` and `edition.py` built the first edition mockups (Dec. 3, rounds 1–7). `analyze2.py` framed photos in rounds 6–9. It used OpenCV's Haar face cascades, whose profile detector only sees faces turned one way; that is why Rob Urbach's photo was framed as a scene with his face cut off.

## Notes

Requires Python 3 with `opencv-contrib-python-headless` (4.8 or later, for `cv2.FaceDetectorYN`) and `pillow`, and Node for the checks. The face model is YuNet from the OpenCV model zoo (`face_detection_yunet_2023mar.onnx`, MIT license). It is not stored here; download it and pass its path to `analyze3.py`. Story text, photos and link titles are not stored in this repository.

Known limits of the prototype: tone uses keyword rules (production would use a language model), and the subject is found from faces only. Photos where the subject is an animal, a vehicle or a building fall back to the scene's salient region. The caption only chooses among people in focus; it can't name a person the detector missed.
