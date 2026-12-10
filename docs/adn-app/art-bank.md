# The art bank

The owner (Dec. 6, 2026): stories that come without art of their own should draw on a bank of stock images
that suit the app's full-screen photos, shot in Alaska where possible. First, a dozen or so for the subjects
that usually have no art: letters to the editor, breaking traffic accidents, crime. Letters get about a dozen
of their own, showing someone expressing an opinion, rotated across editions so they stay fresh. Later, the
app could draw from a folder of ADN-owned images set aside for this.

## What the feed shows

A month of adn.com stories (1,200, Nov. 5 to Dec. 6, 2026), from the content API:

- **Almost every story has some art.** Only 17 had none at all, all from the two partner papers (the Arctic
  Sounder and the Bristol Bay Times).
- **But much of it is stand-in art:**
  - **Crime, courts and crashes:** an outside stock photo (police lights) or an ADN file photo of a patrol car,
    a trooper's vehicle or a courthouse. Editors reuse a few of these again and again: one trooper vehicle
    photo appears on dozens of stories.
  - **Letters to the editor** (76 in the month): a file photo of whatever the letter is about, often a
    politician or a building.
  - **Advice columns** (about 90): the columnist's logo or headshot, which makes a poor full-screen photo.
- **About 40 stories used outside stock photos** (credited to iStock / Getty Images), so ADN already has a
  stock license.

## Decided

The owner, Dec. 6, 2026:

- **ADN's own photos first.** Outside stock only when no ADN photo fits the subject.
- **Vertical photos first.** Bank photos fill the phone's tall screen, so photos shot vertically are preferred.
  They're rare in the archive (about 1 in 70), so most of the bank is horizontal photos, each with a framing
  set by hand.
- **Each bank photo's framing is set once and kept:** how far it's zoomed and which point of the photo sits
  in the middle of the open space above the card. The owner reviews them on a framing page, where each photo
  can be moved and zoomed on a phone-sized preview, marked right, or rejected as not for use.
- **In a story, the framing moves down** (the owner, Dec. 6, 2026): the point set in the middle of the open space
  above the edition's card goes to the middle of the open space in the story, between the top of the screen and
  the caption, as far as the photo allows. The zoom stays the same. The owner: "The subject should stay more or
  less in the middle of the open space."
- **What the owner's framings taught the automatic framing:** zoom out rather than fill the screen, with the
  subject whole and above the card and some setting around it (`design-log.md`, Dec. 6).
- **The same framing can be set by hand anywhere:** in a feedback note now, by editors as stories are published
  later (`framing-by-hand.md`).
- **A photo can stand in for several subjects.** Each has its main subject (police, courts, wildlife,
  winter...) and any number of other subjects or keywords, so one photo of a snowy road can serve both
  winter weather and traffic stories.
- **When a story takes bank art:**
  - it has no art at all;
  - or its only art is an outside stock photo, on a crime, crash, fire or aviation story;
  - the Letters page, always.
  - A story's own news photo is never replaced, and neither is an ADN file photo an editor chose.
- **Letters:** one photo per Letters page, matching the subject of the first letter, and we choose which
  letter goes first. A letter about caribou gets an ADN photo of caribou. ADN photos, not stock, so the bank
  grows to cover the subjects letters are about. The same photo isn't used on two days running.
- **Labeling:** bank art is captioned as a file photo with a general description, so it isn't taken for the
  scene of the story.
- **A photo tied to a place is only for stories about that place** (the owner, Dec. 6, 2026): "we have to be
  careful about using photos that are specific, like a car that says Anchorage on it, for stories about other
  cities. Becuase we cover the whole state. So yes, any vehicles (or uniforms, or signs or any other generic
  photos with specific markings) can't be used for stories about diffferent locales." A landmark ties a photo to
  its place the same way. A statewide agency's markings (troopers, the state seal, the Alaska Railroad, the
  ferries) don't tie a photo to a place, only to its subject.
  - **Statewide stories can use them** (the owner, Dec. 7, 2026): "UAA photos could be used for any UA story,
    unless it's specific to a campus. Alaska Regional could be used for most healthcare stories, unless they're
    region specific. Basically: statewide stories could use Anchorage specific imagery, that's ok, as long as the
    story has a statewide focus that could include anchorage. It's stories that are specific to a region, that
    need a more generic photo, or one that matches that region."
