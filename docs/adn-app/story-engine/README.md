# Story engine prototype

Turns stories from the adn.com RSS feed into a swipeable, photo-first edition, making every layout decision automatically. Built for the Dec. 3 mockup.

| Step | Script | What it decides |
|---|---|---|
| 1 | `select.py` | Reads the RSS feed (full text, photos, captions are already in it) and pulls each story's paragraphs and photo positions. |
| 2 | `analyze.py` | Resizes each photo and finds where to frame it on a tall phone screen: faces first; the largest face when a group won't fit; otherwise the most striking area (saliency). |
| 3 | `edition.py` | Sets each story's tone (crime stories get a quiet, still layout), splits captions from photo credits, and lays out the story: later photos become full-screen moments with text scrolling over them. |
| 4 | `build.py` | Writes the interactive mockup screens for the design canvas. |

Requires Python 3 with `opencv-contrib-python-headless` and `pillow`. Story text and photos are not stored in this repository.

Known limits of the prototype: tone uses keyword rules (production would use a language model), and the photo analysis uses classic OpenCV detectors, which miss some faces.
