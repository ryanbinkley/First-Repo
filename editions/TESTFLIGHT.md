# TestFlight builds

What each TestFlight build is for, newest first. To ship one, add a line here and commit with
`[testflight]` in the message, or start a manual run of a commit that passed its tests (see README.md).

- **0.1, Jan. 1, 2027 (photos come on a slow connection)**: A story's photo never came for the owner, on a slow connection
  (feedback #187). The feeds link the photographers' originals: 9 MB for a typical lead photo that day, 18 MB for the
  largest, and all of a story's photos were asked for at once. Now the app asks adn.com's resizer for each at the size it
  keeps, about 440 KB, which looks the same. A small one of about 40 KB shows first. The photo on screen comes before all
  the others, and one that doesn't come is asked for again for as long as it's on screen. Before, a download cut off when
  the reader left the app could leave the photo out until they left and came back again. Feedback notes now say whether
  the photo had come, and how long readers wait is recorded (`photo_came`). A new UI test, `testPhotosComeLate`, gives the
  app a bad connection.
- **0.1, Dec. 30, 2026, third (videos in X's posts play)**: The owner tapped a video in a post from X and got X's turning
  wheel, for a minute. The app let no video start by any means but a direct tap, a stricter rule than Safari's; with it,
  on a simulator, iOS loaded nothing of the video and X's player never started it. With Safari's rule (a video with
  sound waits for a tap) the same video played in about 3.5 seconds, there. How long each one takes on the readers'
  phones, or that it didn't play, is now recorded (`post_video`). A new UI test, `testPostVideo`, plays one.
- **0.1, Dec. 30, 2026, second (testers can open stories with posts; a group in a dim room)**: The owner asked how to see a
  post from X or Instagram in the app on a day their edition had none. For testers only (TestFlight, not the App Store),
  Your editions, from the edition's name at the top of the screen, now has "See stories with posts": the three newest
  adn.com stories with posts, those with both X and Instagram first, in the place of the edition, even ones already
  read. And a photo the owner reframed in a story on the iPhone (feedback #185): several people around a table in a dim
  room. The phone took them all for out of focus, since no face was sharp, and showed one of them large. In a photo that's
  soft all over, a face is now measured against the sharpest one there; and someone at the photo's own edge with a face
  as big as the others' is one of the group, so all of the photo's width shows. Of the 176 notes' photos replayed, only
  that one changes.
- **0.1, Dec. 30, 2026 (the edition ready before it's opened; posts from X and Instagram; five photos)**: iOS now wakes the app soon
  after each edition's time, for about 30 seconds: it gets the stories, makes the edition, and downloads and frames the
  first photos. It shows at once when the reader opens it within two hours; later than that, newer stories are looked
  for first. iOS decides when, and whether: not if the app was swiped closed, or with Background App Refresh off or Low
  Power Mode on; then it loads as before. Nothing made ahead counts as shown, or as reading, until the app is open. And a
  story's posts from X and Instagram, which the app left out, show where adn.com has them, live, with their pictures and
  video. They load as the reader nears them, however slow the connection; until then, or without one, the post's words
  show. A tap on one's link opens it in the app's browser. An example post from each was seen live, whole, on a simulator;
  iOS waking the app can only be tried on a phone. How both do on the readers' phones is in the events (`background_refresh`, `post_loaded`).
  And five photos the owner reframed on the iPhone (feedback #180–#184): someone leaping or bent over, whose body the phone
  doesn't find, is kept whole on the screen (it had framed one such photo on a bystander: the rule of Dec. 29 for a
  person with their face hidden took them for the one the caption names); someone lying down is higher on the edition,
  all of them above the card; and when two things stand out alike, both are shown, not the surer one. Of the 175 notes'
  photos replayed, seven move on the iPhone, those five included, and three of the five on the iPad.
- **0.1, Dec. 29, 2026, second (a new edition shows sooner; one person in a story's photo)**: The edition waited until its
  first three photos were downloaded and analyzed, one after another, for up to 2.5 seconds; in 16 of the 27 editions
  that could be checked, that ran out before the first was done. Now all three are downloaded at once, only the first is waited for,
  and it's the photo the edition opens with (it had been the homepage's top story's, even if the reader had read that).
  How long each step takes is recorded (`edition_loaded`). And two photos the owner reframed on the iPhone (feedback
  #178, #179): in a story, one person who fits in the open space is centered in it, all of them, not only their head and
  shoulders; a close-up has the whole head in the middle, from the hair to the chin; and the screen's side doesn't cut
  the back of a head, which the phone now measures from the outline of the people in the photo. Of the 170 notes'
  photos replayed, eleven move in stories on the iPhone, those two included; none on its edition, or on the iPad.
- **0.1, Dec. 29, 2026 (full bylines; real headlines in The Rabbit Hole; bios; labels; stock photos)**: Seven fixes from
  a tester's feedback that the owner approved. A writer from another newsroom has it in the byline, as on adn.com
  ("Name, Newsroom"); the feed has only the name, so the phone reads it from the story's page, ahead of the reader. The
  Rabbit Hole shows a linked story's own headline once it has come, not one made from its address with names in lower
  case, and says what it is: "More on this story", and where from. A staff writer's bio was missing for a month if the
  first page read with their name was a reprint with nothing about them; they're now looked up again on their next
  story. Section labels are "Crime & Courts", "Nation & World" and "Things to Do". Where a story's photo is a stock
  image, the text goes on in one card, with no gap. And when a caption names one person, and the one person found whole
  has their face hidden, the photo is framed on them, not on a face found in the crowd. Of the 168 notes' photos
  replayed, none changes, on the iPhone or the iPad.
- **0.1, Dec. 27, 2026 (a close-up's face in the middle above the card)**: A photo the owner reframed on the iPhone
  (feedback #177). The rule for room above a person's head (13% of the screen's height) pushed a close-up's face down
  by the card, with a band of the blurred copy above it. On the edition, that room now goes only as far as puts the
  face in the middle of the space above the card; the top of the head stays on the screen, and the size is the same.
  People farther off keep all of the room, and in stories nothing changes. Of the 168 notes' photos replayed, nine move
  up on the iPhone's edition, all close-ups, by 14 to 78 points (seven of them by 39 or more); none changes on the iPad.
- **0.1, Dec. 24, 2026 (iPad: the photo changes with its caption; signs; what a story's photo shows)**: Four notes from
  the owner's iPad (feedback #173–#176). In a story, the photo now changes just before the next one's caption appears at
  the bottom; it waited until that photo's break was nearest the middle of the screen, so after a short card the next
  caption was up under the photo before. A caption fades with its own photo. Big lettering across a photo (a name on a
  building) is no longer cut by the screen's side or the details card in a story, or by the deck on the edition, even
  when something else was found to be the focus. With no such lettering, a photo's main object is whole in a story's
  open space, not behind the details card or the caption, unless something bigger and surer is beside it. And a photo
  with large type across it is no longer taken for a cover or poster if its caption says it's a sign, or gives the date
  it was taken: it has blurred edges, as large as shows all of the lettering (phone and iPad). Of the earlier notes'
  photos replayed, none changes on the iPhone or on the iPad's edition; 16 move in an iPad story, two of them for their
  lettering, the rest to show their main object.
- **0.1, Dec. 23, 2026 (a crowd in the middle; a big object centered above the card; signs aren't a chart)**: Three
  photos the owner reframed on the iPhone (feedback #170–#172). A crowd too many to keep whole was centered where the eye goes, and the
  screen's side could cut someone in half; it's now centered on the most people who fit whole on the screen, and the
  slow drift keeps them there. On the edition, a big main object with no one in the photo (a truck, at least 40% of the
  photo's height) is now itself in the middle of the space above the card; it was the scene around it, which left the
  truck low, close to the card. Smaller objects stay with their setting, and in stories nothing changes for them. Of
  the 160 earlier notes replayed, two change, both big objects on the edition, by 3 and 36 points. And a street full of
  signs, no person or big object found in it, was still taken for a chart, shown whole and small on black. A caption
  with the full date the photo was taken ("Sunday, June 7, 2026") now makes it a photo, with blurred edges, as large as
  shows all of where the eye goes (42% of the fill size for that one, as the owner had it; phone and iPad).
- **0.1, Dec. 23, 2026 (iPad: the lead photo in the open space as a story opens)**: Three notes from the owner's iPad
  on the build before (feedback #166–#168). As a story opens, its lead photo's subject is now in the middle of the
  space above the story card, about 120 points higher than before; it moves down to its break's place while the
  card covers it. A note or a reframe made then is about that space, and the reframe screen draws the story card where
  it is. A framing set by hand in a story goes in the middle of either space; one set on the build before stays where
  it was put. One person alone in a story is larger: their face is at least 42% of the window's height, as far as the
  size that covers the screen allows. Small print in a photo no longer makes the app take it for a cover or poster,
  shown whole with sharp edges on black (phone and iPad). Of the phone's 162 earlier notes replayed, none changes.
- **0.1, Dec. 23, 2026 (iPad: larger photos, clear of the weather card)**: Twelve notes from the owner's iPad (feedback
  #154–#165). On the edition, a photo's subject now goes in the open space above the weather card, not in the middle
  of everything left of the deck, and photos are larger: at least 92% of the
  size that covers that space (it was often 65–77%), with one person small in a photo brought closer, up to 140%, and
  a group made smaller only as far as shows them all. In a story, a photo with no one in it stays as large as the
  screen instead of shrinking to fit the window. The end card's scenery is at 118% of the covering size or more. Signs
  in a news photo no longer make the app take it for a map or chart, which it shows whole and small with sharp edges on
  black (phone and iPad). Big lettering isn't cut by the iPad's deck, and the text reader now looks for it in every
  photo with no faces, so photos are analyzed again once with this build. A framing set by hand on the iPad's edition
  is used only there, and one set in a story only in the story: the edition's could cut the subject off as the story
  opened. Maps and charts are clear of the weather card too. (Framings set in a story on the iPad before this build aren't used any more.) A story's first card
  starts no lower than 61.5% of the way down the screen. The reframe screen shows where the weather card is. A
  note about the lead photo no longer names the second one. Of the phone's 150 notes replayed, none changes.
- **0.1, Dec. 21, 2026 (no Alaska Journal reprints; a crowd the caption is about)**: While the homepage feed is
  stopped, the editions come from adn.com's latest stories, and the Alaska Journal's weekly issue had filled half of
  one: ADN stories from 7 to 14 days before, reprinted under new addresses dated the issue's day, so they looked new
  (feedback #150–#153). The Journal's stories are now left out of editions built from the latest stories, and of the
  latest stories added after the homepage's; the editors can still put one on the homepage. Photo framing: when the
  caption is about people ("Travelers wait in long lines …") and too few faces are found in the photo, the phone
  looks again in six parts of it, closer up, and a crowd of faces is what the photo is framed on, not where the eye
  goes (feedback #149: no face found in a long line of travelers along one side; the owner moved to the line). Photos
  are analyzed again once with this build.
- **0.1, Dec. 21, 2026 (a texture's subject in the middle of the story)**: Photo framing on the phone. A photo with
  detail spread evenly and no one found in it (a "texture": a crowd, a field) filled the screen and couldn't move, so
  in a story what it's about could sit high on the screen (feedback #148: the owner zoomed one out to 93% of the fill
  size and moved its subject down into the middle of the open space; feedback #125, earlier: 84%). Such a photo is now
  shown at 88% of the fill size, never narrower than the screen, over a blurred copy, and in a story it comes down so
  what it's about is in the middle of the open space, until its bottom is at the bottom of the screen. A texture with
  people or animals to keep whole fills the screen as before. Of the notes replayed, only #125 and #148 change, both
  closer to the owner's framing.
- **0.1, Dec. 20, 2026 (an animal the caption names isn't cut off)**: Photo framing. With no one in a photo and
  something big standing out, the app keeps up to 80% of the photo's width on the screen, for buildings and the like.
  The phone's animal finder knows only cats and dogs, so a fish from edge to edge was treated like a building and
  its ends were cut (feedback #147: the owner zoomed it out from 15% of the fill size to 12%). When the caption names
  an animal (a fish, a moose, a bird), what stands out is that animal, kept whole on the screen like people and
  animals already are: the app now frames that photo at 12%. Place names in capitals aren't animals ("Eagle River",
  "Moose Pass"). Of the 144 notes replayed, only #147 changes.
- **0.1, Dec. 19, 2026 (old stories when the homepage feed stops)**: The editions lead with the homepage's top
  stories, from a feed of adn.com's homepage. That feed stopped updating on Dec. 16 in the evening, so the next
  editions still led with its stories, three days old, and a top story the reader had swiped past came back once
  more (feedback #144–#146). When adn.com has published more than six hours past the homepage feed's last
  update, the app now takes it as stopped and makes the editions from adn.com's latest stories instead, Anchorage
  first, until the feed updates again. Feedback notes say which feed the stories came from ("Feed").
  Photo framing: a caption that names two people together ("Pat Example, left, and Lee Sample wrestled …") is
  about both, so when the phone finds no one in the photo it's no longer pushed toward the first person's side
  (feedback #146: the owner moved a wrestling photo from x 0.20 to 0.59; the app now frames it at 0.61).
- **0.1, Dec. 18, 2026 (pick up on your other device where you left off; Share; the iPad's reframe button)**: The phone and the iPad share the
  reader's edition and their place in it through iCloud (the same Apple Account on both, no sign-in in the app):
  start an edition on the phone, and the iPad shows the same edition at the same story, or opens the story you
  were in and scrolls to where you were, and the other way around. What's read, opened, swiped past, saved and
  clipped counts on both, and the editions and times set on one are set on the other. It usually takes a few
  seconds; the device you pick up shows your place when you open the app, or as it comes. On one device, the app
  also opens where you were after it has been closed. Feedback notes say where the place came from ("Sync").
  Sharing between devices starts with build 280: build 279 went out without iCloud (Apple refused the request that
  turns it on for the App ID), so each device kept its own place.
  On the iPad, after a photo had been open in gallery mode, a note and the reframe button went on using that photo,
  not the one in the story's window (feedback #143): gallery mode now keeps its own, and once it's closed both are
  about the window's photo again.
  A feedback note needs a name again: Save still comes on with a note or a reframed photo, and without a name it
  says so and goes to the name instead of saving (the device keeps the name for next time).
  Share, beside Save and Clip, sends a link to the story on adn.com (the share sheet: Messages, Mail, copy and so
  on), in room the screen already had: at the end of the section's line over the headline, under Clip across
  from "Published …" on an edition card, and as a third icon at the end of the story.
- **0.1, Dec. 18, 2026 (framing: a group that just doesn't fit, a caption about people no one found)**: Photo
  framing on the phone: a group of people a little too wide for the screen is shown smaller so all of them fit,
  centered on the group, no longer centered on its main person with the others off the screen (down to two-thirds
  of the size; a group wider than that is still centered on its main person). Feedback #140: the owner zoomed a
  row of three out from 75% to 52%, centered on them; the app now frames it at 54%. And when the caption is about
  people (workers, visitors, fans …, now also after a word or two saying which, like "Cannery workers") and the
  phone finds no one in the photo, something that stands out at its side is no longer the focus: it's framed as a
  scene, on where the eye goes (feedback #141: the owner moved one from 74% across to 49%, the middle; the app now
  frames it at 49%).
- **0.1, Dec. 18, 2026 (the right photo every time; the iPad's story card and gallery; photos in a story's window; reframing past the edges)**:
  A photo could show where another one belonged: a picture kept on the screen while its photo changed (the
  iPad's edition photo as the deck turns, an author's headshot) went on showing the photo it had first loaded,
  in the new one's frame (feedback #133). Each picture now shows only the photo it's for. On the iPad in
  landscape: the story card on the right starts with the subhead, the section and the byline left to the details
  card (feedback #134, #135); in gallery mode the caption stays where it was in the story, at the same width
  (feedback #139). Behind a story on the iPad, a photo that can't show its subject in the story's window while it
  covers the whole screen now covers only the window: its subject comes to the middle of the window, zoomed out if
  it's too big for it, and the blurred copy fills the rest of the screen, mostly under the cards (feedback #136,
  #137: the owner zoomed a person low in the photo out to 74% and centered them; the app now frames it at 79%,
  centered). Reframing on the phone and the iPad, one finger moves the photo past the screen's edges too, until a
  quarter of it is left on the screen, and it stays where it was put (feedback #138); framings not dragged past
  the edges show as before.
- **0.1, Dec. 17, 2026 (framing: a caption about people, a photo of a screen)**: Photo framing, phone and iPad:
  when the caption is about people (visitors, fans, residents, a crowd …) and names no one, and only one face is
  found, the photo is framed as a scene, zoomed out on everyone, no longer on that one face (feedback #131: the
  owner zoomed out from 85% to 48%; the app now frames it at 61%). Large type on a screen in the photo (the
  caption says "on a computer monitor" or "in this photo") no longer makes it a cover or poster shown whole: it's
  framed as a photo, the lettering kept on the screen (feedback #132: the owner zoomed in from 31% to 52%; the
  app now frames it at 51%).
- **0.1, Dec. 17, 2026 (framing: people in a scene, framed on them)**: Photo framing, phone and iPad: in a scene
  with several people in focus (a row of people at a table in a wide room), where the eye goes is kept as found,
  no longer widened to most of the photo's width, and the photo is framed on the people, so they fill the
  window's width and the empty part of the room at the side is cut (feedback #130: the owner zoomed in from 43%
  to 62%; the app now frames it at 66%).
- **0.1, Dec. 17, 2026 (reframing: zoom out past the screen, move the photo anywhere)**: Reframing a photo from a
  feedback note, on the phone and the iPad, two fingers zoom out past the whole photo on the screen, until the
  whole photo fits in the open space (above the card or the caption; left of the deck on the iPad, or in the
  story's window there), and on down to half that size. One finger moves a photo smaller than the screen anywhere
  on it, sideways too, stopping at the screen's edges (on the iPad, under the deck too); a photo longer than the
  screen still covers it that way. The blurred copy fills the rest of the screen.
- **0.1, Dec. 16, 2026 (the iPad: the details card flows away as the story changes; today's weather on the edition)**: On the
  iPad in landscape, changing stories from the details card (a pull past its end or top, a tap on a card behind
  it, or reading on past the story's end), the details card no longer folds: it flows up off the screen (down,
  for the story before) as the story on the right slides away, and after a moment the next story's details card
  unfolds in its place and stays flat. Going back to the edition, the details card flies back into the deck
  flat, its details turning into the edition card as it shrinks; it folds and unfolds only on its way out of the
  deck. With Reduce Motion on, nothing folds. The edition screen has a weather card on the left, at the foot of
  where the details card goes: Anchorage's forecast from the National Weather Service for now (the temperature,
  what it'll be like, the chance of rain or snow, the wind) and the two periods after it, then sunrise, sunset and
  the day's length against yesterday's. The details card covers it as a story opens, and it shows again as the
  card flies back. The last forecast is kept, for a launch offline.
- **0.1, Dec. 16, 2026 (the iPad: stories open on the lead photo, photos full screen, swipe back; Save and Clip at a story's end; feedback through a relay)**: On the
  iPad in landscape, a story opens with its card low, only its section and subhead showing at the bottom of the
  screen, the lead photo filling the screen above it; scrolled, the card rises over the photo (feedback #123). A
  tap on the photo there opens it in gallery mode. The first card takes paragraphs until it covers the screen,
  with no empty space at its bottom (feedback #116, #118, #122). Behind a story, its photos cover the whole screen, as on the phone,
  each one's subject in the middle of the window where its break comes, not in a rounded window over a blurred
  copy (feedback #120; this replaces the Dec. 15 zoom in the window); the photo moves there from its place
  behind the edition as the story opens, and back as it closes, and captions sit on the phone's dark glass. A
  swipe sideways anywhere in a story, either way, or two fingers sideways on a trackpad, goes back to the
  edition, the details card folding back into the deck (feedback #121); over a video playing in the window the
  swipe is the video's. A feedback note in a story names that story and its photo again, and its Reframe button
  shows the photo as the story frames it, with the story's cards and caption over it: after changing stories,
  the story sliding away had taken the note back, then cleared it (feedback #117). On the phone, photo framing:
  faces cut by the photo's sides or low in the foreground no longer make a crowd, so a scene with one sharp face
  and two people standing with them is framed on them (feedback #126), and with one person in focus, people
  whose faces aren't found (turned away) beside them aren't kept whole, unless the caption names more people
  than there are faces (feedback #127). On the phone and the iPad, a story's last card ends with Save for later
  and Clip again, as round icons without words, for a reader who wants to keep it after reading it. Feedback
  notes now go through a relay on the Editions server, which holds the GitHub key; the app no longer carries it
  (before other testers join). Until the relay's key is set, notes wait on the phone and go once it is.
- **0.1, Dec. 16, 2026 (the tutorial again; the iPad's gallery closes on the first tap after a zoom)**: Your editions (tap the edition's name) has Show the tutorial
  again at the bottom, for a reader who skipped or missed it: the sheet closes and the tour starts over from
  the welcome on the edition, and its tips come again. On the iPhone, and on the iPad in portrait or Split
  View; the iPad's landscape layout has no tour. Also on the iPad: in gallery mode, the first tap after
  zooming with two fingers closes it (in build 256 it took a second tap).
- **0.1, Dec. 15, 2026 (the iPad: the subhead starts the story, gallery mode, a fold between stories)**: On the
  iPad in landscape, the details card on the left shows the headline on its own, and the story card on the
  right starts with the subhead, in bold, short of the headline's size (feedback #112). A tap on a photo's break
  in a story opens gallery mode: the photo whole on black with its caption, two fingers (or a trackpad's pinch)
  to zoom it up to five times, one finger (or two on a trackpad) to move it, and a tap, the X or Escape to go
  back (feedback #113). Changing stories from the details card, or reading on past a story's end, the details
  card folds up (down, for the story before) and the next one unfolds in its place (feedback #114); with Reduce
  Motion on, it doesn't fold.
- **0.1, Dec. 15, 2026 (story sections and tags)**: The phone learns the sections each story is published
  to on adn.com, and the editors' tags (running events and series), from ADN's content API through the story
  service, for the stories in its feed as they come. A story filed under plain Alaska news or a place, which
  used to count as Alaska news, now takes its topic from its other sections (education, politics, sports…),
  so ratings and editions match it to readers better; one with no place in its address can take its place
  from them. A feedback note lists the story's sections and tags. The story service that sends them went live
  on the Editions project the same day (its version 4).
- **0.1, Dec. 15, 2026 (the iPad: photos zoomed in the story's window, scenery that covers)**: On the iPad in
  landscape, a photo in the story's window is zoomed in toward its subject, about 1.4 times for a person or a
  scene, as the owner reframed them there, not shown whole across the window. It zooms in less rather than cut
  a face at the sides or lose a head above the window, and no more than 1.6 times. The end card's scenery
  covers the screen left of the deck, not shown small over the blurred copy: its framing from the art bank was
  set for the phone, zoomed out to show more of a wide scene there. A photo reframed in a feedback note shows
  as it was reframed on that device even if it came with a framing of its own, as the scenery does.
- **0.1, Dec. 15, 2026 (the iPad: the card folds as it flies, reframing on the edition)**: On the iPad in
  landscape, the card tapped (or swiped left) folds as it flies to the left, the way The Rabbit Hole folds on
  the phone: its bottom half folds up and its right half over, and halfway there it unfolds as the story's
  details card, landing flat. Going back to the edition, it folds and unfolds the same way into the deck. With
  Reduce Motion on it doesn't fold. A feedback note on the iPad's edition can reframe the photo behind it
  again: after a story with several photos, the note had looked for the wrong photo, and for a story with
  fewer it found none, so there was no Reframe button. A photo framed smaller than the screen (its subject
  too wide to cover it) sits in the middle top to bottom, with the blurred copy alike above and below, not low
  on the screen.
- **0.1, Dec. 14, 2026 (the iPad: on into the next story, trackpad and keys)**: On the iPad in landscape,
  scrolling on past a story's end goes right into the next story: the story slides up and away as the next
  comes up from below, and the details card on the left turns to it. (It used to fade out and land on the
  edition.) After the edition's last story it ends on the edition, at the end card. A swipe on the details card
  slides the same way, down for the story before. With a trackpad, two fingers swiped up or down on the
  edition move the deck as a finger does, and swiped left open the card in front; in a story they scroll it as
  before. With a keyboard, on the edition the down and up arrows go to the next story and the one before, and
  the left arrow (or Return) opens the one in front; in a story the down and up arrows scroll it, the down
  arrow at the end goes on into the next story, and the right arrow (or Escape) goes back to the edition.
  Holding ⌘ lists them. In portrait, where the iPad uses the phone's layout, they don't work yet.
- **0.1, Dec. 14, 2026 (the iPad: smaller cards)**: On the iPad in landscape, the edition's cards are 40% smaller,
  and the deck shows two cards above the one in front and two below, the further ones smaller and fainter.
  A tap on any of them goes to it. The photo behind has more open space on the left for its subject. The
  cards behind the story's details card stay as they were.
- **0.1, Dec. 14, 2026 (feedback without a name)**: A feedback note saves without a name: Save comes on as soon
  as there's a note or a reframed photo. The name is optional, and each device's notes are told apart by
  its own ID.
- **0.1, Dec. 14, 2026 (the iPad: swipe the details card)**: On the iPad in landscape, with a story open, the
  edition cards of the stories before and after it stand behind its details card on the left, one peeking out
  above it and one below, as in the deck. Pull the details card down past its top, or up past its end, and let
  go (a quick swipe does it too): the story before or after opens, its card rising into place and growing into
  its details while the story on the right fades into it. While pulling, the story that letting go opens shows
  in the space the pull opens. A tap on the card peeking out above or below does the same. Back to the edition,
  the deck is at the story you were reading.
  A story's video, on the iPad, plays in its photo's place: the photo in its window has a play symbol over it
  with the video's length, and a tap plays the video right there, inside the photo's frame, with the system's
  controls (and its button to go full screen). The rest of the screen stays as it is. It pauses when the cards
  are scrolled over it, stops when the story closes, and the photo comes back when it ends. The Watch the video
  button is gone from the details card (a second video, if a story has one, keeps its button there). On the
  phone, videos still open from their button.
- **0.1, Dec. 14, 2026 (framing notes, cards with more to read)**: A story card with no subhead whose first
  sentence is only a few words (a scoreboard's day) shows more of the story's opening, a paragraph to a line.
  Photo framing, from the owner's reframings: people standing together for a picture, however many, are framed
  on the group, not zoomed out for the scene around them; something big that stands out, such as a building,
  is shown across the screen, up to most of the photo's width, centered on it; and an object that runs off the
  photo's edge isn't the focus when another, wholly inside the photo, stands out too.
- **0.1, Dec. 14, 2026 (the iPad: subjects on the left, reframing)**: On the iPad in landscape, each photo
  behind the edition is framed for the open space left of the deck: it covers the screen from the left edge to
  the cards, with what it's about in the middle of that space, and under the cards a blurred copy fills in
  where the photo ends. A map or chart is whole in that space. Reframing a photo from a feedback note on the
  iPad shows the iPad's layout: on the edition, the deck of cards down the right side; in a story, the photo in
  its window with the caption under it and the story's details on the left. Feedback notes from the iPad say
  how the iPad framed the photo, and which story was open. The iPad's story details call the stories to read
  next The Rabbit Hole, as on the phone, not adn.com's "Keep reading". The feedback sheet says "Add your name
  to save the note" when Save is off for want of a name.
- **0.1, Dec. 13, 2026 (the iPad, a second build)**: On the iPad, the story's text no longer has a gray halo
  around each line (the card's shadow is on the card alone), and the edition's cards no longer show faintly at
  the top of the screen while a story is open. The first story card reaches past the bottom of the screen.
- **0.1, Dec. 13, 2026 (the iPad)**: The app runs on iPad too, the same app as on the phone. In landscape it
  has its own layout: the story's photo fills the screen and the cards stand in a deck down the right side.
  Drag the deck up or down, or tap the card above or below, to move through the edition. Tap the card in front,
  or swipe it left, to read: it flies to the left and grows into the story's details (section, headline,
  byline, when it was published, reading time, Save for later and Clip, the author, Down the Rabbit Hole) while
  the story card rises on the right, and the photo comes into a window behind it. Scrolling, each photo shows in
  its break, its caption held just under the window until the next card covers it. Pull down at the top, or tap
  outside the cards, to go back; scroll on past the end, or tap the card there, for the next story. Stories
  from Down the Rabbit Hole open in place. In portrait and in Split View, the phone's layout, larger. The tour
  doesn't show in the iPad's landscape layout.
- **0.1, Dec. 13, 2026 (the first-run tour)**: A short tour the first time the app opens: what Editions is, how
  stories are picked, swiping, opening a story, and where to change the editions, with a spotlight on each and
  Skip tour on every card. A new reader starts it on onboarding's first card, with a step on rating; a tester
  who's been through onboarding gets it on their edition. Then three tips, once each: Save and Clip, photos, and
  the way back from The Rabbit Hole. What's in the spotlight can be used: rating, swiping or opening the card,
  tapping the edition's name, tapping a photo.
- **0.1, Dec. 13, 2026 (no story counts)**: Your editions says when the editions come, without how many stories
  each has.
- **0.1, Dec. 12, 2026 (stories don't keep coming back, videos)**: An edition has no stories more than three
  days old while there's anything newer to fill it (the homepage keeps features from weeks before at the
  bottom of its list), and More of Today never has them. adn.com's latest stories follow the homepage's, so
  there are more new stories to draw from. A story you swiped past on the edition, or opened, doesn't come
  back in a later edition; one of the homepage's top three can lead one more edition first. A letter to the
  editor says Letter. Contributors' taglines move from the end of an op-ed into "About the authors", one each
  when the tagline names several; the rule between two people in that card no longer runs through a name. On
  the end cards, the Saved Edition and Clippings Edition buttons have their symbols, and the line about the
  next edition and the weather is centered between the surprise and More. A story with a video has a "Watch
  the video" button under its byline that opens the player over the app. Photo framing: a photo isn't taken
  for a poster or a map because of patches that look like type but have nothing in them to read, and one with
  something that stands out isn't filled to the screen as a texture; when a caption names more people than
  there are faces, what stands out around the face is kept on the screen; and in a story, a photo smaller than
  the space above the caption is more nearly centered in it.

- **0.1, Dec. 11, 2026 (Save for later and Clip across from the byline)**: Save for later and Clip are back
  on the right of the story's heading, one over the other, across from the byline, date and reading time.

- **0.1, Dec. 10, 2026 (down The Rabbit Hole and back, linked stories in the app)**: The Rabbit Hole looks
  through the section feeds of the homepage's subsections too (about four weeks of stories): stories on the
  same subject from recent weeks, and the reporter's links open in the app when the phone has them.
  Onboarding fills kinds of story the homepage lacks from the section feeds. A story opened from The Rabbit
  Hole shows as its edition card first and then opens, as a tapped card does. A story down The Rabbit Hole
  says so in a small card above it and again under the author's card, with "Back to your Late Edition",
  which lands on the next story after the one the reader went down from; reading on past its end lands
  there too. While the reader is in a story, the phone fetches the older adn.com stories it links to from the
  story service, so those links open in the app too, in its own format. Other pages open in a browser inside
  the app instead of Safari.

- **0.1, Dec. 10, 2026 (the end card surprise, Save for later)**: the story's Save pill says "Save for later" ("Saved for later" once saved), with Save for later and Clip
  on their own row under the byline, date and reading time. Under onboarding, the edition's side cards are
  hidden from VoiceOver. The end card has a surprise under "You're caught up.", different each edition: words
  read today, days in a row, the parts of Alaska read about, a reporter to meet, today's postcard to send a
  friend, "How was today's edition?", stories saved for later, or Anchorage's daylight; and under it, when the
  next edition comes and the weather. The postcard names the app without a link until launch. The phone
  records what each end card showed and what the reader did with it (the end card report).

- **0.1, Dec. 10, 2026 (scenery behind the end card)**: the end of the edition has a photo behind it: Alaska
  scenery, a different one each day. A morning or midday shot ends the Early Edition, an afternoon or evening
  one the Late. The photos come from the art bank in the Editions database, so they show once they're loaded
  there, and the list can change without a new build.

- **0.1, Dec. 10, 2026 (the answers' order)**: the answers to "How interesting is this?" go Not really,
  Somewhat, Very, left to right (thumbs down on the left, thumbs up on the right), in onboarding and at the
  end of stories.

- **0.1, Dec. 10, 2026 (notes on builds 170–176)**: from notes #73–#80. A head that reaches the top of the
  photo is no longer cut off at the top of the screen. A story read to its end isn't put in a later edition
  again (even if it wasn't long enough on screen to count as read). When a new edition is due and the phone
  is still loading the latest stories, it waits for them (up to 8 seconds) instead of showing an edition
  made from the last ones it had and swapping it a moment later; an edition you've started is never swapped.
  When The Rabbit Hole has nothing more on a story's subject, it shows the latest in the story's own
  subsection, and says so: "Nothing more on this today. The latest in Crime & courts".

- **0.1, Dec. 10, 2026 (onboarding)**: a new reader's first launch: 8 recent stories, one of each kind, as
  their cards over their photos, "How interesting is this?", answered Very, Somewhat or Not really (Back to
  change one, Skip to go on), then Your editions, then the first edition, ranked by the answers. Phones that
  have the app already get it once too. For two weeks after, some stories end with the same question.
  Your editions has "Rate stories again".

- **0.1, Dec. 10, 2026 (tap to close gallery mode)**: in gallery mode, a tap on the photo closes it, as the X
  does; a move or a pinch still moves or zooms the photo.

- **0.1, Dec. 10, 2026 (framing trend)**: the phone records each photo it shows (once per photo and place
  each time the app starts), so framings fixed in feedback notes can be counted per photo seen, build by
  build, to see the automatic framing improve.

- **0.1, Dec. 8, 2026 (end of a story and of the edition)**: one swipe on from where The Rabbit Hole lands
  fades to black and lands on the edition's next story (it took two or three). The caught-up card says only
  "You're caught up." with a "More" button, and no end card says "End of this edition". Saved and Clippings
  keep their photos and authors' headshots on the phone, to read offline.

- **0.1, Dec. 8, 2026 (notes on builds 156–170)**: from notes #51–#70. Framing reads the caption: everyone it
  names is kept on the screen, the photo zoomed out for them if need be; "from left" makes the first person
  named the one on the left, and someone the caption puts at one end isn't taken for its subject. Keeping a
  body whole never pushes the main person's face off the screen, and no face is cut by the card. People in a
  scene are shown with it; a bystander at its side isn't kept whole. A chart's axis labels make it a chart,
  shown whole. A photo that hasn't been looked at yet when it comes on screen is looked at first. The story's
  heading says when it was published, under the byline. A newspaper's editorial board gets its author card.
  The Rabbit Hole comes up as the author card's bottom reaches the middle of the screen, and stops there only
  for the moment it takes to land: the next swipe scrolls on at once. A swipe across the edition that starts a
  little upward moves to the next story; it no longer opens the story.

- **0.1, Dec. 8, 2026 (published time on the cards)**: each story card says when the story was published, as
  adn.com does: "Published 3 hours ago", or the date for a story more than a day old ("Published Dec. 6").
- **0.1, Dec. 7, 2026 (Early and Late editions, with reminders)**: the app has your Early Edition (7 a.m.)
  and Late Edition (5 p.m.), 8 stories each, in place of one edition made each time it opened. An edition stays
  until the next one's time; coming back to it shows the stories you haven't read. Tap the edition's name at the
  top of the screen for **Your editions**: two a day or one (a Daily Edition of 16), the time of each, and a
  reminder when each is ready. It opens once by itself the first time, and the phone asks to allow
  notifications when you tap Done. A tap on a reminder opens the new edition; the end card says when the next
  one comes.
- **0.1, Dec. 6, 2026 (reframe a photo in a feedback note)**: the feedback sheet has Reframe the photo. It
  opens the photo full screen, framed as the app shows it, with the story's card (or, in a story, the caption)
  where it covers the photo. One finger moves the photo, two zoom it; Reset goes back to the app's framing; Done
  goes back to the note, which can then be saved without a word. The note carries a before-and-after picture
  and both framings, and the phone shows that photo your way from then on.
- **0.1, Dec. 6, 2026 (framing learned from the art bank)**: the framing follows what the owner's own
  framings of the art bank showed. A photo fills the screen only when what it's about fits in the space above
  the card with room around it; otherwise it's zoomed out (to at most 85% of the full-screen size) so more of
  the photo shows, with the subject whole and above the card, never under it. What it's about takes at most 80%
  of that space, leaving some setting around it. In a story, at a photo's break, the photo moves down so what
  it's about is in the middle of the open space above the caption.
- **0.1, Dec. 6, 2026 (reading data to our own CDP)**: the app records what the reader does and sends it,
  in batches, to the Editions database: each edition with why each story is in it, cards seen, stories opened
  and left (with how much was read), stories counted as read, Save, Clip, More taps, reaching the end, and
  opening and leaving the app. The phone signs in as a guest the first time (no account); the sign-in stays
  when the app is deleted. Without a connection it keeps everything until it can send. Feedback notes now say
  why the story is in the edition. Nothing changes on screen.
- **0.1, Dec. 6, 2026 (reading depth; the top three first)**: a story counts as read only when two-thirds
  of its text has been on screen long enough to read (at most 900 words a minute). A fast fling down to The
  Rabbit Hole no longer counts it as read, or takes it out of the Saved Edition. A feedback note says how far
  into the story you got and how much you read. Each edition starts with the homepage's top three stories you
  haven't read, ahead of saved stories. Stories you've read aren't put in an edition again; the edition fills
  from further down the homepage.
- **0.1, Dec. 6, 2026 (notes on build 153)**: from notes #37–#50. A story the homepage feed gives no photo
  takes its lead art from its page on adn.com (a file photo too); one with no photo either way stays out of
  the editions and can still be opened from The Rabbit Hole. A card with no subhead shows the story's first
  sentence. Framing: room above the main person's head; a dog beside its person is kept whole with them, and a
  person with animals is centered on all of them; a blurred figure in the background no longer pulls the
  framing away from what else stands out; a person showing something is centered so more of it shows; a dog by
  a sign isn't taken for a map. Gallery mode opens with a pinch wherever a photo has room on the screen; a tap
  zooms a wide photo out to the screen's width; the caption stays at the bottom while the photo moves. The
  Rabbit Hole comes up sooner after the author card, and the paperclip is labelled "Clip". Note #49's framing
  is kept as a test.
- **0.1, Dec. 6, 2026 (side cards from the start of a swipe)**: swiping sideways in a story, the cards
  either side of the incoming one are at the screen's edges as soon as the swipe starts, with the incoming
  card. Before, they only came once the story had faded away over the edition.
- **0.1, Dec. 6, 2026 (no blink after a swipe)**: swiping from a story to the next one, the story fades
  away over the edition as one picture. Before, each of its parts faded on its own, so halfway the incoming
  card greyed and the last story's photo showed through the new one for a moment.
- **0.1, Dec. 6, 2026 (notes on build 144)**: from notes #31–#35. Reading on no longer lands and pauses at
  each photo: the story keeps scrolling, momentum and all, while the photo's caption holds near the bottom of
  the screen; a tap on the photo, or a pinch while the caption holds, still opens gallery mode. A swipe to the
  next or previous story can start while the last one is still moving, so you can swipe through the edition
  without waiting. A group of small portraits arranged in level rows (a plaque, a wall of photos, people
  posed in rows) is shown whole. Links in The Rabbit Hole to older adn.com stories, whose addresses put the
  date after the headline, are titled from the address again, or from the link's own words. Note #30's
  framing is kept as a test.
- **0.1, Dec. 6, 2026 (notes on build 140)**: from notes #24, #28 and #29. Maps, charts, diagrams and grids
  shown whole are on black, with no blurred copy around them and their edges as they are. Big lettering isn't
  cut in the middle of a word by the screen's sides: each line is all on the screen or all off it, and if it
  can't be, the photo is shown smaller so all of it can be read; the phone now also reads lettering with
  Vision's text reader, which finds display type the text finder can miss. On the edition, a photo shown from
  above the window to below the card is placed so what it's about is above the card, and it moves to its
  place in the story as the story opens. Photos analyzed by earlier builds are analyzed again.
- **0.1, Dec. 6, 2026 (writers' bios)**: the author card at a story's end shows a staff writer's bio and
  headshot (in a circle beside the name) and links to their author page. The feeds have only the names, so the
  phone reads the story's page on adn.com the first time it sees a writer, keeps what it finds, and checks
  each writer again after a month (a new writer shows from their first story). Contributors keep the feed's
  tagline; wire stories keep their news organization.
- **0.1, Dec. 6, 2026 (cropping)**: from notes #9 and #11. A grid of portraits shows only the main
  person's own picture on the edition, cut from the grid and larger; as the story's first card comes up over
  it, it fades to the whole grid, which is there by the photo's break (and in gallery mode). Plain bars that
  are part of a photo's file (white or black, on both sides, or top and bottom) are left out: the picture
  inside them is framed as the photo. Photos analyzed by earlier builds are analyzed again. From notes #19–#22:
  an image credited to iStock (or Shutterstock, Adobe Stock) gets no photo break, whatever is in it; a person
  whose face is badly blurred (behind glass, in motion) isn't kept whole, so the framing goes where the eye
  goes; and when the screen's side would cut a head, showing it is preferred to pushing it off.
- **0.1, Dec. 6, 2026 (the homepage's stories)**: the editions now come from adn.com's homepage, in the
  editors' order: the morning edition is the homepage's first 8 stories with a photo (the lead story first),
  and More of Today is the rest of the homepage. If the homepage feed doesn't answer, the app reads adn.com's
  latest stories, Anchorage first, as before. The edition's end says which feed it came from.
- **0.1, Dec. 5, 2026 (more framing rules)**: from the notes on build 137. Headshots put together in a grid
  are shown whole, and the screen's sides never cut a head in half. With no one in focus, a caption that
  places its subject ("…, right, spoke to…") frames on that person. In a story, a small photo (a map shown
  whole, a photo made smaller to keep people whole) is centered on the screen at its break. Book covers and
  posters (large type) are shown whole. A stock image with nothing in it (an abstract) gets no photo break.
- **0.1, Dec. 5, 2026 (pinch into gallery mode)**: where a photo's caption lands and sticks, pinch the
  photo: gallery mode opens and the photo zooms with your fingers, no tap needed. Scrolled past, tap the
  photo to open it. In gallery mode a pinch only zooms (it no longer also moves the photo).
- **0.1, Dec. 5, 2026 (framing rules, fuller cards)**: from the first feedback notes. Edition cards: the
  headline and summary are as big as they can be with all of both showing (up to 1.4 times adn.com's size).
  Gallery mode: pinch out to see the whole photo, and move it as far as its edges. Framing: the phone now
  also finds people's whole bodies, cats and dogs, the objects that stand out, and text. People and animals
  aren't cut in half by the screen's sides (the photo is shown smaller if it must be); maps and diagrams
  are shown whole; with no people, an object that stands out (a vehicle, a boat) is the focus; scenes are
  centered where the eye goes. Photos analyzed by the last build are analyzed again.
- **0.1, Dec. 5, 2026 (feedback sent, photos analyzed)**: the Feedback button asks for your name the first
  time, and each note records who, when (your clock and time zone), the app, the iPhone and iOS. With the
  upload key set (docs/FEEDBACK.md), notes go straight to the private feedback repo; otherwise they stay on
  the phone to share. Photos from adn.com are analyzed on the phone as they download: faces (and which are in
  focus), where the eye goes, the caption's "left" or "right" for who a photo is about. The first photos of
  an edition are analyzed before it shows. Feedback notes carry the analysis's reasons and the framing's.
- **0.1, Dec. 5, 2026 (cards, gallery, feedback)**: from the notes on build 129. The masthead's "Editions"
  no longer wraps a letter to a line. Edition cards are bigger (30% wider, 20% taller) and cleaner: no
  section, reading time or Read button; the headline and summary fill the card around Save and Clip, two
  small icons in the top-right corner. Side cards are 70% of the middle one, mostly behind it. In a story
  the top darkening is over the photo, behind the cards, and photos that don't fill the screen fade out at
  their top and bottom. Reading on, the page lands where each photo's caption stops and pauses a second:
  pinch, or tap the photo, for gallery mode (zoom and move it; the X brings the text back). A feedback
  button in the bottom-right corner takes a screenshot and a note; "Send them" shares the notes.
- **0.1, Dec. 5, 2026 (motion, fix)**: a story now and then opened a fraction of a point short of its first
  card, which left the heading's Save and Clip under a copy of the card that couldn't be tapped (scrolling
  a little cleared it). It now opens exactly at the card. Pulling a story down past its top goes back to
  the edition only once you've scrolled it yourself.
- **0.1, Dec. 5, 2026 (motion)**: the mockup's motion, played under the finger. On the edition the card
  in the middle is the mockup's 244 by 300, with the stories either side waiting small at the screen's
  edges, lower down; dragging sideways moves them all along the arc while the next story's photo fades
  in; let go past 30% of the screen (or flick) and it carries on, less and it springs back. Tap a side card
  to move to it. Photos drift slowly and the edition moves to a story's next photo every 8 seconds. The
  masthead shows where you are ("3 of 8") and links to the Saved and Clippings editions; a line of
  segments along the bottom shows the edition (saved stories gold). Swipe up on the card (or tap it, or
  Read) and it stretches open into the story under your finger, as the masthead blurs away; pull the story
  down past its top and it folds back into its card. Swipe sideways in a story for the next or previous
  one: its card arcs in and you land on the edition at it. The Rabbit Hole comes up folded and opens, the
  page rests a second with it in the middle of the screen, and reading on folds it away, fades to black
  and lands on the edition's next story. Each of these gestures has a test that runs on every build in the
  simulator: swiping and tapping side cards on the edition, swiping up to open and pulling down to close,
  swiping sideways in a story, reading on past The Rabbit Hole, and the edition's end.
- **0.1, Dec. 5, 2026**: the look of the mockup, in adn.com's type. Every kind of text uses adn.com's
  fonts and sizes as its story pages set them: PT Serif for section labels, headlines, subheads, captions,
  author bios and lists; Lato for story text, bylines and dates (both under the SIL Open Font License,
  bundled with the app). The masthead is adn.com's logo. The edition card is the mockup's: summary in two
  lines, a rule, reading time and photos, then Save, Clip (a paperclip) and Read, 40 points above the
  bottom of the screen; saved turns gold and clipped blue. Anchorage stories come first, then the rest of
  Alaska, then national and wire stories, opinion last. A story opens on one card, heading and opening
  paragraphs together, with Save and Clip pills between rules; captions sit on dark glass in the photo
  gaps, rise with the text, stop near the bottom and fade as the next card comes over them. The top of the
  screen darkens in a story so text doesn't run under the clock.
- **0.1, Dec. 4, 2026**: More of today (and the Saved and Clippings editions) open on their first story;
  in the build before, they could open on their end card.
- **0.1, Dec. 4, 2026**: real stories. The app reads adn.com's public feed when it opens: the Morning
  Edition is the newest 8 stories with a photo, More of today the rest, with their text, links, bold and
  italics, subheads, photos, captions and credits. Photos are framed on their middle for now (finding
  faces and subjects on the phone comes next). Each photo shows again, whole, in its gap in the story.
  Saved and clipped stories stay on the phone after they leave the feed. Without a connection the app
  shows the last feed it fetched (or the demo stories); the note at the edition's end says which. Coming
  back after an hour fetches a new edition.
- **0.1, Dec. 4, 2026**: the story card on the edition is 300 points tall at the bottom of the screen again
  (in the first build it stretched up the whole screen, over the photo and under the masthead).
- **0.1, Dec. 4, 2026**: first build. The edition, its end, and stories on made-up demo stories with drawn
  stand-ins for photos (a dashed box marks each photo's region of interest, a dot its subject). Try:
  swiping between stories, Save and Clip, opening a story (tap its card), reading to The Rabbit
  Hole, pulling down at a story's top to go back, and More of today at the edition's end.