- **One-off cases will come up.** When a story in the feed has no art and it isn't clear what to use, ask the
  owner rather than guess.

## How it's matched

- By section (crime and courts, letters, the partner papers) and by words in the headline and summary (crash,
  collision, pedestrian, highway closed, fire, plane), against each photo's subjects and keywords.
- For letters, the first letter's subject, from its headline.
- Among photos that match, the least recently shown.
- **Places.** A photo tied to places (`places`) is used on a story about one of them, or on a statewide story;
  never on a story about another place.
  - A story is about a place when its dateline puts it there, or its headline and summary name one community or
    region. A place includes the communities it's known for covering (Mat-Su: Wasilla, Palmer and the rest of the
    borough).
  - A story is statewide when it's about Alaska as a whole (the state, the Legislature, a statewide agency, the
    University of Alaska, Alaskans everywhere) or spans more than one region.
  - A story with no dateline and no place named is an Anchorage or a statewide story: photos tied to Anchorage
    are fine, photos tied to anywhere else aren't.
  - A photo naming a hospital or a campus serves its whole subject (any University of Alaska story, most
    healthcare stories) under the same rule, but not a story about a different hospital or campus
    (`not_if_named`, matched as whole words).
  - What ties each photo to its place is written down with it (`markings`), from a look at every photo.
- **Captions.** A photo tied to no place gets a caption without a place ("File photo: Firefighters at a house
  fire."), so it reads right on a story from anywhere. A photo tied to a place keeps its place in the caption.
- **No bank art for stories set outside Alaska.**

## Where the list lives

The bank's list (photo references, framings, subjects) is kept in our own database, not in the app or this repo, so
it can change without a new build. The photos stay on adn.com and load like any story photo. The first set was
pulled from the archive for the owner's review (not kept here). Loaded Dec. 6, 2026: 58 approved (every photo the
owner adjusted, and the ones left as suggested, which the owner "thought were ok as-is") and 3 rejected, each with
the owner's framing, its subjects (the extra ones the owner added, spelling fixed), a general "File photo" caption
with the photographer's credit, and the owner's notes as rules: a city police car only for that city's stories, a
state trooper's car never for a story about local police, and the ferry, rail and port photos each for its own
subject only.

- **Advice columns keep their columnist's logo or headshot,** for now: it's what readers are used to (the
  owner, Dec. 6, 2026).

## Scenery for the end of an edition

The owner, Dec. 10, 2026, of the photos tried for the "You're caught up" card: "I think they could all work.
Rotate through them. We could also use any other non-specific epic scenery shots." And: "For the morning
edition, we can use shots that evoke mid-day, or morning. And afternoon evening shots for the late edition."

- **In the art bank** with `use` = scenery and a `light`: morning or evening. Each has its framing (`zoom`,
  `focus_x`, `focus_y`): the photo reaches from just above the window to just below the end card's top.
- **Which one:** the Early Edition ends on a morning shot, the Late Edition on an evening one; a Daily Edition,
  and More of Today, by the time (morning before 2 p.m.). A different one each day, in turn through all of
  that light's photos, the same on every phone that day (EditionsCore's `Scenery`).
- **What makes one:** Alaska landscape or sky with no people, no news event and nothing that dates it; it reads
  as morning or as evening at a glance; it still says something with the card over its lower half.
- **The first set** (Dec. 10, 2026): the 10 end-of-the-road and end-of-the-day photos tried for the card, and 21
  more from ADN's archive (sunrises, fog, mountains; sunsets, alpenglow, northern lights): 18 morning, 13
  evening, loaded and approved that day. The list is kept with the others, outside this repo.
- **On the phone:** fetched when the app starts and at most every six hours after, and kept for offline. Saved
  and Clippings keep a plain black end.

