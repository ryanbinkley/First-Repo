# ADN reader app: design log

A running record of the owner's reactions and observations, so the pieces can be woven into one concept later. Newest entries at the bottom of each section.

## What the owner has said they want

- **Something genuinely different** from the standard news app, but intuitive.
- **A complete menu of stories.** "I usually look at the front page and pick which to read first from a menu of stories." Seeing the whole set matters.
- **No fear of missing a story.** "I don't like feeling like I'm missing a story."
- **Anchorage and Southcentral first.** "Most of our news is Southcentral based. And it's the *Anchorage* Daily News."
- **The edition concept** (from Yahoo News Digest): a curated set of stories you can get through.
- **Rolling, personalized editions** (Dec. 3):
  - For each story, a reader can **read now**, **save for later**, or **browse past**.
  - Unread or saved stories **carry over to the top of the next edition**.
  - **New stories are added at points during the day**, so it's a rolling set rather than a fixed daily one.
- **Scrolling past and through photos**, as in the NYT app. The constraint: it must work on ordinary stories **without bespoke code for each one**.
- **Photos first.** "Our photography is a differentiator." Lay the app out around the photos. Look at photo gallery apps for inspiration.

## What the owner liked

- The map idea at first (Dec. 2), then narrowed: it's fine **as a background or animation, not the main interface**.
- Nested zoom, orbs, page flipping and evoking the physical paper as *ideas to explore* (Dec. 2).
- Yahoo News Digest's edition model (Dec. 3).
- NYT's photo scrolling (Dec. 3).

## What the owner rejected, and why

| Concept | Reaction | Takeaway |
|---|---|---|
| Map as the main interface (statewide, zoom to read) | "I don't like picking articles this way." | Choosing stories needs a readable menu, not a map. |
| The Daily Flight (flyover tour) | Disliked. | No forced sequence or guided tour. |
| Statewide framing | ADN is Anchorage-first. | Default to Anchorage/Southcentral. |
| The Broadsheet (whole paper on one zoomable page) | "I don't like either of these." | Skeuomorphic newspaper layout didn't land. |
| Orbs (floating story bubbles) | Same. | Abstract shapes as a menu didn't land. |

## Constraints and practical notes

- Must work from **existing story content** on the ADN site: headline, photos and captions, body text. No per-story custom builds.
- Needs a **focal point** for each photo so automatic cropping never cuts off faces. The photo desk could set it, or software could suggest it for a person to confirm.
- Stories with zero or one photo need a good **text-led fallback**.

## References the owner responded to

- Yahoo News Digest (2014): twice-daily editions of about nine stories, each broken into "atoms"; Apple Design Award.
- The NYT app's photo scrolling.
- Apple News Format: proof that reusable, templated motion (parallax, sticky headers) works on ordinary stories.

## Open questions

- How many stories per edition, and how many editions a day?
- Who decides the order: editors, the reader's history, or both?
- What happens to a carried-over story that has been updated since the reader saved it?
- Does "browse past" mean the story is gone for good, or available somewhere?
