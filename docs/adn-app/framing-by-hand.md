# Framing photos by hand

The app frames every photo itself (EditionsCore's `Framing`), and a person can set a photo's framing by hand.
The owner, Dec. 6, 2026:

> Can we add the reframing function to the feedback tab? It would be easier for me to just reframe the photo in
> the feedback tab vs. describe what I'd like to see. It needs to be exceedingly simple, using touch gestures.
> Over time, hopefully you can improve the rules. We'll also need that functionality in the future, so editors
> can manually frame photos if needed as we publish. In that case, we should also be constantly refining the
> rules for framings.

## One framing for every screen

A framing set by hand (`HandFraming`) is two things, as on the art bank's framing page:

- **The zoom,** as a share of the size that just covers the screen: 1 fills it, 0.8 shows more of the photo.
- **The point of the photo in the middle of the open space:** on the edition, the window between the top of
  the screen and the story's card; in a story, at the photo's break, the space between the top of the screen
  and the caption. That space is lower, so the same point moves down there (the owner: "The subject should stay
  more or less in the middle of the open space").

The same numbers work on every iPhone, on the edition and in the story. The photo stops at the screen's edges,
and one that doesn't fill the screen still covers the open space, over a blurred copy of itself, unless it was
dragged past the edges in the reframe screen (feedback #138): then it goes where it was put, as long as a quarter
of it stays on the screen, and the framing is marked as put past the edges (`free`).

On the iPad in landscape, the edition and the story give the photo spaces of different shapes, so each keeps its own
framing there: one set on the edition is used on the edition, one set in a story in the story (Dec. 23, 2026, feedback
#158). In a story there are two spaces: above the story card as the
story opens, and the window in the photo's break. One framing serves both, its point in the middle of whichever it is
(feedback #166); the reframe screen shows the one the photo was in.

## In a feedback note (built)

The feedback sheet has **Reframe the photo** when a photo is on screen. It opens the photo full screen, framed
as the app shows it, with the story's card (or, in a story, the caption) drawn where it covers the photo:

- one finger moves the photo, two zoom it;
- **Reset** goes back to the app's own framing;
- **Done** goes back to the note.

A reframed photo needs no words. The note gets a before-and-after picture and both framings, the chosen one and
the app's. The phone keeps the framing for that photo, so the tester sees it that way from then on (on that
phone only). Our CDP gets a `photo_reframed` event with the framing chosen beside the app's, the photo's size,
kind and region, and the app's reasons for its framing.

## For editors, as stories are published (later)

The same framing, kept in our database (a `photo_framings` table, by photo address) instead of on one phone:

- an editor reframes a photo the same way, on a phone-sized preview, when the app's framing is wrong;
- every phone reads the framings when it loads the edition and uses them in place of its own;
- the art bank's framings are the same kind of record.

Who can set one, and from where (in the app with an editor's sign-in, or a web page like the art bank's), is
still to decide.

## Improving the rules

Every framing set by hand is a lesson for the automatic framing, because the app's own framing is recorded with
it:

1. Gather the owner's reframes (feedback notes and `photo_reframed` events from the owner's phones) and the art
   bank's framings. Testers' reframes are suggestions: they're reported to the owner with the rule change they'd
   suggest, but they aren't official, aren't counted in the framing trend, and change no rule unless the owner
   approves (the owner, Dec. 17, 2026: testers' reframes "should be considered suggestions and should be
   included in the reports of tester feedbacks, they should not be considered official, or should not cause
   the changing of any framing rules, unless I approve").
2. Compare each with the app's framing: zoomed in or out, and by how much; the point moved up, down or sideways;
   for which kinds of photo (one person, a group, a scene, a building) and on which screens.
3. Where the same correction keeps coming up, change the rule, and add a test with a made-up photo of that kind.
4. Check the change against all the framings set by hand so far, so a fix for one kind of photo doesn't undo
   another: a framing the owner set by hand is right by definition, and the rules should get closer to it.

The first round was the art bank (`design-log.md`, Dec. 6, 2026): zoom out rather than fill the screen, the
subject whole and above the card with some setting around it, and in a story the subject in the middle of the
open space.
