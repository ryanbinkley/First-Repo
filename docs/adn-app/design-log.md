# ADN Editions: design log

ADN Editions is the owner's name for the reader app (round 16). Earlier entries call it the reader app.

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
- **The Pry chapter screen as a model** (Dec. 3): a full-screen photo or video behind, text-only cards in front. **Swipe left and right between stories, and the background changes to match each story.**
- **Fully automatic** (Dec. 3): "Our newsroom won't have time to make these choices." The app must decide the layout, photos and motion on its own, from the story as published on the website.

- **Motion to try** (Dec. 3): the background could fade, wipe along with the swipe, wipe from the top, or wipe from the other direction. Mostly a still image, maybe a slow zoom, maybe rotating through the story's photos.
- ~~Photo captions at the bottom~~ (Dec. 3, later dropped): "Get rid of the caption, we'll put that in the story."
- **Two transitions only** (Dec. 3 review): **crossfade** and **wipe from the opposite direction**. The others are out.
- **Photos always in subtle, random motion** (Dec. 3 review): slow pan or slow zoom, toward a different point each time (upper right for one, lower left for another). "Random and changing, but subtle."
- **Rotate through each story's photos**: if you stay on a story, the photo changes.
- **Standardized cards**: every card the same size and aligned with its neighbors.
- **Endless photo drift** (Dec. 3, round 3): one-photo stories looked choppy when the motion reset. Motion should continue forever, no reset.
- **Progress bar, but quieter**: visual only, no wording.
- **Folded-paper cards** (owner's idea): side cards are folded notes that unfold as they're swiped to the center; creases stay faintly visible; looks like a typed note.
- **Fold, refined** (Dec. 3, round 4): side cards start as a **small blank square folded twice** (once horizontally, once vertically), fully folded when off to the side. Swiping in, it unfolds **left to right, then top to bottom**, revealing the card. Card keeps the headline and a small subhead.
- **Progress bar at the very bottom** of the screen.
- **Fold, round 5** (Dec. 3): the folded paper must be **visible at the sides**; it must visibly **unfold twice** (vertical fold, then horizontal fold); and the swipe/unfold must be **slower**, so the paper visibly opens under the finger.
- **Keep both edition versions as working concepts** (Dec. 3, round 6): the plain low card and the folded notes.
- **Photos must be cropped and positioned intelligently.** Problems seen: an aerial of Abbott Loop showed only roof; the Iditarod start photo was so zoomed in nothing was readable.
- **Folded side cards sit lower and arc up into position** as they come in.
- **Blur, round 7** (Dec. 3): doesn't love the blur below the photo but understands it. Try the blur edge **halfway down the card** vs. at its top.
- **Use judgement on blur**: some photos don't need it and can fill the phone (e.g. downtown Anchorage from the air).
- **Plain cards too**: side cards smaller and lower, arcing in like the folded ones.
- **No editorial/debug overlays for readers**: the "AUTO" note was a mockup aid only and is gone.
- **Folded notes: blur halfway down the card wins** (Dec. 3, round 8). The top-blur folded version is dropped; keep the plain cards and the halfway-blur folded notes.
- **An end-of-edition card that offers more** (round 8): "I like that they can feel caught up, but also want them to be able to read more if they want." Chosen: **more of today** (the next batch of today's adn.com stories not in this edition, Alaska first, then national/wire and opinion).
- **Story mode** (round 8, owner's spec):
  - Same theme: a large, image-forward background with the text on cards in front.
  - Opening: the card **rises and expands**, the **masthead blurs out**, the card covers it and **expands downward**.
  - The first photo shows around the edges, **static, no effects**.
  - Scroll down to where the photo sits in the story on the website: the card ends and a **huge gap** shows the photo.
  - The **caption comes up in its own small card**, stops about **a third of the way up** from the bottom and freezes.
  - Scrolling on **fades the caption** and brings up the **next card**, which covers the photo again.
  - With 2–3 photos, the background **dissolves to the next photo halfway through the next card**. Repeat to the end.
  - At the end, a **small separate card of related stories**.
  - Same for plain and folded. Folded difference: as a card reaches the top of the screen **it folds itself**, and the **caption and next card unfold** as they rise from the bottom.
  - Where the first gap goes: **after the opening paragraphs** (about 4, sooner if the second photo is close). Later gaps go exactly where each photo sits on adn.com.
  - Related stories: **both** the reporter's own links in the story and same-topic stories.
- **Story mode, round 9 feedback** (after trying it: "The story scrolls work just like I described."):
  - **Captions stop lower.** They were drifting too high; they should stop near the bottom of the screen (marked on a screenshot: bottom edge about 60 px above the screen's bottom).
  - **Then a little higher again** (round 20): "I think we moved the caption box too low. Can you stop the box at a higher point, not quite as high as it was originally, maybe half way back to that spot?" Originally the box's top stopped at 548 px (a third of the way up); for a typical caption (about 144 px tall) its bottom was then about 150 px above the screen's bottom. Halfway back is about 106 px, so captions now stop with their bottom 110 px above the screen's bottom, 50 px higher than in rounds 9–19. Every caption stops on the same line. The Rabbit Hole still stops 60 px above the bottom. The handoff is unchanged: the caption starts fading when the next card's top is about 22 px below it and is gone, still in place, by the time the card is two-thirds of the way over it.
  - **Round the card corners** a bit.
  - **Swipe up to open** a story, as well as the Read button.
  - **Opening is a stretch, not a lift.** Keep the card's text inside the card the whole time. The card stretches to fill the screen with the headline and subhead at its top, and the article text is pulled up with it, "as if the full size card existed and it's being drawn upward inside the card."
- **Center the subject of the photo** (round 10). In story mode, the Iditarod story's third photo (Rob Urbach at a media briefing) showed most of his face cut off at the screen's edge, though there was room to move the picture over. "We should use this as training for the app, to center the subject of the photo."
  - **Photo over caption** (owner's rule): "Most times the caption will align with the photo, but if there is a question, default to the natural main subject of the photo over the caption text."
- **Story mode, round 11 feedback** (from a phone, on a story opened from the edition):
  - **Captions as wide as the story cards.**
  - **Links in the story as clickable text** that opens the linked story. "I do like how those are summarized at the end too": call that card **The Rabbit Hole**.
  - **Leave out scripts** at the end of stories, such as the Hearken question form.
  - **An author bio card** at the end, in its own card, before The Rabbit Hole.
  - **A tighter caption handoff.** "The animation of the next story block coming up as the caption is dissolving is great, but I want it a little tighter": the next card should come up a little sooner, maybe even starting to cover the caption as it dissolves.
  - **Set the caption apart as a different entity**: a subtle border, shading, italics or some other design element. If unsure, show a few options.
- **Caption style chosen** (round 12): **D, dark glass**, "but let's also put it in italics." And: "The text needs to be justified better so that it runs the full width of the caption card."
- **Tighter gap between cards** (round 13, with a screenshot): "Let's tighten up the timing between when the first story card hits the top and the second one starts to appear. When the top card is at this point, the next one should start coming up from the bottom." The marked point: the card above has about 80 px left on screen.
- **Swiping between stories, and scrolling on into the next one** (round 14, with a screenshot of the end of the Iditarod story's text, the author card just below it):
  - "Once we reach this point in a story, I want to be able to swipe left or right to go to the next or last story. I don't want that for the full article, just once we get to this point, and for the rest of the scroll."
  - "When we get to The Rabbit Hole, it should pause for a moment (like the caption does) and then if you keep scrolling it scrolls to the top. As it gets there the image fades to black for a moment and then the next story fades in. It starts with the photo and then the story card comes up with the scroll and you're right into the next one."
  - "The gap between stories should be a little longer than the gap between story blocks, to signify the shift to a new story."
- **The Rabbit Hole should stay on the story's subject** (round 14, with a screenshot): the Iditarod story's first related story was "Navy destroyer named for late Sen. Ted Stevens commissioned in Whittier". "This story has nothing to do with the Iditarod. Was it actually linked in the story somewhere?" It was: the reporter linked it from a line on the new CEO's background ("She was on the commissioning committees for the USS Ted Stevens, which was officially put into service in October"). The old rule put every linked story first, newest first, so this side link beat the Iditarod stories.
- **Less space before The Rabbit Hole** (round 15, with a screenshot of the clemency story): "Too much space between the bio block and The Rabbit Hole. It should have a little more space than there is between the story and the bio block, but not this much."
- **The name: ADN Editions** (round 16).
- **What goes in an edition** (round 16): "Each one starts with saved articles, then new articles we recommend (based on the user onboarding we'll build next). We'll start with 8 articles per edition then adjust up or down based on user engagement."
- **A third folding option** (round 16): "I love the folding but the animation is a bit much. Can you mock up a third option that has the unfolding animation but no re-folding."
  - "On the main page, the cards stay open once unfolded. We can still see the very faint creases. Make them even fainter."
  - "In-story, same thing. Once unfolded, everything stays that way, even if you scroll back up or down."
- **The end of the edition in story mode** (round 16, all versions): "If you vertical scroll from story to story and get to the end of the edition, you get the same card as you do when you hit the end of the main page, with the option to extend if you want."
- **Each next story opens like a story** (round 16, all versions): "When you vertical scroll from one story to another, the new story should start the way a story starts if you scroll up from the selection screen. Meaning it starts with the headline and subhead in a smaller card at the bottom, then scrolls up opening the story."
- **Swipe between stories anywhere in a story** (round 17): "Let's allow side swiping (both directions) from inside a story at any time. When side swipes happen, start the new story with the small condensed card at the bottom (like what happens with a vertical scroll story change). For the folding mock ups, those smaller cards should unfold as you sideswipe."
  - The rule behind it: "Basically I want each story to start (no matter how we got there) with the full view of the picture and the headline card at the bottom."
- **No disclaimer under The Rabbit Hole** (round 18, with a screenshot): "Can you remove this disclaimer at the bottom of rabbit hole." It read "Laid out automatically from the story as published on adn.com. Read it there."
- **A quieter way back to the edition** (round 18, same screenshot, the close button circled): "We need a way to go from story mode back to edition mode, but I don't like this X slapped over the story. Is there a more subtle way to move back to edition, that fits the look and feel more?"
- **Creases on story cards** (round 18): "I think leaving out the creases from the story cards is fine for now."
- **Two masthead mockups** (round 18): "They don't need to be working, just the graphic. One that says ADN Editions. And one that keeps it as-is but adds Editions. I think the word Editions should be in a different font or somehow set apart from the more traditional Anchorage Daily News."
- **After a story, the edition** (round 18): "When I vertical scrolled between stories, I like how the next story starts with the small card, just like the edition screen. But when I got there I wanted to be able to swipe left or right. New rule: when you vertical scroll past a story, after the fade to black, it comes up in edition mode, at the next story position. From here you can swipe left/right or keep vertical scrolling into the next one."
- **Bigger side cards on the edition** (round 21): "On the editions page, the cards that are on the left and right of the main card are a little too small. Can you increase their size by 30%?"
  - Done in every version: plain side cards from 38% to 49% of the middle card's size (93×114 px to 121×148), folded squares from 56% to 73% of a half-card square (68×84 to 89×109). The story-mode swipe brings in the same larger card.
  - They keep their 8 px from the screen's edge, and there are only 73 px between the middle card and the edge, so the extra width tucks behind the middle card: about 65 px of each shows, as before, and they read mostly as taller. Folded squares now tuck 24 px behind the middle card (was 3). To show more of them, they could run partly off the screen's edge.
- **The Rabbit Hole stops higher** (round 22, with a screenshot of The Rabbit Hole stopped): "This is the point where the rabbit hole starts scrolling up. Can you make this point at a spot where the bottom of the article card 50% higher please?"
  - Read as: its bottom stops 90 px above the screen's bottom (was 60), half as high again. It still holds for 240 px of scrolling there before moving on. Captions are unchanged at 110 px.
- **Fold The Rabbit Hole away** (round 22): "On the folding mock ups, can you fold up the rabbit hole as it comes to the top of the screen. To feel like putting that article away as you move to the next one."
  - Done in both folded versions. Folded notes already folded it away at the top (since round 15); folded notes that stay open now do too. It's the one thing in that version that folds again: the story cards and captions above it still stay open.
  - It folds like a story card at the top: flat until its bottom rises to 422 px from the top, folded away by 152 px. That runs while the photo fades to black, so it is put away as the screen goes dark. Plain cards don't fold.
- **A way back from the rabbit hole** (round 23): "We need a rule for readers who go down the rabbit hole. If they swipe left or right they should appear back in the edition where they were. At the end of that article they'll get another rabbit hole, but if they keep scrolling they go back to their spot in the edition."
  - Read as: a story tapped in The Rabbit Hole now opens in the app, as a detour. Swiping either way, scrolling on past its end, or scrolling back up past its headline all return the reader to the edition at the story they went down from (not the one after it). Going deeper keeps the same way back.
  - Links inside the story text still open adn.com. They could open in the app the same way if the owner wants.
- **Saved Articles and an archive** (round 23): "Get rid of the 'two saved' at the top of the edition. Replace it with Saved Articles. When we save an article, it appears at the start of the next edition. It also goes into the Saved Articles list. If reader doesn't read it in the next edition, it doesn't roll over again, it's just kept in the Saved articles. Saved articles is its own edition. Saved articles should have a badge showing they are saved. You can click it to unsave something."
  - "We should also build an archive (think of a better name) this is for articles (read or not) that you want to keep long-term. It should have a badge that goes along with the save badge."
  - "For saved articles, if the reader scrolls past 2/3 of the article, its automatically unsaved (unless they archive it). Saved articles and archive are their own editions that can be accessed from the main edition page."
  - The archive is named **Clippings**, after the newspaper habit of clipping a story to keep. Its badge is a blue paperclip beside Saved's gold bookmark.
  - Read literally, "unless they archive it" means a clipped story stays in Saved Articles after it's read. The alternative: it leaves Saved Articles but stays in Clippings. The owner chose the alternative in round 25.
- **The names** (round 24): "Can we call it Saved Edition and Clippings Edition"
  - Done everywhere: the masthead links, the lists' own masthead line ("Saved Edition · 2 stories"), their end cards, the badges' labels and the messages ("Removed from your Saved Edition", "Back in your Clippings Edition"). On the masthead that keeps the name on one line, "Clippings Edition" is the widest link: measured with the app's fonts, it leaves 6 px beside "Anchorage Daily News".
- **A read clipped story** (round 25), answering whether a clipped story should leave Saved once read: "It should leave Saved and stay in Clipped."
  - Done: reading past two-thirds takes any story out of the Saved Edition. A clipped one stays in the Clippings Edition, and the message says so: "Read. Out of your Saved Edition. Still clipped."
- **Plain cards are the final design** (round 26): "Let's only do the unfold/fold animation on the rabbit hole everything else in the app is unfolded cards. For now let's consider that the final design, you can stop updating the other mockups."
  - Read as: screens 1 and 4 (plain cards, the edition and a story) are the final design. The other six screens stay as they were in round 25 and are no longer updated.
  - Asked how The Rabbit Hole should fold, the owner chose both ways: it unfolds as it comes up from the bottom and folds away at the top as the reader leaves the story.
- **Seeing the whole photo** (round 26): "In the story view I'd like the ability to see the whole photo when we scroll to it's gap between cards. There are times we're cropping people out, and the reader should have a chance to view the whole image. I want to leave the edition view an the start of the story as they are, but when we start getting to the gap for the photo, I'd like to have teh photo zoom out so that it's shown in it's entirety, with black space above and below it. The zoom out should be pegged to the scroll. Once w'er past halfway, then the photo should zoom back in so that it's back to the full-screen view when the next article card is back above it. The zoom in/out goes in both directions along with the scroll, whatever the user is doing."
  - "When the scroll between cards is at the halfway point, the image should be full-size for a second or so. In that second, if the user stops scrolling, they can tap the image and it comes up full screen (everything else on the screen melts away) so it's all you see. Here the user can pinch to zoom/pan if they want (the caption stays at the bottom of the photo). Or they can x out to go back to story view."
  - The owner's answers to four questions: the photo stays whole for a stretch of scrolling, and a reader who stops near the middle is eased there (a fast scroll goes straight through); The Rabbit Hole unfolds in and folds away (above); in the viewer, the caption is pinned to the bottom of the screen on a dark band, with the photo zooming and panning above and behind it; and every gap zooms out, the lead photo's too (its gap comes after the opening paragraphs).
  - Since the zoom follows the scroll, "full-size for a second or so" is read as a stretch of scrolling plus the ease to the middle, not a timer.
- **Less zooming, and the caption under the photo** (round 27): "now that there is a lot of black space below the zoomed out photo, the caption needs to rise all the way to the bottom of the photo. Then as the photo zooms back in, it fades out." Then: "Another thing: there is too much zooming going on. Once the photo is zoomed out, lets leave it that way for the rest of the scroll."
  - Read as: once a photo is whole it stays whole as the reader reads on; only scrolling back up past its gap zooms it back in. The caption rises with the card above and stops right under the whole photo.
  - With no zoom back in, the caption fades as the next card slides up over it, as it did before round 26.
- **The same photo on the edition and in the story** (round 28, with a screen recording): "Sometimes the photo for the edition view is less zoomed in than the photo for the story view. So as you're swiping up, it's zooming into the photo more. I don't like that. They should be the same (they should both be the more zoomed version)."
  - Cause: each layout framed photos for its own open window, and the edition card leaves less room above it. 55 of the 63 photos were framed differently, most of them shown about 1.28× larger in the story (the cross-country photo in the recording went from shown whole above the card to filling more of the screen).
  - Done: each photo now has one framing, the more zoomed in of the two, on both screens. The edition photo's slow drift (up to 6% zoom and a few pixels of pan) also stops where it is on screen as a story opens, and the story's lead photo is drawn exactly there, so nothing moves. Back on the edition, the drift picks up again.
- **More room before The Rabbit Hole, a bonus at the end** (round 29): "Now that rabbit hole is a separate folded note, it's like a little surprise or bonus at the end of the story. That means it needs more space between it and the bio block. Can you bring the folded rabbit hole note onto the screen when the bottom of the bio block is 3/4 up the screen ?"
  - Read as: The Rabbit Hole's top comes in at the bottom of the screen just as the author card's bottom is three-quarters of the way up (211 px from the top of the 844 px screen), and it unfolds as it rises, as in round 26. The space between them is now 633 px (28 since round 15), and the story's last photo shows in it. A story with no author card does the same with its last card.
- **A second's pause at mid screen, and no instructions** (round 30): "Get rid of the scrolling instructions and the note telling that it was moved out of saved. When the rabbit hole reaches mid screen, it should pause for a second before scrolling on."
  - Read as: the four one-time hints are gone ("Swipe left or right for other stories", "Keep scrolling up to go back to the edition", "Scroll on to open it, or swipe for others" and, down the rabbit hole, "Swipe either way to go back to your edition"), and so is the note when reading two-thirds of a saved story takes it out of the Saved Edition ("Read. Removed from your Saved Edition", or "… Still clipped."). Notes that answer a tap (Save, Clip, taking a badge off) and "Back in your edition" stay.
  - "Mid screen" is read as The Rabbit Hole centered on the screen, and "a second" as time, not scrolling: the page stops there for a second whatever the reader does (and while a trackpad's momentum is still coming in), then scrolls on as usual. This replaces the 240 px hold of rounds 14–29. It rests once each time it comes up from below the screen.
- **Framing rules from the first feedback notes** (Dec. 5, 2026, feedback #3–#8 on TestFlight build 135):
  - "Framings should never cut a person or animal in half (or at least it should be very rare)." Read as: the people and animals a photo is about are kept whole between the screen's sides; if they don't fit, the photo is shown smaller, down to its whole width, over its blurred copy. Not those far behind, a close-up's sides (a tight crop isn't cutting someone in half), those the photo's own edge already cuts, or a crowd. Animals are part of the subject ("we should see a bit more of the dogs though as they're part of the subject").
  - "Maps and diagrams usually need to be shown full size to understand them. That should be the rule." Read as: a map, chart or diagram (the caption says so, or there's text all over the image) is shown whole.
  - On a photo of a vehicle in a landscape: "The truck needs to be the focal point. It's just showing the scenery." Read as: with no people or animals, an object that stands out is the focus, kept whole.
  - "Framing needs to be more to the right. Show inside the plane and the people." Read as: a scene is centered where the eye goes, not on the middle of the box around it.
  - Gallery mode: "It needs to be the full photo so the user can adjust the framing if they want." Done: zooming out shows the whole photo.
  - Then, on build 137: "I also want there to be a moment where you don't have to tap to enter gallery mode, where you can just pinch out, it should be when the caption lands and sticks. If you scroll past it, then you need the tap to enter gallery mode." Done: while the page is at a photo's stop (its caption landed), a pinch opens gallery mode and zooms the photo in the same movement; anywhere else, a tap on the photo opens it. In build 137 the pinch was caught by the story's text, which goes away as gallery mode opens, so it stopped there; it's now caught over the whole story.
  - Edition cards: "we need to use the extra real estate with bigger text. Fill the card up … Size the font based on what you need to fill it up." Done: the text is the biggest that shows the whole headline and summary, up to 1.4 times adn.com's size, so a short summary isn't huge; only a very long one is cut.
- **More framing rules** (Dec. 5, 2026, feedback #9–#18 on build 137):
  - On headshots put together in a grid: "This is an example of where we need all of the photo for the story view. A zoomed in version (it would have to be one person only, don't cut ppls heads in half) could work for the edition view but not the story." Done: a grid of portraits (big faces in two rows or more, or a caption that reads people out by rows) is shown whole, on the edition too for now, since a photo zooming out as its story opens was ruled out in round 28. And generally: the screen's sides never cut a head in half; each is on the screen or off it.
  - "The caption mentions [its subject] but the photo doesn't show him. It should be framed all the way to the right. If the audience is cut off a bit, that's ok." Done: with no one in focus, a caption that places its subject ("…, right, spoke to…") frames on the person there, kept whole, or toward that side.
  - "The photo should be lower, centered on the screen." and "This needs to be lower, too high in the screen". Done: in a story, a photo too small to reach from above the window to below the card (a map shown whole, a photo made smaller to keep people whole) is centered on the screen at its break. On the edition it stays above the card; the lead photo glides between the two as the reader scrolls to its break.
  - "For a framing like this, it should be the same as a chart or graphic or map, should show the whole thing." (a book cover). Done: large type across an image with no one in focus (a cover, a poster), or a caption that says "book cover", "poster", "flyer" or "collage", is shown whole.
  - "For stock images that are just a texture, not a photo, don't include a photo break. Just go to the end of the story." Done: a stock image (credited to iStock, Getty Images, Shutterstock…) with nothing in it to frame (no people, animals, objects or text) gets no break in the story; the text goes straight on.
- **Cropping** (Dec. 6, 2026, feedback #9 and #11): on #11's white bars, asked whether to trim bars that are part of the photo's file, the owner: "Yes in that rare case." On #9's grid of portraits: "What I was envisioning was that the edition photo was cropped, so that only one face was in it, then zoomed up. Then when the story card covers it, it's subtly faded (in the background) to the un-cropped, un-zoomed version."
  - Done: the phone finds plain bars (one flat colour from end to end, the same on both sides, at the left and right or the top and bottom) and, in a photo of pictures put side by side, the picture each face is in (bounded by the seams between them, a gutter left out, or halfway to the next face). A grid's edition photo is the main person's picture alone, framed on their head and shoulders; it fades to the whole grid as the first card scrolls up, done by the photo's break. Bars are left out wherever the photo shows.
- **More from build 140** (Dec. 6, 2026, feedback #19–#22):
  - #19 and #22, stock images that need no photo break. Done: an image credited to iStock (Shutterstock, Adobe Stock…) gets no photo break whatever is in it; one credited only to Getty Images, which also sends news photos, loses its break only with nothing in it.
  - #21, the caption's subject not the focus: the phone found only a badly blurred person in the background, not the subject, and keeping that person whole pulled the framing away. Done: a person whose face is badly blurred is in the background and isn't kept whole, so the framing goes where the eye goes.
  - #20, good framing that could sit a little to one side: the screen's side would have cut a head behind the subject; it was pushed off, a little nearer than showing it. Done: showing a cut head is preferred unless it's half as far again.
- **The editors' order** (Dec. 6, 2026): ADN set up feeds for the app: the homepage's stories in the editors' order (refreshed every 3 minutes), a feed per section going back about a month, and read-only access to the content API. Asked whether the morning edition should follow the homepage, the owner: "This is an interesting question and the answer is more complex. We will probably need an onboarding engine and ask users their preferences. We'll also gather data on their usage and use that to tune it as well. We'll also layer in editors preference based on the home page. We'll have to build that as a v2 feature. For now for testing let's use the editors order."
  - Done: the morning edition is the homepage's first 8 stories with a photo, in the editors' order; More of Today is the rest of the homepage, in the same order. When the homepage feed doesn't answer, the app reads adn.com's latest stories, Anchorage first, as before.
  - v2: the order for each reader comes from onboarding (their preferences), what they read (tuned over time) and the editors' homepage choices, layered together.
- **Notes on build 140** (Dec. 6, 2026, feedback #24–#29):
  - #24: a grid shown whole sat over its blurred copy. Done: anything shown whole (maps, charts, diagrams, grids) is on black, its edges as they are.
  - #25: a sliver of a padding bar showed. The bar trimming from #11 (build 144) finds both bars of that photo and frames the picture inside.
  - #28: the screen's side cut a word of big lettering in the middle; either leave the lettering out or show all of it. Done: big lettering is all on the screen or all off it; if it can't be, the photo is shown smaller so all of it can be read. The text finder had found only one of two lines, so the phone also reads lettering with Vision's text reader when there's large text.
  - #29: the subject sat under the edition's card. Done: on the edition, a photo shown from above the window to below the card is placed so what it's about is in the space above the card; it moves to its place in the story as the story opens.
  - #26 and #27: framings the owner liked. Kept as tests.
- **Writers' bios** (Dec. 6, 2026): asked how the mockup had bios, the owner: "Bios don't change often, we only have them for our own staff. Could the we just get them from the website or somewhere else and just keep track of them if they change (if we hire a new writer?)"
  - Done: the feeds give only the byline's names, but each story's page on adn.com carries its writers' bios, headshots and author pages. The first time the phone sees a staff writer it doesn't know, it reads that story's page once and keeps what it finds; each writer is checked again after a month, so a changed bio shows within a month and a new hire from their first story. Writers with no bio there (contributors) are remembered too, so they aren't looked up again and again. Wire stories, which name their news organization, aren't looked up. The author card shows the headshot in a circle beside the name, as in the mockup.
- **Notes on build 144** (Dec. 6, 2026, feedback #30–#35):
  - #33 and #34: reading on stopped at each photo's caption, and the second's pause got in the way of reading. Done: the page no longer lands or pauses there. The story scrolls on, momentum and all, while the caption holds at its stop near the bottom of the screen; while it holds, a pinch opens gallery mode, and a tap on the photo opens it anywhere.
  - #35: a new swipe waited for the last card to finish moving. Done: a sideways drag that starts while a swipe is still playing finishes that swipe at once and carries on from there, so the reader can swipe through the edition without waiting.
  - #32: a plaque of small portraits in two level rows was cropped like a group photo. Done: several faces in focus, of much the same size, in level rows of two or more (portraits put together, or people posed in rows) are shown whole, on the edition too, since there's no one main person to crop to.
  - #31: links in The Rabbit Hole to older adn.com stories had no title: their addresses put the date after the headline's words, where the app didn't look. Done: the headline's words are found wherever they are in the address; failing that, the link's own words (three or more) are its title.
  - #30: a framing the owner liked (a wide scene kept broad, centered where the eye goes). Kept as a test.
- **The blink after a swipe** (Dec. 6, 2026, a screen recording on build 146): swiping from a story to the next, the picture blinked as the reader landed on the edition. Frame by frame: the story layer, fading away over the edition, faded each of its parts on its own, so halfway its dark layers greyed the incoming card and the last story's photo showed through the new one. Done: the story layer fades as one picture, over an edition that already shows the same photo and card. The recording also showed reading on pausing at a caption's stop; that's the landing and pause taken out for feedback #33 and #34 (build 149).
- **Side cards in a swipe** (Dec. 6, 2026, a screen recording on build 149): swiping left or right in a story, the cards at the screen's edges took a moment to show up; they should be there from the start of the swipe, along with the main card. They were the edition's own, under the story layer, so they only showed once it had faded away. Done: the story layer draws them during the swipe, where the edition will have them, there within the first eighth of the swipe.

## What the owner liked

- The map idea at first (Dec. 2), then narrowed: it's fine **as a background or animation, not the main interface**.
- Nested zoom, orbs, page flipping and evoking the physical paper as *ideas to explore* (Dec. 2).
- Yahoo News Digest's edition model (Dec. 3).
- NYT's photo scrolling (Dec. 3).
- Pry's animations, and stories layered over video and photos (Dec. 3). Shared a screen recording of its chapter menu.
- The **low-positioned card** (photo-forward) and the **progress bar** (Dec. 3, round 3).
- The edition mockup direction overall (Dec. 3): "I like this direction." Specifically the **Anchorage Daily News masthead** and the **white story cards**.
- The **folded notes with the blur halfway down the card** (Dec. 3, round 8): "the best version of the folded notes."
- **Story mode's scrolling** (round 9): cards, photo gaps, caption cards and the photo dissolves worked as described.
- **The folding** (round 16): "I love the folding," though the animation is a bit much.
- A photo framed with the main animal in the middle, where the eye goes (Dec. 5, 2026, feedback #7). Kept as a test.
- Framings on build 137 (feedback #10, #13, #16): a portrait kept whole between the screen's sides, a close-up centered on the speaker's face, and a building made the focus and kept whole. Kept as tests.

## What the owner rejected, and why

| Concept | Reaction | Takeaway |
|---|---|---|
| Map as the main interface (statewide, zoom to read) | "I don't like picking articles this way." | Choosing stories needs a readable menu, not a map. |
| The Daily Flight (flyover tour) | Disliked. | No forced sequence or guided tour. |
| Statewide framing | ADN is Anchorage-first. | Default to Anchorage/Southcentral. |
| The Broadsheet (whole paper on one zoomable page) | "I don't like either of these." | Skeuomorphic newspaper layout didn't land. |
| Orbs (floating story bubbles) | Same. | Abstract shapes as a menu didn't land. |
| Wipe with the finger, wipe from the top, slide | Ditched (Dec. 3). | Keep transitions simple: crossfade or opposite-side wipe. |
| Typewriter / typed-note look | "It's weird" (Dec. 3). | Keep ADN's own type on cards. |
| Caption bar on the edition screen | Remove (Dec. 3). | Captions belong in the story view. |
| Folded notes with the blur at the top of the card | Dropped (round 8) for the halfway version. | Let the photo run further down behind the card. |
| Opening a story by lifting a blank card to the top | Replaced (round 9). | The card stretches in place with its text inside; the story is drawn up within it. |
| Sharp card corners | Round them (round 9). | Cards use a 10 px radius, captions 8 px. |
| White caption cards (shaded, mat, plain italic) | Chose dark glass in italics (round 12). | Captions read as part of the photo, not the story. |
| Captions narrower than the story cards | Match the card width (round 11). | Captions are 362 px, the same as story cards. |
| Cards that fold again as they scroll away | "The animation is a bit much" (round 16). | A third option unfolds once and stays open; both folding versions stay up to compare. |
| Finish the edition button at the end of story mode | Replaced (round 16) by the edition's own end card. | The end of an edition looks the same wherever the reader gets there. |
| Close button (X) over the story | "I don't like this X slapped over the story" (round 18). | Scroll back up past the headline: the story folds back into its card on the edition. |
| Disclaimer under The Rabbit Hole | Remove (round 18). | The story ends with the author card and The Rabbit Hole. |
| The next story opening inside story mode | Replaced (round 18): the reader wanted to swipe from there. | Between stories the reader is on the edition, at the next story, free to swipe or scroll on. |
| Reading on landing at each photo's caption stop and pausing a second (Dec. 5) | Got in the way of reading (feedback #33, #34, build 144). | The story scrolls on; the caption holds at its stop, and a tap or pinch opens the photo. |

## Constraints and practical notes

- Must work from **existing story content** on the ADN site: headline, photos and captions, body text. No per-story custom builds.
- **No newsroom effort required.** Every layout decision is automatic. Editors can override, but never have to.
- Needs a **focal point** for each photo so automatic cropping never cuts off faces. Software sets it automatically (face detection plus "what stands out" analysis); editors can correct it but never have to.
- Stories with zero or one photo need a good **text-led fallback**.
- **Framing rule (Dec. 3):** a phone held upright shows only about a third of a horizontal photo when it fills the screen. So the app finds a region of interest (people, or the salient part of a scene) and fits it in the open window between the masthead and the card. Close shots still fill the screen; wide scenes are shown as wide as possible over a blurred copy of themselves and pan slowly. Face detection must reject false faces (doors, roofs) by checking for skin tones and an eye. See `story-engine/analyze2.py`. Judgement added Dec. 3: photos whose detail is spread evenly (city aerials, crowds) are textures and fill the screen; so does any photo that loses only a sliver (≤15% of scale) by filling.
- **Story-mode layout rule (round 8):** the story text is split into cards at each photo's position in the adn.com story. The lead photo's gap goes after paragraph 4 (or 2 paragraphs before the second photo, if that comes sooner); gaps are at least 2 paragraphs apart (a photo too close to the one before moves down; with no room left before the end, it is left out). Story photos are framed for the open window above the frozen caption and do not move.
- **Subject-centering rule (round 10):** the app puts the photo's subject, not just the box around the people, in the middle of the screen.
  - **Why Urbach was cut off:** the old face finder (OpenCV's Haar profile detector) only sees faces turned one way. Urbach faces the other way, so the photo was read as a scene and centered on its busiest part, the men on the left.
  - **Faces now come from YuNet**, OpenCV's open face detector, which finds faces turned either way. It found him (91% confidence) and three other men.
  - **The subject is the biggest face that is in focus.** Photographers focus on their subject, so blurry faces in front of or behind them don't count. Sharpness is measured inside each face box.
  - **People standing behind the subject** (a smaller face inside the subject's head-and-shoulders) don't count either.
  - **Faces low in the frame** (bottom ~28%) belong to the foreground, such as a passerby or the back of a protest crowd, not the subject.
  - **Two or more sharp faces of similar size** are a group: the middle of the group goes in the middle of the screen. If the group is too wide for the phone, the app centers the main person instead.
  - **The caption only breaks ties.** Owner's rule: when the caption and the photo disagree, the photo's natural main subject wins. The caption decides only when two or more people are in focus and neither is clearly bigger (more than 1.3 times the width) than the person the caption names. Captions name the subject first and often their position: "Brooke Rollins, left, is joined by Robert F. Kennedy Jr." means the leftmost face. Her face is close in size to Kennedy's (he's 1.15 times wider), so the caption decides. Only a position attached to the first-named person counts.
  - **Five or more small faces of similar size** are a crowd, framed as a scene.
  - **Focus beats the caption.** "President Donald Trump, left, speaks as … Pete Hegseth listens" names Trump first, but he is a blurred shape at the frame's edge and the photographer focused on Hegseth. The app centers Hegseth, and the owner confirmed this is right.
  - **Results:** 12 of 31 photos now frame differently. Every subject photo puts its anchor at the screen's center line. See `story-engine/analyze3.py`.
- **Story text cleanup (round 11):** inside each paragraph, the RSS feed escapes the story's own markup (sometimes twice), so the mockups showed literal tags (`<i>`, `<b>`, `&amp;`) and the raw embed code for Hearken forms and newsletter sign-ups. The parser now keeps links, bold, italics and subheads and leaves embeds out. The kitchen story got back its 9 section subheads; the weekend guide got back its event names.
- **Author card (round 11):** ADN staff get their headshot, bio and a "More by" link to their author page, all from the credits Arc embeds in each adn.com story page. Opinion writers and contributors get the italic tagline at the end of their piece ("Trevor Storrs is president and CEO of …"), which moves out of the story into the card. Wire stories list the reporters and their news organization. No card when the byline is only an organization ("Associated Press"). The Iditarod story's RSS byline said "Anchorage Daily News", but its page now credits Zachariah Hughes, so the app uses the page's credit.
- **Caption handoff (round 11):** the caption freezes, holds for about 260 px of scrolling (was about 460), and the next card then rises over it. The caption fades from the moment the card appears until the card has covered about a third of it. To let the card slide over a frozen caption rather than push it up, each card after a photo overlaps the end of that photo's gap.
- **Card spacing rule (round 13):** from one card's bottom to the next card's top is the screen height less 80 px, whatever the caption's height. So the next card starts up from the bottom when the card above has 80 px left. The caption follows the card above 480 px behind it (was 600), so it still settles at the bottom about 140 px of scrolling before the next card appears. It stays fully visible until that card is about 36 px below it, then fades as the card covers it.
- **Between stories (round 14):** story mode is now one column that runs on through the edition.
  - The Rabbit Hole stops once it is all on screen (its bottom 60 px above the bottom, like a caption) and holds for 240 px of scrolling.
  - Then it scrolls on up. The photo fades to black over 300 px of scrolling, starting as the card's top nears the top of the screen. It stays black for 160 px while the card leaves. The next story's photo then fades in over 200 px, and its first card comes up from the bottom 20 px later.
  - From the Rabbit Hole's bottom to the next story's first card is 1,020 px, against 764 px between cards within a story.
  - The fades follow the scroll, so scrolling back reverses them. Moving into the next story moves the edition behind it too, so closing lands on that story's card.
  - The Next story and Back to the edition buttons are gone (the close button stays). The note on where the layout comes from moved into The Rabbit Hole. The last story in the edition ended with Finish the edition (replaced in round 16 by the end card).
- **Swipe zone (round 14):** sideways swipes change stories only once the bottom of the story's last text card is on screen. They keep working through the author card, The Rabbit Hole and the fade, until the next story's first card comes up.
  - Left is the next story in the edition, right the previous one.
  - The story slides with the finger. The other story's photo fades in and its first card slides in from the side to where it sits when that story opens. Letting go past 30% of the screen's width, or flicking, finishes the swipe; less springs back.
  - At either end of the edition the story gives a little and springs back.
  - The first time a reader reaches the zone, a short note says they can swipe.
- **End-card spacing (round 15):** the author card sits 16 px below the story's last card, and The Rabbit Hole 28 px below the author card (was 300; 633 px since round 29). In the folded version, The Rabbit Hole now comes up flat behind the author card, as the author card does behind the story, instead of arriving as a folded square; it still folds away at the top.
- **Related stories, on-topic links first (round 14):** when a story has a subsection (Iditarod, say), linked stories from that subsection come before side links, newest first within each group. Of the 16 stories, only the Iditarod story changed. Its Rabbit Hole is now Mark Nordman named interim CEO, Rob Urbach to step down, and the Expedition Class story. In production, Arc's story tags would make this match more precise than the URL's subsection.
- **Related stories (round 8):** adn.com's section and tag RSS feeds came back empty, so the mockup uses (1) earlier ADN stories the reporter linked to in the text, newest first, with titles read from each linked page; (2) stories in today's feed sharing the section and headline words; (3) more from the same section; (4) failing all of those, what's next in the reader's edition. A production build should use the story tags in Arc's content API.
- **Editions (round 16):** each edition is 8 stories: the reader's saved, unopened stories first (from any earlier edition), then stories they haven't been shown.
  - In the mockup, "new" means the next of today's adn.com stories, Alaska first. A real build would rank them from the reader's onboarding answers, and the 8 would move up or down with engagement.
  - The end card says what the next edition holds ("Your 4 saved, then 4 new"). Once nothing new is left, it says "That's everything so far" and offers the first story or the morning edition.
  - Editions after the first are labeled Edition 2, Edition 3 and so on.
- **Folded notes that stay open (round 16):** a third version alongside plain cards and folded notes.
  - On the edition, a card unfolds as it is swiped in, as before, but never folds again. Cards already seen wait at the sides as small open cards, not folded squares.
  - Creases are drawn at about 40% of the folded version's strength (0.035 against 0.09), with the highlight beside each crease faded to match.
  - In story mode, captions and cards unfold as they come up the first time. Nothing folds at the top of the screen (except The Rabbit Hole, since round 22), and scrolling back up or down again shows everything open.
  - Open story cards and captions show no crease marks. On a long text card a crease would only cross its first screen. This can change if the owner wants the creases there too.
- **Opening the next story (round 16, all versions; replaced in round 18, below):** after The Rabbit Hole and the fade to black, the next story begins as it does from the edition.
  - Its photo fades in with its edition card (headline and subhead, small, at the bottom, where it sits on the edition) over 200 px of scrolling.
  - The card holds for 160 px, then stretches open over the next 448 px exactly as when swiping up from the edition, with the story drawn up inside it.
  - In all: The Rabbit Hole holds for 240 px; the photo fades to black over 300 px, starting when the card's top is about 120 px from the top of the screen; black for 160; then the fade-in, hold and opening above.
  - The fades and the opening follow the scroll, so scrolling back reverses them.
- **End card in story mode (round 16, all versions; replaced in round 18, below):** after the edition's last story, the photo fades to black and the edition's end card fades in where it sits on the edition. Load a new edition fades to black, closes the story and lands on the new edition's first story card.
- **Swiping, round 17:** sideways swipes change stories anywhere in a story, not only past the end of its text.
  - The other story's edition card comes in from the side, arcing up and growing like a card on the edition. In the folded versions it unfolds as it comes (left to right, then top to bottom), so the swipe finishes at the edition's slower pace. In the stay-open version, a card already opened comes in open.
  - It lands exactly where that story starts: photo, with the card low on the screen. Scrolling opens it, as swiping up does on the edition; tapping the card opens it too, and its Later button saves the story.
  - Links in story text can't be dragged by the browser, so a swipe can start on one.
- **Back to the edition (round 18):** there's no close button.
  - A story's column starts with a 448 px lead above its first card: the distance the card travels as it opens. A story opens scrolled to the end of the lead, so it looks as before.
  - Scrolling up into the lead plays the opening backwards, following the scroll: the headline card shrinks and drops back to where it sits on the edition, and the masthead and the other cards come back. At the top, the reader is on the edition at that story.
  - Let go part way and it settles: above 60% of the lead it springs back open, otherwise it folds away.
  - The first time, after the swipe hint, a hint says "Keep scrolling up to go back to the edition." (Both hints removed in round 30.)
- **After a story (round 18, all versions):** The Rabbit Hole holds for 240 px (since round 30, a one-second rest at mid screen instead), then scrolls up; the photo fades to black over 300 px and stays black for the last 160 px as The Rabbit Hole leaves the top. Then, under the black, the reader is on the edition at the next story, and the screen fades up from black.
  - The first time, a hint says "Scroll on to open it, or swipe for others." (Removed in round 30.)
  - After the edition's last story, it's the edition's own end card.
  - **A flash of the last story's photo (round 19).** The owner: "Sometimes when you vertical swipe between stories, after the fade to black, the original photo from the story you finished comes up for just an instant before the new story displays… Coming out of the black screen, it should go right to the next story."
    - Cause: the edition's photo is a picture element that is reused when the story changes; only its source changes. A browser keeps showing the old picture until the new one has loaded, and nothing had fetched the next story's photo before the switch. (Through round 17 the next story was already in the column, so its photo loaded on the way.) The black lifted 60 ms after the switch, so on a slow load the finished story's photo showed through until the new one arrived. It could also happen when the edition had moved on to a story's second or third photo before it was opened.
    - Fix: while a story is read, the photos of the stories either side are fetched and decoded ahead. After a story the black holds until the next photo is ready: at least 60 ms, as before, and at most 1.2 s. Under the black the photo changes at once, with no crossfade. If the photo still hasn't arrived after 1.2 s, the edition comes up with its card on black and the photo fades in when it lands; the old photo is never shown. Swipes follow the same rule.
  - The trackpad or mouse-wheel momentum that carried the reader out of a story doesn't open the next one; that takes a fresh scroll after a pause of at least 160 ms.
- **Swipes land on the edition (round 18):** the other story's edition card comes in as in round 17. Once it's in the middle, the edition takes the same photo framing and card, and the story fades away over 320 ms, uncovering the masthead and the cards on either side. The owner's rule from round 17 still holds, since every story now starts on the edition.
- **Mouse wheel and trackpad (round 18):** on the edition, scrolling down opens the story in front, following the scroll, as swiping up does. When the scrolling stops, it finishes opening if it got past 22% of the way, or falls back.
- **Masthead mockups (round 18):** two screens, otherwise the plain-cards edition.
  - "ADN Editions": ADN in the masthead's serif (Newsreader, 27 px, semibold), Editions in Inter, the app's sans, at 23 px regular.
  - "Anchorage Daily News Editions": the masthead as it is (23 px rather than 24, so both fit on one line), then Editions in Inter, 19 px regular. The date and edition sit below, with the story and saved counts at the right of that line.
  - Every screen has a `masthead` Tweak (current, adn-editions, full-editions).
- **Creases on story cards:** none for now (owner, round 18).
- **Down the rabbit hole (round 23):** every story in The Rabbit Hole opens in the app.
  - 17 stories were added for this: the earlier ADN stories the reporters linked to, read from their adn.com pages with their photos, captions and author cards (see `story-engine/deep.py`). Their own Rabbit Holes use only stories the app has, so every tap stays in the app. Production would draw on the whole archive.
  - Tapping one dips to black, as reading past a story does. The story's photo comes up with its edition card, and half a second later it opens. The first time, a hint said "Swipe either way to go back to your edition" (removed in round 30).
  - Swiping either way brings in the edition card of the story the reader went down from, and hands over to the edition there with "Back in your edition." Reading past the end or scrolling back up past the headline land in the same place. The edition's progress bar and story count are hidden on the way.
  - From the Saved Edition or the Clippings Edition, the way back is to that edition, at the same story.
  - A detour's own Rabbit Hole never offers the story the reader went down from. When it finds nothing related, it lists what's next in the edition, and tapping one lands on the edition at that story.
- **Saved Edition and Clippings Edition (round 23, named in round 24):** the masthead's "2 saved" is replaced by two links, Saved Edition and Clippings Edition, each opening its own edition, newest first. From either one, the links lead back to today's edition (at the story the reader left) or to the other one. On the long masthead they get a line of their own.
  - Cards have a Save button (a bookmark, filled gold when saved) and a Clip button (a paperclip, blue when clipped), and a story's heading has both. Badges by the kicker show a story is saved or clipped; tapping one takes it off. In the Saved Edition, an unsaved card stays until the reader leaves, so it can be saved again.
  - A saved story leads the next edition once. If it isn't read there it doesn't lead again; it stays in the Saved Edition. Saving it again (after unsaving) lets it lead again.
  - Read means scrolling past two-thirds of the story's text. Reading a saved story unsaves it, with no note since round 30 (it used to say "Read. Removed from your Saved Edition"). A clipped one leaves the Saved Edition too and stays in the Clippings Edition (round 25). A read story doesn't lead an edition.
  - The Clippings Edition keeps a story for good, read or not, until the reader takes the badge off. In the mockup, it starts with two older stories so there's something to see.
  - The two stories saved in the morning edition count as having led it.
- **The final design (round 26):** plain cards, screens 1 and 4. `build.py` builds only those two now (`--all` builds all eight with the current logic; the canvas keeps the other six as built in round 25).
  - The Rabbit Hole is the one thing that folds. Coming up, it opens like a folded note over the first 388 px it rises into the screen; a short one is fully open by the time it stops. Leaving, it folds away at the top as before.
  - Since round 29 it sits three-quarters of a screen (633 px) below the author card, so it comes on screen as the author card's bottom reaches three-quarters of the way up, after a stretch where the story's last photo shows on its own.
  - The rest (round 30): reading on, the page stops as The Rabbit Hole's middle reaches the middle of the screen (its top at 232 px for a 380 px Rabbit Hole, never above 56 px), holds still for one second, and longer while wheel events keep coming (until 160 ms without one), then scrolls freely. The scroller can't scroll meanwhile, which also ends a phone's fling. As before, the photo starts fading to black as The Rabbit Hole's bottom passes 460 px from the top.
- **The whole photo in its gap (round 26):** the edition and a story's start are unchanged. The zoom follows the scroll, both ways.
  - The middle of a gap is where the card above has 40 px left on screen (the next card then shows 40 px at the bottom). The photo starts zooming out when the card above's bottom reaches the middle of the screen and is whole 280 px of scrolling later, 100 px before the middle of the gap. The lead photo's zoom starts no sooner than the story does.
  - From there it stays whole as the reader reads on, and the next card slides up over it (round 27; in round 26 it zoomed back in after the middle). Scrolling back up past the gap zooms it back in.
  - Whole, the photo and its caption, 10 px under it, are centered on black between 56 px from the top and 56 px from the bottom, with the photo as large as fits. A photo that was shown over a blurred copy of itself loses the blur and its soft edges as it zooms out.
  - The caption rises with the card above and stops right under the photo, arriving just as the photo is whole (round 27; it used to stop 110 px above the screen's bottom). It fades as the next card covers it.
  - The catch: if scrolling stops (220 ms with no scroll) within 140 px of a gap's middle, the page eases to the middle in about a quarter of a second.
  - Once the photo is 90% of the way out, the gap shows a zoom-in cursor and a tap opens the viewer.
- **The photo viewer (round 26):** the photo grows out of its place in the story to fit above its caption while everything else fades over 320 ms, leaving it alone on black.
  - The caption is pinned to the bottom of the screen on a dark band, italic Newsreader at 15.5 px, with the credit under it in Inter at 11 px. The photo sits above it, starting 64 px from the top.
  - Pinch to zoom, up to 4×, about the spot between the fingers. Once zoomed, a drag pans, and the photo always covers the screen where it can. Double tap zooms to 2.5× on that spot, or back out. On a computer: double-click, drag, a trackpad pinch (ctrl + wheel) or a two-finger trackpad pan.
  - The X at the top right (or Escape) shrinks it back into its place, and the story comes back where the reader left it.

## References the owner responded to

- Yahoo News Digest (2014): twice-daily editions of about nine stories, each broken into "atoms"; Apple Design Award.
- The NYT app's photo scrolling.
- Apple News Format: proof that reusable, templated motion (parallax, sticky headers) works on ordinary stories.
- Pry (Tender Claws, 2014): chapter menu of full-screen looping video, with a row of small white text cards; the centered card is solid and the neighbors translucent; swiping changes the footage; opening a chapter fades through black to text.

## Mockups built

- Dec. 2: Map concept (6 screens). Rejected as the main interface.
- Dec. 2: Broadsheet and Orbs (8 screens). Both rejected.
- Dec. 3: **The edition, built automatically from 8 real adn.com stories** (5 screens, one per motion style). See `story-engine/`.
- Dec. 3, revised: 4 screens. Crossfade, opposite-side wipe, a photo-forward version with low compact cards, and a version with an edition progress bar. Photos drift randomly and rotate every ~7 seconds; crime stories get a gentler push-in only.
- Dec. 3, round 3: 3 screens. Low card with a thin wordless progress bar; folded typed notes that unfold as you swipe; folded cards in ADN type. Photos drift endlessly between random waypoints.
- Dec. 3, round 4: 2 screens. Low card with the progress line at the bottom; and the two-way fold (blank square → opens left-right → top-bottom).
- Dec. 3, round 5: folded notes now sit fully on screen at the left and right edges (about 68×84 px); a full-width drag plays both unfolds in order; auto-finish takes up to 1.7 s; tap a folded note to bring it in.
- Dec. 3, round 6: smart framing on both screens; folded notes rest lower and arc up as they unfold.
- Dec. 3, round 7: 3 screens. Plain cards with small, low side cards; folded notes with blur at the card's top; folded notes with blur halfway down the card. Texture photos fill the screen.
- Dec. 3, round 8: 4 screens on two rows. Row 1: plain cards and folded notes (halfway blur), now with a "You're caught up" end card and **Load a new edition** (8 more stories from today, led by any saved-but-unopened stories). Row 2: **story mode**, plain and folded, opening on the Iditarod story. Every one of the 16 stories in both editions opens in story mode.
- Dec. 3, round 9: same 4 screens. Captions stop 60 px above the bottom; rounded corners on every card, including the folding ones; swipe up on a card to open it (the card's top follows the finger); the opening is now a stretch with the story drawn up inside the card.
- Dec. 3, round 10: same 4 screens with subject-centered photo framing (YuNet faces, in-focus subject, caption cues). Urbach's face is now centered; so are Rosen, Sullivan, Rollins and Browning (the runner, who was previously framed as a scene).
- Dec. 3, round 11: same 4 screens plus a **caption options** board (A: shaded warm gray; B: white with a thin inner frame, like a photo mat; C: italic serif; D: dark frosted glass). The story screens use A until the owner picks one; on a computer, the captionStyle Tweak switches between them. Captions are full card width, links are ADN blue and underlined, embeds are gone, and every story with a named author ends with an author card, then The Rabbit Hole.
- Dec. 3, round 12: captions are dark frosted glass with the text in italic serif (Newsreader, 16 px), justified with hyphenation so each line runs the full width of the card. Every screen uses it; the caption options board marks D as chosen.
- Dec. 3, round 13: the next card comes up from the bottom when the card above has about 80 px left on screen; captions follow the card above more closely.
- Dec. 3, round 14: the story screens run on from one story to the next. The Rabbit Hole pauses, scrolls away as the photo fades to black, and the next story's photo and first card come up. Past the end of a story's text, swipe left or right for the next or previous story. The Rabbit Hole now leads with linked stories on the story's own subject.
- Dec. 3, round 15: The Rabbit Hole sits 28 px below the author card (was 300).
- Dec. 3, round 16: renamed **ADN Editions**. 6 screens on two rows: plain cards, folded notes, and the new **folded notes that stay open** (unfold once, never fold again, fainter creases), each as an edition and in story mode. In every version, the next story opens from its small edition card, and reading past the edition's last story reaches the end card with Load a new edition. Editions lead with saved stories, then new ones, 8 in all. The Finish the edition button is gone.
- Dec. 3, round 17: swipe sideways anywhere in a story; the other story arrives as its edition card (unfolding in the folded versions) and starts there.
- Dec. 3, round 18: 8 screens. No close button: scroll back up past the headline and the story folds back onto the edition. Reading past a story, or swiping to another, lands on the edition at that story. A mouse wheel or trackpad opens stories on the edition. Two masthead mockups: ADN Editions, and Anchorage Daily News Editions. The disclaimer under The Rabbit Hole is gone.
- Dec. 3, round 19: no flash of the finished story's photo coming out of the black: the next photo is loaded ahead, and the black waits for it.
- Dec. 3, round 20: captions stop higher, with their bottom 110 px above the screen's bottom (was 60), halfway back to where they first stopped.
- Dec. 3, round 21: side cards on the edition 30% larger.
- Dec. 3, round 22: The Rabbit Hole stops with its bottom 90 px above the screen's bottom (was 60), and in both folded versions it folds away at the top as the screen goes dark.
- Dec. 3, round 23: stories in The Rabbit Hole open in the app as a detour (17 linked stories added); swiping, reading past the end or scrolling back up returns the reader to the edition where they were. Saved Articles and Clippings replace "2 saved": each is its own edition, with Save and Clip buttons and badges on the cards. A saved story leads the next edition once and is unsaved once two-thirds read, unless clipped.
- Dec. 3, round 24: Saved Articles and Clippings renamed Saved Edition and Clippings Edition.
- Dec. 3, round 25: a clipped story leaves the Saved Edition once read, and stays in the Clippings Edition.
- Dec. 3, round 26: plain cards are the final design (screens 1 and 4); the other screens stay as they were in round 25. In a story, each photo zooms out in its gap to show the whole picture, holds and zooms back in with the scroll, and a reader who stops near the middle is eased there. Tapping the whole photo opens it on its own, to pinch, pan and close with an X. In plain cards, The Rabbit Hole unfolds as it comes up and folds away at the top.
- Dec. 3, round 27: once a photo has zoomed out it stays whole as the reader reads on (no zooming back in), and its caption rises to sit right under it.
- Dec. 3, round 28: each photo is framed the same on the edition and in the story (the more zoomed in framing), and its drift holds as a story opens, so swiping up no longer zooms the photo.
- Dec. 3, round 29: The Rabbit Hole comes up, folded, once the author card's bottom is three-quarters of the way up the screen (it was 28 px below the author card), with the story's last photo in the space before it.
- Dec. 3, round 30: reading on, the page rests for a second as The Rabbit Hole reaches the middle of the screen, then scrolls on (it used to hold for 240 px of scrolling with its bottom 90 px above the screen's bottom). No more scrolling and swiping hints, and no note when reading a saved story takes it out of the Saved Edition.
- Dec. 4: the native iPhone app begins in `editions/` (plan: `docs/adn-app/ios-plan.md`). Built like Deets, from the iPad: GitHub's Mac runners build it and TestFlight delivers it, under the owner's own developer account for now. Its core ports the final design's framing and edition rules, tested against the mockup; the first screens run on made-up demo stories.
- Dec. 5, the app (from the owner's notes on TestFlight build 129; the mockup isn't changed): the edition card is 30% wider and 20% taller (317 by 360), with no section label, reading time or Read button; the headline and summary fill it, flowing around Save and Clip as two small icons in the top-right corner. Side cards are 70% of the middle card and almost covered by it. The darkening at the top of a story is over the photo only, behind the cards. A photo that doesn't fill the screen fades into the background at its top and bottom. No automatic zoom-out in the gaps (round 26's): instead, reading on, the page's momentum lands where each photo's caption stops and pauses a second; a pinch there, or a tap on the photo, opens **gallery mode** (the text goes, the photo can be zoomed and moved, a small X brings the text back). A feedback button (for testing) takes a screenshot with a note and where the app is.
- Dec. 5, later (the owner): photo framing should understand the story and the caption, without making the reader wait. The plan, in layers: the phone analyzes each photo as it downloads (faces and which are in focus, where the eye goes, the caption's "left" or "right"), with reasons it can show; later, if needed, a story-aware pass when a story is published, whose answer comes with the feed. Rules always do the placing, so feedback can tune them. Feedback is for every part of the app, from many testers eventually: each note says who and when, and goes to a private repo; the owner's notes are acted on, other testers' wait for the owner's review.
- Dec. 5, from the owner's first eight feedback notes (build 135): people and animals aren't cut by the screen's sides; maps and diagrams are shown whole; with no people, an object that stands out is the focus; scenes are centered where the eye goes; gallery mode zooms out to the whole photo; edition card text is sized to fill the card. The phone now also finds people's whole bodies, cats and dogs, objects that stand out and text.
- Dec. 6: the editions follow adn.com's homepage, in the editors' order (for testing; v2 orders them for each reader).
- Dec. 6, cropping: a grid of portraits shows the main person's own picture on the edition and fades to the whole grid in the story; plain bars in a photo's file are left out (feedback #9, #11).
- Dec. 6: staff writers' bios and headshots on the author card, learned from adn.com's story pages and rechecked monthly.
- Dec. 6, notes on build 140: graphics shown whole on black; big lettering not cut mid-word; on the edition, the subject above the card (feedback #24, #28, #29).
- Dec. 6, notes on build 144: reading on no longer stops at photos (the caption holds as the story scrolls on); swipes can follow one another without waiting; small portraits in rows shown whole; older Rabbit Hole links titled (feedback #31–#35).

## Open questions

- Should links inside a story's text open in the app as detours too? (Mockup: they still open adn.com.)
- How many editions a day? (Stories per edition: 8 to start, then adjusted with engagement, round 16.)
- Which engagement signals move the edition size up or down: stories opened, stories finished, editions loaded?
- What does onboarding ask, so new stories can be ranked for each reader?
- In the photo viewer, should swiping sideways move to the story's other photos?
- Which masthead: as it is, ADN Editions, or Anchorage Daily News Editions?
- Who decides the order: editors, the reader's history, or both? (Dec. 6: the editors' homepage order for testing; v2 layers onboarding preferences, reading history and the editors' choices.)
- What happens to a carried-over story that has been updated since the reader saved it?
- Does "browse past" mean the story is gone for good, or available somewhere?
