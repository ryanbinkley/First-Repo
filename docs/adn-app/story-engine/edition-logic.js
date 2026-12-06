var EDITIONS = __DATA__;
var W = 390, H = 844, SPACING = 264, CARD_W = 244, DUR = 460, ROTATE_MS = 8000, DRIFT_MS = 9000, A_MAX = 174, B_MAX = 177;
// Folded notes wait at the screen edges at this size; a full swipe or tap plays over SLOW_MS.
// Side cards on the edition: a third larger than the folded squares and small cards of rounds 5–20 (owner,
// round 21: 0.56 and 0.38 before), still EDGE from the screen's edge.
var ARC_DROP = 58, FOLD_SCALE = 0.728, PLAIN_SCALE = 0.494, EDGE = 8, SLOW_MS = 1700, FAST_MS = 1000;
var SIDE = W - EDGE - (CARD_W / 4) * FOLD_SCALE - W / 2, PLAIN_SIDE = W - EDGE - (CARD_W / 2) * PLAIN_SCALE - W / 2;
// Story mode: the open story is a column of white cards over its photos, S_SIDE in from each edge.
var S_TOP = 56, S_SIDE = 14, S_W = W - 2 * S_SIDE;
// Each photo gets a gap where it shows on its own. Its caption, in a card as wide as the story cards,
// follows the card above up the screen and freezes right under the photo, which has zoomed out to show all
// of it (round 27; GAP_A and CAP_BOTTOM are where it went before). The next card starts coming up from the bottom when the card above has NEXT_AT
// pixels left on screen (the owner's mark, round 13), and slides over the caption as it fades. To let it
// slide over rather than push the frozen (sticky) caption up, the next card overlaps the end of the
// photo's gap by OVER pixels.
var CAP_Y = 548, CAP_BOTTOM = 110, CAP_W = S_W, GAP_A = 480, NEXT_AT = 80, OVER = 260;
// The author card sits 16 px below the story. The Rabbit Hole is a little bonus at the end (round 29): it comes up
// from the bottom of the screen, folded, as the bottom of the author card (the story's last card) reaches three
// quarters of the way up the screen. END_GAP is the space between them, where the story's last photo shows.
var END_GAP = Math.round(H * 3 / 4);
// From the bottom of one card to the top of the next: the whole screen less NEXT_AT.
var GAP_TOTAL = H - NEXT_AT;
// Photos in story view (the owner, rounds 26 and 27). The edition and the start of a story are unchanged. As a
// photo's gap comes up, the photo zooms out with the scroll until the whole of it shows on black; cropping can
// cut people out, and here the reader sees everything. The zoom starts as the card above's bottom reaches the
// middle of the screen and takes Z_D pixels of scrolling, finishing HOLD / 2 before the middle of the gap (where
// the card above has GAP_MID pixels left on screen). From then on the photo stays whole ("too much zooming",
// round 27): the next card slides up over it, and only scrolling back up past the gap zooms it back in. The
// whole photo is centered with its caption CAP_GAP under it; the caption, rising with the card above, gets
// there just as the photo is whole. A reader who stops within CATCH of the middle of the gap is eased there;
// tapping the photo once it's TAP_AT of the way out opens the viewer.
var HOLD = 200, Z_D = 280, CATCH = HOLD / 2 + 40, GAP_MID = NEXT_AT / 2, WHOLE_PAD = 16, TAP_AT = 0.9, CAP_GAP = 10;
// The viewer: the photo alone on black, as large as fits above its caption, which stays pinned to the bottom of
// the screen on a dark band. It grows out of the photo's place in the story while everything else melts away
// over VIEW_MS. Pinching (two fingers, a trackpad pinch, or a double tap) zooms up to ZOOM_MAX, and a zoomed
// photo pans with a drag. The X, top right, shrinks it back into the story.
var ZOOM_MAX = 4, VIEW_MS = 320, VIEW_TOP = 64;
// Leaving a story (rounds 14, 16, 18 and 30): reading on, the page stops as The Rabbit Hole reaches the middle of
// the screen and rests there for END_REST ms, then scrolls on (the owner, round 30: "pause for a second before
// scrolling on"). Until round 29 it held for PAUSE pixels of scrolling instead, its bottom 90 px above the bottom
// of the screen; PAUSE is 0 now. rhStop is its top while it rests: centered, or S_TOP if it's taller than that.
// Then it scrolls on up and the photo fades to black over OUT_D pixels of scrolling. After BLACK_D more, as
// The Rabbit Hole leaves the top of the screen, the reader is back on the edition, at the next story (or
// the end of the edition), fading in from black (the owner's rule, round 18). From there, swipe for other
// stories or keep scrolling to open it.
var PAUSE = 0, OUT_D = 300, BLACK_D = 160, END_REST = 1000;
function rhStop(h) { return Math.max(S_TOP, Math.round((H - h) / 2)); }
// Above each story's first card is the lead: room to scroll up as long as the opening (tl().open). Scrolling
// up into it folds the story back into its card, following the scroll; at the top the reader is on the
// edition. That is the way back from a story (round 18; the close button is gone). Let go part way and the
// story settles open or closed.
// Editions (round 16): each starts with the reader's saved stories (any not opened yet), then new stories
// recommended for them, EDITION_SIZE in all. The mockup recommends today's stories in order (EDITIONS[1]);
// onboarding will drive this. The owner will move the size up or down with engagement.
var EDITION_SIZE = 8;
// Folded notes: the creases of an open card, and the fainter ones of the version that stays open (round 16).
var CREASE = 0.09, CREASE_FAINT = 0.035;
// Sideways swipes in a story move to the next or previous story, at any point in it (round 17; in round 14,
// only once its text had ended). Letting go past SWIPE_AT of the screen's width, or flicking, finishes it.
// The other story comes in as its edition card, from SW_REACH steps out, arcing in and growing (unfolding,
// in the folded versions) like a card on the edition, over its photo as framed on the edition. Every story
// starts the same way, however the reader got there: its photo, with its edition card low on the screen,
// on the edition (rounds 17 and 18). So the swipe ends on the edition: the story layer fades away over
// HANDOFF_MS, uncovering the masthead and the other cards around the same card and photo.
var SWIPE_MS = 420, SWIPE_AT = 0.3, SW_REACH = 1.5, HANDOFF_MS = 320;
// The edition's photo is an <img> whose src changes with the story, and a browser keeps showing an <img>'s
// old picture until its new src has loaded. So the stories either side of the one being read are fetched
// and decoded ahead, and after a story the black holds until the next photo is ready (at least BLACK_MIN,
// at most LOAD_CAP; past that the edition comes up without its photo, which fades in once it arrives).
var BLACK_MIN = 60, LOAD_CAP = 1200;
// Down the rabbit hole (the owner, round 23): tapping a story in The Rabbit Hole opens it in the app, a detour
// from the edition. It starts as every story does, its photo with its card, which opens HOLE_OPEN_MS later.
// Swiping either way, reading on past its end, or scrolling back up past its headline all lead back to the
// edition at the story the reader went down from. Its own Rabbit Hole goes deeper, with the same way back.
// EDITIONS[2] holds the stories The Rabbit Hole links to.
var HOLE = EDITIONS[2] || [], HOLE_OPEN_MS = 500;
function allStories() { return EDITIONS[0].concat(EDITIONS[1], HOLE); }
function byId(id) { var A = allStories(); for (var k = 0; k < A.length; k++) if (A[k].id === id) return A[k]; return null; }
function isHoleStory(s) { return findIdx(HOLE, s.id) >= 0; }
// The Saved Edition and the Clippings Edition (the owner, round 23; renamed in round 24). Saving a story puts it in the Saved Edition and at the start
// of the next edition, once: if the reader doesn't read it there, it stays in the Saved Edition only. Reading past
// READ_AT of a story counts as reading it, and takes it out of the Saved Edition, clipped or not (round 25). The Clippings
// Edition keeps stories for good, read or not. Both are editions of their own, opened from the edition's masthead. In
// the mockup, the Clippings Edition starts with two older stories the reader kept.
var READ_AT = 2 / 3, CLIPPED_AT_START = ['suffering-in-style-expedition', 'epa-to-issue-long'];
var OFF_BTN = 'border: 1px solid #D5D5D1; background: #FFFFFF; color: #1A1A1A;', SAVE_ON = 'border: 1px solid #C9A04A; background: #FBF3E0; color: #8A5A00;',
  CLIP_ON = 'border: 1px solid #1D5A96; background: #E8EFF6; color: #1D5A96;';
var CARD_SAVE = 'flex: 1; height: 44px; border-radius: 10px; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 6px; ',
  CARD_CLIP = 'flex: 0 0 44px; width: 44px; height: 44px; padding: 0; border-radius: 10px; display: flex; align-items: center; justify-content: center; ',
  PILL_SAVE = 'flex-shrink: 0; height: 40px; padding: 0 14px; border-radius: 20px; font-family: Inter, sans-serif; font-size: 12px; font-weight: 600; display: flex; align-items: center; gap: 5px; ',
  PILL_CLIP = 'flex-shrink: 0; width: 40px; height: 40px; padding: 0; border-radius: 20px; display: flex; align-items: center; justify-content: center; ';
function placeName(kind) { return kind === 'saved' ? 'your Saved Edition' : kind === 'clips' ? 'your Clippings Edition' : 'your edition'; }
// Links in story text, and the four caption treatments (Tweak: captionStyle). The owner chose glass, in
// italic serif, with justified text so each line runs the full width of the caption card.
var LINK = '#1D5A96';
var CAP_SKINS = {
  shaded: { box: 'background: #E6E2D8; box-shadow: 0 10px 28px rgba(0,0,0,0.35);', fold: 'background: #E6E2D8; color: #26241F;',
    text: 'margin-bottom: 6px; font-size: 13px; line-height: 1.45; color: #26241F; text-align: justify; -webkit-hyphens: auto; hyphens: auto;', credit: 'font-size: 9.5px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: #6F6A5F;' },
  mat: { box: 'background: #FAFAF8; box-shadow: 0 10px 28px rgba(0,0,0,0.35), inset 0 0 0 5px #FAFAF8, inset 0 0 0 6px #C4BFB3;', fold: 'background: #FAFAF8; color: #2A2A2A;',
    text: 'margin-bottom: 6px; font-size: 13px; line-height: 1.45; color: #2A2A2A; text-align: justify; -webkit-hyphens: auto; hyphens: auto;', credit: 'font-size: 9.5px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: #7A7A7A;' },
  italic: { box: 'background: #FAFAF8; box-shadow: 0 10px 28px rgba(0,0,0,0.35);', fold: 'background: #FAFAF8; color: #2A2A2A;',
    text: 'margin-bottom: 7px; font-family: Newsreader, Georgia, serif; font-style: italic; font-size: 15.5px; line-height: 1.4; color: #2A2A2A; text-align: justify; -webkit-hyphens: auto; hyphens: auto;', credit: 'font-size: 9.5px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: #7A7A7A;' },
  glass: { box: 'background: rgba(16,16,16,0.58); -webkit-backdrop-filter: blur(16px) saturate(1.3); backdrop-filter: blur(16px) saturate(1.3); box-shadow: 0 10px 28px rgba(0,0,0,0.3), inset 0 0 0 1px rgba(255,255,255,0.14);', fold: 'background: rgba(26,26,26,0.9); color: #F3F3F1;',
    text: 'margin-bottom: 8px; font-family: Newsreader, Georgia, serif; font-style: italic; font-size: 16px; line-height: 1.42; color: #F3F3F1; text-align: justify; -webkit-hyphens: auto; hyphens: auto;', credit: 'font-size: 9.5px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: rgba(255,255,255,0.62);' }
};
// Rounded paper: story and edition cards, and the smaller caption cards.
var RADIUS = 10, CAP_RADIUS = 8;
// Opening a story stretches the card to fill the screen over OPEN_MS (or under the finger, swiping up).
var OPEN_MS = 820, CLOSE_MS = 700;
// Folded notes in a story: a card folds itself away as its end nears the top of the screen (its bottom
// edge moving from FOLD_START to FOLD_END), and captions and cards unfold as they rise UNF_R pixels.
var FOLD_START = Math.round(H * 0.5), FOLD_END = Math.round(H * 0.18), UNF_R = Math.round(H * 0.46);
// The story's layout, for framing photos: the window above the lower third of the screen. Each photo is framed
// for this and for the edition's layout, and both use whichever framing is the more zoomed in (frameOf).
var STORY_G = { cardTop: CAP_Y, cardH: 100, blurEdge: 'middle', winTop: 44 };
var PAPER = '#FAFAF8', CARD_PAD = 'padding: 24px 22px 26px;', CAP_PAD = 'padding: 14px 17px 15px;', END_PAD = 'padding: 18px 20px 6px;';
var CARD_BASE = 'position: relative; box-sizing: border-box; border-radius: ' + RADIUS + 'px; background: ' + PAPER + '; color: #141414; box-shadow: 0 18px 40px rgba(0,0,0,0.3);';
var STILL = { s: 1, x: 0, y: 0, h: 0 };
var NOF = { box: '', shadow: '', left: '', right: '', lt: [], rt: [] };
var NOCAP = { text: '', credit: '', hasText: false, show: false, wrap: '', box: '', textStyle: '', creditStyle: '', foldOn: false, F: NOF };
var NOAU = { label: '', people: [] };
function noop() {}
var NOVIEW = { on: false, layer: '', bg: '', img: '', src: '', alt: '', band: '', cap: '', hasCap: false, credit: '', hasCredit: false, x: '',
  close: noop, down: noop, move: noop, up: noop, wheel: noop };
var MARKS = { isSaved: false, notSaved: true, isClipped: false, notClipped: true, saveLabel: '', clipLabel: '', saveBtn: '', clipBtn: '' };
var NOHEAD = Object.assign({ kicker: '', title: '', dek: '', hasDek: false, byline: '', meta: '', save: noop, clip: noop }, MARKS);
var NOFIRST = { head: true, paras: [], author: false, au: NOAU };
var NOEND = { wrap: '', flat: '', foldOn: false, F: NOF };
var NOCS = Object.assign({ full: false, box: '', cards: [], endGap: '', endwrap: '', end: NOEND, pause: '', rel: { head: '', sub: '', items: [] }, after: '' }, NOHEAD);
var NOINC = { on: false, photoWrap: '', fill: false, fillStyle: '', style: '', src: '' };
var NOWIN = Object.assign({ on: false, first: NOFIRST, win: '', winStory: '', winEd: '', ed: Object.assign({ kicker: '', title: '', dek: '', showDek: false, meta: '' }, MARKS) }, NOHEAD);
var NOSV = { on: false, layer: '', bg: '', bgs: [], inc: NOINC, ecards: [], w: NOWIN, scroll: '', scrollRef: null, content: '', onScroll: noop, chain: [] };
function easeOut(k) { return 1 - Math.pow(1 - k, 3); }
function ease(k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
function findIdx(list, id) { for (var k = 0; k < list.length; k++) if (list[k].id === id) return k; return -1; }
// Automatic framing. Each photo carries a region of interest (people, or the salient part of a scene)
// found by the analysis step. The photo is scaled and placed so that region sits in the open window
// between the masthead and the story card. If filling the whole screen would crop the region, the photo
// is shown larger than the window but not full-screen, over a blurred, darkened copy of itself.
var WIN_TOP = 84, FIT = 0.8, BAND = 0.85;
function frameFor(im, G) {
  var cardTop = G.cardTop;
  var w = im.w || 1600, h = im.h || 1067, r = im.roi || [0.15, 0.15, 0.85, 0.85];
  var wy0 = G.winTop || WIN_TOP, wy1 = cardTop - 14, winH = wy1 - wy0;
  // Where the sharp photo gives way to the blur: the top of the card, or halfway down it.
  var edge = G.blurEdge === 'middle' ? cardTop + G.cardH / 2 : cardTop;
  var topReq = wy0 - 20, botReq = edge + 45;
  var rw = (r[2] - r[0]) * w, rh = (r[3] - r[1]) * h;
  // The region at most 80% of the window, so there's some setting around it (the owner's own framings of the
  // art bank, Dec. 6, 2026: the subject took 55-75% of the window's width; it was 94%).
  var sCover = Math.max(W / w, H / h), sFit = Math.min(W * FIT / rw, winH * FIT / rh), sFloor = Math.max(W / w, (botReq - topReq) / h);
  // Judgement: textures (a city from the air, a crowd) fill the screen; so does a photo whose region, at the
  // size that fills the screen, fits in the window with room around it and can sit wholly above the card.
  // Everything else is zoomed out: shown from above the window to below the card, at no more than 85% of the
  // fill size (the owner zoomed out from full screen on 40 of 47 photos; 0.85 is the middle of their zooms).
  var cH = h * sCover, fits = sFit >= sCover && Math.max(H - cH, wy0 - r[1] * cH) <= Math.min(0, wy1 - r[3] * cH) + 0.5;
  var s = (im.fill || fits) ? sCover : Math.max(sFloor, Math.min(sFit, sCover * BAND));
  var dw = w * s, dh = h * s, full = dh >= H - 0.5 && dw >= W - 0.5;
  // Center the subject, not the box around it: one person's face goes in the middle; a group's
  // middle goes in the middle if the group fits on the screen, else its main person (the biggest
  // sharp face, or the one the caption names first). Scenes center their salient region.
  var cx = (r[0] + r[2]) / 2;
  if (im.kind === 'subject' && im.ax != null) cx = (im.solo || (im.gw || 0) * dw > W * 0.86) ? im.mx : im.ax;
  var ox = clamp(W / 2 - cx * dw, W - dw, 0);
  var oy = (wy0 + wy1) / 2 - (r[1] + r[3]) / 2 * dh;
  oy = full ? clamp(oy, H - dh, 0) : clamp(oy, botReq - dh, topReq);
  var scene = im.kind === 'scene';
  var cx = scene ? 70 : 22, cy = full ? 16 : 8;
  return { s: s, ox: ox, oy: oy, dw: dw, dh: dh, full: full, scene: scene,
    xmin: Math.max(W - dw - ox, -cx), xmax: Math.min(-ox, cx),
    ymin: full ? Math.max(H - dh - oy, -cy) : -cy, ymax: full ? Math.min(-oy, cy) : cy };
}
// Endless drift: each photo wanders between random waypoints at a constant, slow speed, inside the
// slack its frame allows. Every leg starts where the last one ended, so the motion never resets.
// Wide scenes pan further, so over time the reader sees the whole picture.
function drift(quiet, prev, F) {
  var sMin = 1.0, sMax = quiet ? 1.025 : (F.scene ? 1.04 : 1.06);
  var xmin = Math.min(F.xmin, 0), xmax = Math.max(F.xmax, 0), ymin = Math.min(F.ymin, 0), ymax = Math.max(F.ymax, 0);
  if (quiet) { xmin *= 0.3; xmax *= 0.3; ymin *= 0.3; ymax *= 0.3; }
  if (!prev) return { s: sMin + Math.random() * (sMax - sMin) * 0.5, x: xmin + Math.random() * (xmax - xmin), y: ymin + Math.random() * (ymax - ymin), h: Math.random() * Math.PI * 2 };
  var h = prev.h + (Math.random() - 0.5) * 1.4;
  var step = quiet ? 3 : (F.scene ? 14 + Math.random() * 8 : 6 + Math.random() * 4);
  var x = prev.x + Math.cos(h) * step, y = prev.y + Math.sin(h) * step * 0.6;
  if (x < xmin || x > xmax) { x = clamp(x, xmin, xmax); h = Math.PI - h; }
  if (y < ymin || y > ymax) { y = clamp(y, ymin, ymax); h = -h; }
  var s = clamp(prev.s + (Math.random() - 0.5) * (quiet ? 0.008 : 0.02), sMin, sMax);
  return { s: s, x: x, y: y, h: h };
}
function poseCss(p) { return 'transform: translate(' + p.x.toFixed(1) + 'px, ' + p.y.toFixed(1) + 'px) scale(' + p.s.toFixed(4) + ');'; }
// A sheet of paper folded in quarters, drawn as four tiles that each show their quarter of the content.
// b (degrees) folds one half over the other: flap 'bottom' lifts the bottom half up over the top, as on
// the edition cards; flap 'top' folds the top half down over the bottom. a then folds the right half
// over the left. offY says where this sheet starts within content that is ch tall. r rounds the sheet's
// real corners: the top ones if rt, the bottom ones if rb (a strip cut from mid-card keeps that edge square).
function sheet(o) {
  var hw = o.w / 2, hh = o.h / 2, a = o.a, b = o.b, topFlap = o.flap === 'top', crease = o.crease, R = o.r || 0;
  function rad(tl, tr, br, bl) { return R ? ' border-radius: ' + (tl ? R : 0) + 'px ' + (tr ? R : 0) + 'px ' + (br ? R : 0) + 'px ' + (bl ? R : 0) + 'px;' : ''; }
  var ar = a * Math.PI / 180, br = b * Math.PI / 180;
  var extW = hw + hw * Math.max(0, Math.cos(ar)), extH = hh + hh * Math.max(0, Math.cos(br));
  var back = 'background: #F1F0EB; background-image: linear-gradient(90deg, rgba(0,0,0,0) 78%, rgba(0,0,0,0.07)), linear-gradient(180deg, rgba(0,0,0,0) 78%, rgba(0,0,0,0.07)), linear-gradient(135deg, rgba(255,255,255,0.55), rgba(255,255,255,0) 60%); box-shadow: inset 0 0 0 0.5px rgba(0,0,0,0.10);';
  function shade(angle, axis, row, col) {
    var sn = Math.abs(Math.sin(angle * Math.PI / 180)), layers = [], c = crease.toFixed(3), c7 = (crease * 0.7).toFixed(3);
    var hl = (0.5 * Math.min(1, crease / CREASE)).toFixed(3);
    if (crease && row === 1) layers.push('linear-gradient(180deg, rgba(0,0,0,' + c + ') 0px, rgba(0,0,0,0) 3px, rgba(255,255,255,' + hl + ') 3px, rgba(255,255,255,0) 6px)');
    if (crease && row === 0) layers.push('linear-gradient(0deg, rgba(0,0,0,' + c7 + ') 0px, rgba(0,0,0,0) 4px)');
    if (crease && col === 1) layers.push('linear-gradient(90deg, rgba(0,0,0,' + c + ') 0px, rgba(0,0,0,0) 3px, rgba(255,255,255,' + hl + ') 3px, rgba(255,255,255,0) 6px)');
    if (crease && col === 0) layers.push('linear-gradient(270deg, rgba(0,0,0,' + c7 + ') 0px, rgba(0,0,0,0) 4px)');
    if (sn > 0.002) layers.push('linear-gradient(' + (axis === 'x' ? '180deg' : '90deg') + ', rgba(0,0,0,' + (0.28 * sn).toFixed(3) + '), rgba(0,0,0,' + (0.1 * sn).toFixed(3) + '))');
    return 'position: absolute; inset: 0; pointer-events: none;' + (layers.length ? ' background: ' + layers.join(', ') + ';' : '');
  }
  function tile(row, col) {
    var flap = topFlap ? row === 0 : row === 1;
    var style = 'position: absolute; left: 0; top: ' + (row * hh).toFixed(2) + 'px; width: ' + hw + 'px; height: ' + (hh + (row === 0 ? 0.5 : 0)).toFixed(2) + 'px; transform-style: preserve-3d; transform-origin: 50% ' + (topFlap ? '100%' : '0') + ';' + (flap ? ' transform: rotateX(' + (topFlap ? -b : b).toFixed(2) + 'deg);' : '');
    var face = 'position: absolute; inset: 0; overflow: hidden; backface-visibility: hidden; -webkit-backface-visibility: hidden;';
    var inner = 'position: absolute; left: ' + (-col * hw) + 'px; top: ' + (-(o.offY || 0) - row * hh).toFixed(2) + 'px; width: ' + o.cw + 'px; height: ' + o.ch + 'px; box-sizing: border-box; ' + o.inner;
    var backT = flap ? 'rotateX(180deg)' : (col === 1 ? 'rotateY(180deg)' : 'rotateX(180deg)');
    var ang = flap ? b : (col === 1 ? a : 0);
    // This tile's corner of the sheet, if it is a real corner. The back face is flipped, so its
    // corners are mirrored top-to-bottom (rotateX) or side-to-side (rotateY).
    var tl = row === 0 && col === 0 && o.rt, tr = row === 0 && col === 1 && o.rt, br = row === 1 && col === 1 && o.rb, bl = row === 1 && col === 0 && o.rb;
    var frontR = rad(tl, tr, br, bl), backR = backT === 'rotateY(180deg)' ? rad(tr, tl, bl, br) : rad(bl, br, tr, tl);
    return { style: style, front: face + frontR, inner: inner, back: face + backR + ' transform: ' + backT + '; ' + back, shade: shade(ang, flap ? 'x' : 'y', row, col), backShade: shade(ang, flap ? 'x' : 'y', -1, -1) };
  }
  var left = 'position: absolute; left: 0; top: 0; width: ' + hw + 'px; height: ' + o.h + 'px; transform-style: preserve-3d;';
  var right = 'position: absolute; left: ' + hw + 'px; top: 0; width: ' + hw + 'px; height: ' + o.h + 'px; transform-style: preserve-3d; transform-origin: 0 50%; transform: translateZ(' + (12 * o.lift).toFixed(2) + 'px) rotateY(' + (-a).toFixed(2) + 'deg);';
  var shadow = 'position: absolute; left: 0; top: ' + (topFlap ? o.h - extH : 0).toFixed(1) + 'px; width: ' + extW.toFixed(1) + 'px; height: ' + extH.toFixed(1) + 'px; border-radius: ' + (R || 2) + 'px; box-shadow: 0 18px 40px rgba(0,0,0,0.38); transform: translateZ(-1px); pointer-events: none;';
  return { left: left, right: right, shadow: shadow, lt: [tile(0, 0), tile(1, 0)], rt: [tile(0, 1), tile(1, 1)], extW: extW, extH: extH };
}
// A piece of a story (a card's end, a card's start, a caption) folded by g: 0 flat, 1 a small square.
// Folding, the flap goes first and then the right half; unfolding plays it backwards, so a rising card
// opens left to right first and then top to bottom.
function paperFold(g, flap, w, hs, ch, offY, pad, r, rt, rb, skin) {
  var ka = clamp((g - 0.5) / 0.5, 0, 1), kb = clamp(g / 0.5, 0, 1);
  var S = sheet({ w: w, h: hs, a: A_MAX * ease(ka), b: B_MAX * ease(kb), lift: ka, flap: flap, crease: CREASE * clamp(g * 4, 0, 1), cw: w, ch: ch, offY: offY, inner: pad + ' ' + (skin || 'background: ' + PAPER + '; color: #141414;'), r: r, rt: rt, rb: rb });
  S.box = 'position: absolute; left: 0; top: ' + offY.toFixed(1) + 'px; width: ' + w + 'px; height: ' + hs.toFixed(1) + 'px; perspective: 1400px; pointer-events: none; z-index: 3;';
  return S;
}
class Component extends DCLogic {
  constructor(props) {
    super(props);
    var saved = {}, led = {}, clipped = {}, self0 = this;
    // Saved and clipped stories, numbered in the order the reader saved or clipped them. The morning edition
    // opens with two stories saved earlier; they have had their turn leading an edition.
    this.seq = 0;
    EDITIONS[0].forEach(function (s) { if (s.carried) { saved[s.id] = ++self0.seq; led[s.id] = true; } });
    CLIPPED_AT_START.forEach(function (id) { if (byId(id)) clipped[id] = ++self0.seq; });
    // A board can open straight into a story, or start at the end of the edition.
    var id = this.opt('openStory', 'none'), ed = 0, list = EDITIONS[0], idx = 0, story = null, opened = {};
    if (id && id !== 'none') {
      var k = findIdx(EDITIONS[0], id);
      if (k < 0) { k = findIdx(EDITIONS[1], id); if (k >= 0) { ed = 1; list = EDITIONS[1]; } }
      if (k >= 0) { idx = k; story = k; opened[id] = true; }
    }
    if (story === null && this.opt('startAt', 'first') === 'end') idx = list.length;
    this.state = { ed: ed, list: list, idx: idx, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, poses: [],
      inPose: null, saved: saved, clipped: clipped, led: led, read: {}, passed: {}, opened: opened, toast: '', rest: false, black: 0, imgWait: null,
      // kind: the edition ('main'), the Saved Edition ('saved'), the Clippings Edition ('clips') or a story down the rabbit hole
      // ('hole'); back: where each way back leads.
      kind: 'main', back: [],
      story: story, sph: story === null ? null : 'open', op: story === null ? 0 : 1, sy: story === null ? 0 : this.tl().open, lay: null,
      chain0: story === null ? 0 : story, sw: null, bgSnap: false, blackSnap: false, unf: {}, shown: {},
      // The photo viewer (round 26): null, or the open story's photo k and how it's zoomed (s) and panned (x, y).
      view: null };
    if (ed === 1) EDITIONS[1].forEach(function (s) { self0.state.shown[s.id] = true; });
    this.state.unf = this.markUnf(idx);
    this.state.poses = [this.pose(idx, 0)];
    this.startX = null; this.swX = null;
    // Measured sizes the story layout depends on (caption heights, a story's whole height), by story.
    this.hc = {};
    // Folded notes that stay open: the story cards and captions that have opened, by story.
    this.unfS = {};
    this.timers = []; this.pre = {};
    // The story's scrolling column. When a story opens it starts scrolled to the end of the lead (needTop),
    // so its first card is where the opening left it.
    var self = this;
    this.needTop = story === null ? null : this.tl().open;
    this.scrollRef = function (el) { self.scrollEl = el; if (el) self.placeTop(); };
  }
  componentDidMount() {
    var self = this;
    this.kick = setTimeout(function () { self.step(); }, 60);
    this.driftTimer = setInterval(function () { self.step(); }, DRIFT_MS);
    this.rotTimer = setInterval(function () { self.rotate(); }, ROTATE_MS);
    this.onKey = function (e) { if (e.key === 'Escape' && self.state.view) self.closeView(); };
    if (typeof window !== 'undefined' && window.addEventListener) window.addEventListener('keydown', this.onKey);
  }
  componentWillUnmount() {
    if (typeof window !== 'undefined' && window.removeEventListener) window.removeEventListener('keydown', this.onKey);
    clearTimeout(this.kick); clearInterval(this.driftTimer); clearInterval(this.rotTimer); clearTimeout(this.toastT); clearTimeout(this.restT);
    cancelAnimationFrame(this.raf); cancelAnimationFrame(this.scrollRaf); cancelAnimationFrame(this.opRaf); cancelAnimationFrame(this.swRaf); cancelAnimationFrame(this.soRaf); clearTimeout(this.settleT); clearTimeout(this.wheelT); this.timers.forEach(clearTimeout); this.gone = true;
  }
  later(ms, fn) { this.timers.push(setTimeout(fn, ms)); }
  // Waits for the scrolling to stop (each call restarts the wait).
  idle(ms, fn) { clearTimeout(this.settleT); this.settleT = setTimeout(fn, ms); }
  opt(name, def) { var v = this.props[name]; return v === undefined || v === null ? def : v; }
  // The cards that have been in the middle of the screen, so opened. In the version that stays open
  // (refold off) they stay open from then on.
  markUnf(i, list, ed) {
    var st = this.state, L = list || st.list, unf = Object.assign({}, st.unf || {});
    unf[i < L.length ? L[i].id : 'end' + (ed === undefined ? st.ed : ed)] = true;
    return unf;
  }
  E() { return this.state.list; }
  n() { return this.E().length; }
  // Advance the visible photo to its next waypoint.
  step() {
    var st = this.state, poses = st.poses.slice();
    // While a story is open, the photo it opened on holds the pose it had (round 28), so it's the same when
    // the reader comes back.
    if (st.story !== null && poses[st.photo]) return;
    // The browser moves the photo to each new waypoint linearly over DRIFT_MS (see renderVals); remember the
    // leg, so where the photo is on screen can be worked out at any moment (driftNow).
    var k = st.photo, from = this.driftNow(k);
    poses[k] = this.pose(st.idx, k, poses[k]);
    this.leg = { k: k, from: from, to: poses[k], at: Date.now() };
    this.setState({ poses: poses, snap: -1 });
  }
  // Where photo k is on screen right now: partway along its current leg, or at its pose if that was set
  // without a leg (snapped).
  driftNow(k) {
    var st = this.state, to = st.poses[k], g = this.leg;
    if (!to || !g || g.k !== k || g.to !== to || !g.from || st.snap === k) return to || null;
    var t = clamp((Date.now() - g.at) / DRIFT_MS, 0, 1);
    return { s: g.from.s + (to.s - g.from.s) * t, x: g.from.x + (to.x - g.from.x) * t, y: g.from.y + (to.y - g.from.y) * t, h: to.h };
  }
  // Opening the story in front stops its photo's drift where it is on screen (no jump: the transform is set
  // to the value the browser is showing), and the story opens on the photo there (leadPose).
  holdDrift(i) {
    var st = this.state, k = st.photo, p = i === st.idx ? this.driftNow(k) : null;
    if (!p) return {};
    var poses = st.poses.slice(); poses[k] = p; this.leg = null;
    return { poses: poses, snap: k };
  }
  rotate() {
    var self = this, st = this.state, s = this.E()[st.idx];
    if (!s || s.imgs.length < 2 || st.to !== null || st.dragging || st.story !== null) return;
    var k = (st.photo + 1) % s.imgs.length, poses = st.poses.slice();
    poses[k] = this.pose(st.idx, k);
    this.setState({ photo: k, prevPhoto: st.photo, poses: poses, snap: k });
    setTimeout(function () { self.setState({ snap: -1 }); self.step(); }, 60);
  }
  // Animate the swipe in JavaScript so the fold plays in order (left-right, then top-bottom) even on taps.
  tween(toDx, toP, done, fromRest) {
    var self = this, d0 = this.state.dx, p0 = this.state.p, t0 = null;
    var frac = Math.max(0.25, Math.abs(toDx - d0) / W);
    var dur = (this.opt('fold', false) ? SLOW_MS : FAST_MS) * frac, fn = fromRest ? ease : easeOut;
    cancelAnimationFrame(this.raf);
    function frame(now) {
      if (t0 === null) t0 = now;
      var k = Math.min(1, (now - t0) / dur), e = fn(k);
      self.setState({ dragging: true, dx: d0 + (toDx - d0) * e, p: p0 + (toP - p0) * e });
      if (k < 1) self.raf = requestAnimationFrame(frame); else done();
    }
    this.raf = requestAnimationFrame(frame);
  }
  commit(to, fromRest) {
    var self = this, dir = to > this.state.idx ? 1 : -1, list = this.E();
    var passed = Object.assign({}, this.state.passed);
    if (dir > 0 && list[this.state.idx]) passed[list[this.state.idx].id] = true;
    var inPose = this.state.inPose || this.pose(to, 0);
    this.setState({ to: to, passed: passed, inPose: inPose });
    this.tween(-dir * W, 1, function () {
      self.setState({ idx: to, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, poses: [inPose], inPose: null, snap: 0, unf: self.markUnf(to) });
      setTimeout(function () { self.setState({ snap: -1 }); self.step(); }, 60);
    }, fromRest);
  }
  snapBack() {
    var self = this;
    this.tween(0, 0, function () { self.setState({ dragging: false, to: null, inPose: null, dx: 0, p: 0 }); });
  }
  go(dir) {
    var to = this.state.idx + dir;
    if (to < 0 || to > this.n() || this.state.to !== null) return;
    this.setState({ to: to, inPose: this.pose(to, 0) });
    this.commit(to, true);
  }
  showToast(t) { var self = this; clearTimeout(this.toastT); this.setState({ toast: t }); this.toastT = setTimeout(function () { self.setState({ toast: '' }); }, 2400); }
  // Save and clip are toggles; the badge on a saved or clipped story's card takes it off again.
  toggleSave(id) {
    var st = this.state, saved = Object.assign({}, st.saved), led = Object.assign({}, st.led);
    if (saved[id]) { delete saved[id]; this.showToast('Removed from your Saved Edition'); }
    else { saved[id] = ++this.seq; delete led[id]; this.showToast(st.read[id] ? 'Added to your Saved Edition' : 'Saved. It will lead your next edition.'); }
    this.setState({ saved: saved, led: led });
  }
  toggleClip(id) {
    var clipped = Object.assign({}, this.state.clipped);
    if (clipped[id]) { delete clipped[id]; this.showToast('Removed from your Clippings Edition'); }
    else { clipped[id] = ++this.seq; this.showToast('Clipped. It’s in your Clippings Edition for good.'); }
    this.setState({ clipped: clipped });
  }
  // Saved stories not yet read that haven't led an edition yet, in the order they were saved. They lead the
  // next edition, once.
  carry() {
    var st = this.state;
    return allStories().filter(function (s) { return st.saved[s.id] && !st.led[s.id] && !st.read[s.id]; })
      .sort(function (a, b) { return st.saved[a.id] - st.saved[b.id]; })
      .map(function (s) { return Object.assign({}, s, { carried: true }); });
  }
  // The Saved Edition or the Clippings Edition: their stories, newest first.
  shelf(kind) {
    var m = kind === 'saved' ? this.state.saved : this.state.clipped;
    return allStories().filter(function (s) { return m[s.id]; }).sort(function (a, b) { return m[b.id] - m[a.id]; });
  }
  // Where the reader is, for a way back.
  spot(idx) { var st = this.state; return { kind: st.kind, ed: st.ed, list: st.list, idx: idx, passed: st.passed }; }
  backTarget() { var st = this.state, b = st.back[st.back.length - 1]; return Object.assign({}, b, { back: st.back.slice(0, -1) }); }
  // The Saved Edition and the Clippings Edition open from the edition's masthead (and each from the other). The way back
  // returns to the same spot in the edition.
  openShelf(kind) {
    var st = this.state;
    if (st.story !== null || st.black || st.to !== null || st.kind === kind || st.kind === 'hole') return;
    this.enterList({ kind: kind, list: this.shelf(kind), idx: 0, back: st.kind === 'main' ? [this.spot(st.idx)] : st.back });
  }
  goBack(toast) {
    var st = this.state;
    if (!st.back.length) return;
    this.enterList(this.backTarget(), toast);
  }
  // A dip to black, then the edition (or shelf, or rabbit hole) o at o.idx, fading in once its photo is ready.
  enterList(o, toast, after) {
    var self = this;
    this.setState({ black: 1, blackSnap: false });
    this.later(DUR, function () {
      var list = o.list, idx = Math.min(o.idx || 0, list.length), t0 = Date.now(), lifted = false;
      function lift() {
        if (lifted || self.gone) return;
        lifted = true;
        self.setState({ black: 0, blackSnap: false, snap: -1 }); self.step();
        if (toast) self.showToast(toast);
        if (after) after();
      }
      var ready = idx >= list.length || self.photoReady(list[idx], function () { self.later(Math.max(0, BLACK_MIN - (Date.now() - t0)), lift); });
      self.setState({ kind: o.kind, ed: o.ed === undefined ? self.state.ed : o.ed, list: list, idx: idx, back: o.back || [], passed: o.passed || {},
        story: null, sph: null, op: 0, lay: null, sy: 0, sw: null, hs: null, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, inPose: null,
        poses: [self.poseOf(list[idx], 0)], snap: 0, blackSnap: true, unf: self.markUnf(idx, list, o.ed), imgWait: ready ? null : list[idx].id });
      self.later(ready ? 80 : LOAD_CAP, lift);
    });
  }
  // Down the rabbit hole: a story from The Rabbit Hole, opened in the app. The way back leads to the story the
  // reader went down from; deeper stories keep that same way back.
  enterHole(id) {
    var self = this, st = this.state, s = byId(id);
    if (!s || st.black) return;
    var back = st.kind === 'hole' ? st.back : st.back.concat([this.spot(st.story !== null ? st.story : st.idx)]);
    clearTimeout(this.settleT); this.wheelHold = true;
    this.enterList({ kind: 'hole', list: [s], idx: 0, back: back }, '', function () {
      self.later(HOLE_OPEN_MS, function () {
        if (self.state.kind !== 'hole' || self.state.story !== null || self.state.black) return;
        self.openStory(0);
      });
    });
  }
  // A story in The Rabbit Hole: down the rabbit hole. One of the edition's own (when nothing related was
  // found): on the edition at that story.
  relTap(it) {
    var st = this.state;
    if (st.black || st.sph !== 'open' || st.sw || this.recentDrag()) return;
    if (it.idx !== undefined) {
      var hole = st.kind === 'hole', T = hole ? this.backTarget() : Object.assign(this.spot(it.idx), { back: st.back });
      T.idx = it.idx; this.landOn(T, hole); return;
    }
    if (it.id) { this.enterHole(it.id); return; }
    if (it.href && typeof window !== 'undefined' && window.open) window.open(it.href, '_blank', 'noopener');
  }
  // New stories not yet in an edition, in the order they are recommended.
  fresh() {
    var st = this.state;
    return EDITIONS[1].filter(function (s) { return !st.shown[s.id]; });
  }
  // The next edition: saved stories first, then new ones, EDITION_SIZE in all.
  nextEdition() {
    var c = this.carry().slice(0, EDITION_SIZE), ids = {};
    c.forEach(function (s) { ids[s.id] = true; });
    var f = this.fresh().filter(function (s) { return !ids[s.id]; }).slice(0, EDITION_SIZE - c.length);
    return { saved: c, fresh: f, list: c.concat(f) };
  }
  switchEdition(ed, list, toast, extra) {
    var self = this;
    this.setState({ black: 1 });
    this.later(DUR, function () {
      self.setState(Object.assign({ kind: 'main', back: [], ed: ed, list: list, idx: 0, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, passed: {}, inPose: null, poses: [self.poseOf(list[0], 0)], snap: 0,
        unf: self.markUnf(0, list, ed) }, extra || {}));
      self.later(80, function () { self.setState({ black: 0, snap: -1 }); self.step(); if (toast) self.showToast(toast); });
    });
  }
  loadNext() {
    var N = this.nextEdition(), shown = Object.assign({}, this.state.shown), led = Object.assign({}, this.state.led), nc = N.saved.length;
    N.fresh.forEach(function (s) { shown[s.id] = true; });
    // Saved stories lead this one edition; after it they wait in the Saved Edition only.
    N.saved.forEach(function (s) { led[s.id] = true; });
    this.switchEdition(this.state.ed + 1, N.list, nc ? 'Your ' + nc + ' saved ' + (nc === 1 ? 'story leads' : 'stories lead') + ' this edition' : N.fresh.length + ' new stories', { shown: shown, led: led });
  }
  backToMorning() { this.switchEdition(0, EDITIONS[0], 'Back to the morning edition', { shown: {} }); }
  // The end of the edition: caught up, with the choice to keep going. Reading past the last story lands
  // here too (round 18).
  endCard() {
    var self = this, st = this.state, N = this.n(), nCarry = this.carry().length, X = this.nextEdition();
    var restart = function () { self.restart(); }, next = function () { self.loadNext(); }, morning = function () { self.backToMorning(); };
    var back = function () { self.goBack(); };
    if (st.kind === 'saved' || st.kind === 'clips') {
      var sv = st.kind === 'saved', other = function () { self.openShelf(sv ? 'clips' : 'saved'); };
      if (!N) return { kicker: sv ? 'Saved Edition' : 'Clippings Edition', title: sv ? 'Nothing saved right now.' : 'No clippings yet.',
        text: sv ? 'Save a story to read it later. It leads your next edition, then waits here until you’ve read it.' : 'Clip a story to keep it for good, read or not.',
        primary: 'Back to today’s edition', primarySub: '', hasSub: false, doPrimary: back, secondary: sv ? 'Clippings Edition' : 'Saved Edition', doSecondary: other };
      return { kicker: sv ? 'End of your Saved Edition' : 'End of your Clippings Edition', title: sv ? 'That’s everything you saved.' : 'That’s all your clippings.',
        text: sv ? 'A saved story leaves this edition once you’ve read two-thirds of it. If you’ve clipped it, it stays in your Clippings Edition.' : 'Clipped stories stay until you take them out with the clip badge.',
        primary: 'Back to today’s edition', primarySub: '', hasSub: false, doPrimary: back, secondary: 'Back to the first story', doSecondary: restart };
    }
    if (st.kind === 'hole') return { kicker: 'The Rabbit Hole', title: 'Back to where you were.', text: '', primary: 'Back', primarySub: '', hasSub: false,
      doPrimary: back, secondary: 'Back to the story', doSecondary: restart };
    if (X.fresh.length) {
      var nc = X.saved.length, nf = X.fresh.length;
      return { kicker: 'End of this edition', title: 'You’re caught up.',
        text: 'That’s all ' + N + ' stories in ' + (st.ed === 0 ? 'the morning edition' : 'this edition') + '.' + (nCarry ? ' The ' + (nCarry === 1 ? 'one' : nCarry) + ' you saved will lead the next one.' : ''),
        primary: 'Load a new edition', primarySub: nc ? 'Your ' + nc + ' saved, then ' + nf + ' new' : nf + ' new stories from today', hasSub: true,
        doPrimary: next, secondary: 'Back to the first story', doSecondary: restart };
    }
    return { kicker: 'End of this edition', title: 'That’s everything so far.',
      text: 'You’ve seen today’s stories from adn.com. New ones arrive in the noon edition.',
      primary: 'Back to the first story', primarySub: '', hasSub: false,
      doPrimary: restart, secondary: 'Back to the morning edition', doSecondary: morning };
  }
  // Opening is one number, op: 0 is the card in the edition, 1 is the story filling the screen. The card
  // stretches (its top rises over the masthead, which blurs away; it widens and runs off the bottom) and
  // the story is drawn up inside it, headline first, as if the full card were already there.
  tweenOp(to, ms, fn, done) {
    var self = this, o0 = this.state.op, t0 = null, dur = Math.max(140, ms * Math.abs(to - o0));
    cancelAnimationFrame(this.opRaf);
    function frame(now) {
      if (t0 === null) t0 = now;
      var k = Math.min(1, (now - t0) / dur);
      self.setState({ op: o0 + (to - o0) * fn(k) });
      if (k < 1) self.opRaf = requestAnimationFrame(frame); else if (done) done();
    }
    this.opRaf = requestAnimationFrame(frame);
  }
  finishOpen(fn) {
    var self = this, s = this.E()[this.state.story];
    var opened = Object.assign({}, this.state.opened); opened[s.id] = true;
    this.setState({ sph: 'opening', opened: opened });
    this.tweenOp(1, OPEN_MS, fn, function () {
      self.backReady = false; self.needTop = self.tl().open;
      self.setState({ sph: 'open', op: 1, sy: self.needTop });
      self.placeTop();
    });
  }
  openStory(i) {
    if (!this.E()[i] || this.state.story !== null || this.recentDrag()) return;
    this.setState(Object.assign({ story: i, chain0: i, sph: 'opening', op: 0, sy: 0, lay: null, sw: null }, this.holdDrift(i)));
    this.finishOpen(ease);
  }
  // Swiping up on the edition pulls the story open under the finger.
  dragOpen(dist) {
    var st = this.state, op = clamp(dist / (this.geom().cardTop - S_TOP), 0, 1);
    if (st.story === null) this.setState(Object.assign({ story: st.idx, chain0: st.idx, sph: 'drag', op: op, sy: 0, lay: null, sw: null }, this.holdDrift(st.idx)));
    else this.setState({ op: op });
  }
  releaseOpen(flick) {
    var self = this;
    if (this.state.story === null) return;
    if (this.state.op > 0.22 || flick) this.finishOpen(easeOut);
    else this.tweenOp(0, 500, easeOut, function () { self.setState({ story: null, sph: null, op: 0 }); });
  }
  // A mouse wheel or trackpad on the edition: scrolling down opens the story in front, following the scroll,
  // as swiping up does; when the scrolling stops it finishes opening, or falls back. The scroll that carried
  // the reader out of a story (its momentum) doesn't open the next one: that takes a fresh scroll.
  edWheel(e) {
    var self = this, st = this.state, now = Date.now(), gap = now - (this.lastWheel || 0);
    this.lastWheel = now;
    if (this.wheelHold) { if (gap < 160) return; this.wheelHold = false; }
    if (st.story !== null ? st.sph !== 'drag' : (st.idx >= this.n() || st.to !== null || st.black)) return;
    var dy = e.deltaY * (e.deltaMode === 1 ? 16 : 1), open = this.tl().open;
    this.wheelAcc = clamp((st.story === null ? 0 : this.wheelAcc || 0) + dy, 0, open);
    if (st.story === null && this.wheelAcc <= 0) return;
    this.dragOpen(this.wheelAcc);
    clearTimeout(this.wheelT);
    this.wheelT = setTimeout(function () { self.wheelAcc = 0; self.releaseOpen(false); }, this.wheelAcc >= open ? 0 : 160);
  }
  // Scrolled all the way up into the lead: the story has folded back into its card, on the edition.
  // Down the rabbit hole, the story folds back into its card, and then the reader is back where they went down.
  backToEdition() {
    clearTimeout(this.settleT);
    this.setState({ story: null, sph: null, op: 0, lay: null, sy: 0, sw: null });
    if (this.state.kind === 'hole') this.goBack('Back in ' + placeName(this.backTarget().kind));
  }
  // Read past the end of a story, once the screen is black: on the edition, at the next story (or the end of
  // the edition), fading in from black.
  // Down the rabbit hole, reading on leads back to the story the reader went down from instead.
  nextFromStory() {
    var st = this.state, list = this.E();
    if (st.kind === 'hole') { this.landOn(this.backTarget(), true); return; }
    var passed = Object.assign({}, st.passed); passed[list[st.story].id] = true;
    this.landOn({ kind: st.kind, ed: st.ed, list: list, idx: Math.min(this.n(), st.story + 1), passed: passed, back: st.back }, false);
  }
  // Under the black (the photo has faded out): on the edition T at T.idx, fading in once its photo is ready.
  landOn(T, returning) {
    var self = this, list = T.list, to = T.idx;
    clearTimeout(this.settleT); this.wheelHold = true;
    var t0 = Date.now(), lifted = false;
    function lift() {
      if (lifted || self.gone) return;
      lifted = true;
      self.setState({ black: 0, blackSnap: false, snap: -1 }); self.step();
      if (returning) self.showToast('Back in ' + placeName(T.kind));
    }
    var ready = to >= list.length || this.photoReady(list[to], function () { self.later(Math.max(0, BLACK_MIN - (Date.now() - t0)), lift); });
    this.setState({ black: 1, blackSnap: true, story: null, sph: null, op: 0, lay: null, sy: 0, sw: null, hs: null,
      kind: T.kind, ed: T.ed, list: list, back: T.back || [],
      idx: to, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, inPose: null, passed: T.passed || {},
      poses: [this.poseOf(list[to], 0)], snap: 0, unf: this.markUnf(to, list, T.ed), imgWait: ready ? null : list[to].id });
    this.later(ready ? BLACK_MIN : LOAD_CAP, lift);
  }
  // The story being read. While a swipe out of the rabbit hole hands over to the edition, it's held (hs), as
  // the edition underneath is already the one the reader is going back to.
  storyS() { var st = this.state; return st.hs || (st.story !== null ? this.E()[st.story] : null); }
  // Fetch and decode story i's first photo ahead of time (once). Returns its record: ok once it's ready.
  preload(i) { return this.preloadS(this.E()[i]); }
  preloadS(s) {
    var src = s && s.imgs[0] && s.imgs[0].src;
    if (!src || typeof Image === 'undefined') return null;
    var p = this.pre[src];
    if (p) return p;
    p = this.pre[src] = { ok: false, fns: [] };
    var done = function () { if (p.ok) return; p.ok = true; var f = p.fns; p.fns = []; f.forEach(function (fn) { fn(); }); };
    var im = new Image();
    im.src = src;
    if (im.decode) im.decode().then(done, done); else { im.onload = done; im.onerror = done; }
    return p;
  }
  // Story i is now on the edition. If its photo isn't ready, keep it hidden (imgWait) rather than let the
  // <img> show the last story's picture, and show it once it is. Returns whether it was ready.
  photoFor(i, fn) { return this.photoReady(this.E()[i], fn); }
  photoReady(s, fn) {
    var self = this, p = this.preloadS(s);
    if (!p || p.ok) return true;
    p.fns.push(function () {
      if (self.gone) return;
      if (self.state.imgWait === s.id) self.setState({ imgWait: null });
      if (fn) fn();
    });
    return false;
  }
  // Put the column at the end of the lead once it's there (see needTop).
  placeTop() {
    var el = this.scrollEl;
    if (!el || this.needTop === null || this.state.story === null) return;
    el.scrollTop = this.needTop; this.needTop = null;
    this.measure(el);
  }
  // Let go part way into the lead, and the story settles: back open, or folded away onto the edition.
  settle() {
    var el = this.scrollEl, st = this.state, open = this.tl().open;
    if (!el || st.story === null || st.sph !== 'open' || st.sw) return;
    var y = el.scrollTop;
    if (y > 0 && y < open) this.scrollTo(el, y < open * 0.6 ? 0 : open);
  }
  // A drag that ends on a button shouldn't also press it.
  recentDrag() { return Date.now() - (this.dragEnd || 0) < 350; }
  // Where the story's cards, gaps and captions sit in its scrolling column, read from the page on every
  // scroll frame. Scrolling up into the lead folds the story back toward its card (op follows the scroll);
  // reading on past its end leads to the edition's next story.
  measure(el) {
    this.scrollEl = el;
    var self = this, st = this.state, list = this.E(), ss = el.querySelectorAll('[data-role="story"]'), stories = [];
    function q(root, sel) { var out = [], ns = root.querySelectorAll(sel); for (var k = 0; k < ns.length; k++) out.push({ top: ns[k].offsetTop, h: ns[k].offsetHeight }); return out; }
    for (var k = 0; k < ss.length; k++) {
      var S = ss[k], L = { top: S.offsetTop, h: S.getBoundingClientRect().height, segs: q(S, '[data-role="seg"]'), gaps: q(S, '[data-role="gap"]'),
        caps: q(S, '[data-role="capbox"]'), endwrap: q(S, '[data-role="endwrap"]'), end: q(S, '[data-role="end"]') };
      stories.push(L);
      var sk = k === 0 ? this.storyS() : list[st.chain0 + k];
      if (sk && L.segs.length) this.hc[sk.id] = { caps: L.caps.map(function (c) { return c.h; }), h: L.h };
    }
    var sy = el.scrollTop, open = this.tl().open, reading = st.story !== null && st.sph === 'open';
    if (reading) sy = this.rest(stories[0], sy, el);
    var ch = { sy: sy, lay: { stories: stories } };
    if (this.opt('fold', false) && !this.opt('refold', true)) this.markOpened(stories, sy);
    if (reading) {
      ch.op = clamp(sy / open, 0, 1); if (sy >= open - 1) this.backReady = true; this.preload(st.story + 1); this.preload(st.story - 1);
      if (st.kind === 'hole') { var b = st.back[st.back.length - 1]; this.preloadS(b.list[b.idx]); }
    }
    this.setState(ch);
    if (!reading) return;
    this.readCheck(stories[0], sy);
    var E = stories[0] && stories[0].endwrap[0];
    if (E && sy >= E.top + E.h) { this.nextFromStory(); return; }
    // Only once the reader has been in the story (so a column that never got to the end of its lead
    // doesn't close itself).
    if (sy <= 0 && this.backReady) { this.backToEdition(); return; }
    if (sy > 0 && sy < open) this.idle(220, function () { self.settle(); });
    else if (sy >= open && !this.state.sw && this.nearGap(stories[0], sy)) this.idle(220, function () { self.catchPhoto(); });
  }
  // The Rabbit Hole's rest (the owner, round 30): reading on, the page stops as The Rabbit Hole reaches the middle of
  // the screen (its top at rhStop) and stays put for END_REST ms, and until a trackpad's momentum has died away (no
  // wheel for 160 ms, as on the edition), before scrolling on. The scroller stops scrolling meanwhile (overflow
  // hidden, which also ends a phone's fling). Once each time The Rabbit Hole comes up from below the screen.
  rest(L, sy, el) {
    var st = this.state, s = this.storyS(), E = L && L.endwrap[0], R = L && L.end[0];
    if (!E || !s) return sy;
    var at = E.top - rhStop(R && R.h ? R.h : 380);
    if (st.rest) {
      if (this.restId === s.id) { if (el.scrollTop !== at) el.scrollTop = at; return at; }
      this.endRest();
    }
    if (sy < E.top - H) this.restArmed = true;
    else if (this.restArmed && sy >= at && sy < E.top + E.h) {
      var self = this;
      this.restArmed = false; this.restId = s.id; el.scrollTop = at;
      clearTimeout(this.restT);
      this.restT = setTimeout(function wait() {
        if (Date.now() - (self.lastWheel || 0) < 160) self.restT = setTimeout(wait, 60); else self.endRest();
      }, END_REST);
      this.setState({ rest: true });
      return at;
    }
    return sy;
  }
  endRest() { clearTimeout(this.restT); this.restT = null; if (this.state.rest) this.setState({ rest: false }); }
  // Reading on until the middle of the screen is READ_AT of the way down the story's text (from its first card's
  // top to its last text card's bottom) counts as reading it. A saved story then leaves the Saved Edition; if
  // it's clipped, it stays in the Clippings Edition (the owner, round 25). No note says so (round 30).
  readCheck(L, sy) {
    var st = this.state, s = this.storyS();
    if (!s || !L || st.read[s.id]) return;
    var D = this.storyData(s), nT = D.cards.filter(function (c) { return !c.author; }).length, a = L.segs[0], z = L.segs[nT - 1];
    if (!a || !z || (sy + H / 2 - a.top) / Math.max(1, z.top + z.h - a.top) < READ_AT) return;
    var read = Object.assign({}, st.read), ch = { read: read }; read[s.id] = true;
    if (st.saved[s.id]) { var saved = Object.assign({}, st.saved); delete saved[s.id]; ch.saved = saved; }
    this.setState(ch);
  }
  // Folded notes that stay open: a card counts as open once it has risen UNF_R up the screen (fully
  // unfolded), a caption once it has reached its stop. From then on they are drawn flat.
  markOpened(stories, sy) {
    var self = this, list = this.E(), c0 = this.state.chain0;
    stories.forEach(function (L, k) {
      var s = k === 0 ? self.storyS() : list[c0 + k];
      if (!s || !L.segs.length) return;
      var D = self.storyData(s);
      D.cards.forEach(function (c, j) {
        var Lj = L.segs[j];
        if (Lj && j > 0 && Lj.top - sy <= H - UNF_R) self.unfS[s.id + ':c' + j] = true;
        var Gp = L.gaps[j], C = L.caps[j], Wr = c.gap && Gp && C ? self.wholeRect(s, D, L, j) : null;
        if (Wr && Gp.top + Wr.sp - sy <= Wr.capT) self.unfS[s.id + ':p' + j] = true;
      });
    });
  }
  // Sideways swipes in a story, anywhere in it: left for the next story, right for the previous one. The
  // column follows the finger.
  storyDown(e) {
    this.swX = null;
    if (this.state.sph !== 'open' || this.state.sw || this.state.black) return;
    this.swX = e.clientX; this.swY = e.clientY; this.swAxis = null; this.swV = 0; this.swLastX = e.clientX; this.swLastT = Date.now();
  }
  storyMove(e) {
    var dx = e.clientX - this.swX, dy = e.clientY - this.swY, now = Date.now();
    if (now > this.swLastT) { this.swV = (e.clientX - this.swLastX) / (now - this.swLastT); this.swLastX = e.clientX; this.swLastT = now; }
    if (!this.swAxis) {
      if (Math.max(Math.abs(dx), Math.abs(dy)) < 10) return;
      this.swAxis = Math.abs(dx) > Math.abs(dy) * 1.2 ? 'x' : 'y';
      if (this.swAxis === 'y') { this.swX = null; return; }   // scrolling: leave it to the page
    }
    var dir = dx < 0 ? 1 : -1, st = this.state, to = st.story + dir, sw0 = st.sw;
    if (st.kind === 'hole') {
      // Down the rabbit hole, either way leads back: the story the reader went down from comes in.
      var b = st.back[st.back.length - 1], sB = b.list[b.idx];
      this.setState({ sw: { to: -1, home: true, s: sB, dir: dir, dx: dx, pose: sw0 && sw0.home ? sw0.pose : this.poseOf(sB, 0) } });
      return;
    }
    if (to < 0 || to >= this.n()) this.setState({ sw: { to: null, dir: dir, dx: dx * 0.25 } });
    else this.setState({ sw: { to: to, s: this.E()[to], dir: dir, dx: dx, pose: sw0 && sw0.to === to ? sw0.pose : this.pose(to, 0) } });
  }
  storyUp() {
    var sw = this.state.sw;
    this.swX = null;
    if (!sw) return;
    this.dragEnd = Date.now();
    var flick = Math.abs(this.swV) > 0.5 && (this.swV < 0 ? 1 : -1) === sw.dir;
    if (sw.s && (Math.abs(sw.dx) > W * SWIPE_AT || flick)) this.swipeTo(sw);
    else this.swTween(0, function (self) { self.setState({ sw: null }); });
  }
  // In the folded versions, a card that unfolds as it comes in takes longer, as on the edition (SLOW_MS).
  swTween(toDx, done) {
    var self = this, sw = this.state.sw, d0 = sw.dx, t0 = null, sT = sw.s || null;
    var unfolds = sT && this.opt('fold', false) && !(!this.opt('refold', true) && this.state.unf[sT.id]);
    var dur = Math.max(160, (unfolds ? SLOW_MS : SWIPE_MS) * Math.abs(toDx - d0) / W);
    cancelAnimationFrame(this.swRaf);
    function frame(now) {
      if (t0 === null) t0 = now;
      var k = Math.min(1, (now - t0) / dur);
      self.setState({ sw: Object.assign({}, sw, { dx: d0 + (toDx - d0) * easeOut(k) }) });
      if (k < 1) self.swRaf = requestAnimationFrame(frame); else done(self);
    }
    this.swRaf = requestAnimationFrame(frame);
  }
  // Once the other story's edition card is in the middle, the reader is on the edition at that story: the
  // edition takes the same photo, pose and card, and the story layer fades away over it (see HANDOFF_MS).
  swipeTo(sw) {
    var to = sw.to;
    this.swTween(-sw.dir * W, function (self) {
      var st = self.state, passed = Object.assign({}, st.passed), ch, ready = self.photoReady(sw.s);
      clearTimeout(self.settleT);
      if (sw.home) {
        // Out of the rabbit hole: the edition underneath becomes the one the reader went down from.
        var T = self.backTarget();
        ch = { hs: self.storyS(), kind: T.kind, ed: T.ed, list: T.list, back: T.back, idx: T.idx, passed: T.passed || {}, unf: self.markUnf(T.idx, T.list, T.ed) };
      } else {
        if (sw.dir > 0) passed[self.E()[st.story].id] = true;
        ch = { idx: to, passed: passed, unf: self.markUnf(to) };
      }
      self.setState(Object.assign(ch, { sph: 'handoff', op: 0, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, inPose: null,
        poses: [sw.pose || self.poseOf(sw.s, 0)], snap: 0, imgWait: ready ? null : sw.s.id }));
      self.later(HANDOFF_MS, function () {
        self.setState({ story: null, sph: null, op: 0, lay: null, sy: 0, sw: null, hs: null, snap: -1 }); self.step();
        if (sw.home) self.showToast('Back in ' + placeName(self.state.kind));
      });
    });
  }
  // Where an edition card sits ar steps from the middle, on side sg: side cards wait lower and smaller at
  // the screen edges (folded squares, or small plain cards) and arc up into place as they come in. Past one
  // step away they slide off.
  edPose(ar, sg, folds, F, alpha) {
    var G = this.geom(), t = Math.min(ar, 1), side = folds ? SIDE : PLAIN_SIDE;
    var cx = W / 2 + sg * (ar <= 1 ? side * ar : side + (ar - 1) * 260);
    var sc = 1 - (1 - (folds ? FOLD_SCALE : PLAIN_SCALE)) * t;
    var cy = G.cardTop + G.cardH / 2 + ARC_DROP * Math.min(ar, 1.4) * Math.min(ar, 1.4);
    var op = (folds ? 1 : 1 - 0.2 * t) * (alpha === undefined ? 1 : alpha);
    return 'position: absolute; left: 0; top: 0; width: ' + CARD_W + 'px; height: ' + G.cardH + 'px; color: #141414; perspective: 1100px; transform-style: preserve-3d; transform-origin: 0 0; transform: translate(' + (cx - sc * F.extW / 2).toFixed(1) + 'px, ' + (cy - sc * F.extH / 2).toFixed(1) + 'px) scale(' + sc.toFixed(4) + '); opacity: ' + op.toFixed(3) + ';';
  }
  // An edition card's paper, folded t of the way (1: a small blank square). In the version that stays open,
  // a card that has been opened stays flat, with faint creases.
  edFold(key, t) {
    var fold = this.opt('fold', false), refold = this.opt('refold', true), cardH = this.geom().cardH, keep = !!(fold && !refold && this.state.unf[key]);
    return { folds: fold && !keep, F: keep ? this.fold(0, cardH, true, CREASE_FAINT) : this.fold(t, cardH, fold, refold ? CREASE : CREASE_FAINT) };
  }
  // What a story's edition card says.
  // Whether a story is saved or clipped, for its card's badges and buttons (pill: the story's own heading).
  marks(s, pill) {
    var st = this.state, sv = !!st.saved[s.id], cl = !!st.clipped[s.id];
    return { isSaved: sv, notSaved: !sv, isClipped: cl, notClipped: !cl, saveLabel: sv ? 'Saved' : 'Save', clipLabel: cl ? 'Clipped' : 'Clip',
      saveBtn: (pill ? PILL_SAVE : CARD_SAVE) + (sv ? SAVE_ON : OFF_BTN), clipBtn: (pill ? PILL_CLIP : CARD_CLIP) + (cl ? CLIP_ON : OFF_BTN) };
  }
  edFields(s, i) {
    var self = this, here = function () { var q = self.state; return q.idx === i && q.story === null && !self.recentDrag(); };
    return Object.assign({ isStory: true, isEnd: false, kicker: s.kicker, title: s.title, dek: s.dek, carried: !!s.carried,
      meta: s.mins + ' min read · ' + s.nphotos + (s.nphotos === 1 ? ' photo' : ' photos'), showDek: this.opt('showDek', true),
      save: function () { if (here()) self.toggleSave(s.id); }, clip: function () { if (here()) self.toggleClip(s.id); },
      // The badges: tapping one takes the story off that list.
      unsave: function () { if (here() && self.state.saved[s.id]) self.toggleSave(s.id); }, unclip: function () { if (here() && self.state.clipped[s.id]) self.toggleClip(s.id); },
      read: function () { self.openStory(i); } }, this.marks(s));
  }
  geom() {
    var showDek = this.opt('showDek', true), low = this.opt('cardPosition', 'low') === 'low';
    var cardH = showDek ? 300 : 262;
    return { cardH: cardH, cardTop: low ? (H - 40 - cardH) : Math.round(450 - cardH / 2 + 30), blurEdge: this.opt('blurEdge', 'top') };
  }
  pose(i, k, prev) { return this.poseOf(this.E()[i], k, prev); }
  poseOf(s, k, prev) {
    if (!s) return { s: 1, x: 0, y: 0, h: 0 };
    var im = s.imgs[k] || s.imgs[0];
    return drift(s.tone === 'quiet', prev, this.frameOf(im));
  }
  // The sharp photo at its automatic frame, plus a blurred fill when it doesn't cover the screen.
  // One framing per photo, on the edition and in the story (round 28): of the two layouts' framings, the more
  // zoomed in. The edition's card leaves less room above it, so on its own it would often show a photo smaller
  // than the story does, and opening the story would zoom in.
  frameOf(im) { var a = frameFor(im, this.geom()), b = frameFor(im, STORY_G); return b.s > a.s ? b : a; }
  // The open story's lead photo keeps the pose (drift) it had on the edition, so opening doesn't move it.
  leadPose(s) { var st = this.state; return st.story !== null && st.idx === st.story && this.storyS() === s && st.poses[0] ? st.poses[0] : null; }
  // Photo k's frame in the story as drawn: the lead photo's moved and scaled by its pose.
  photoF(s, D, k) {
    var F = D.photos[k].F, p = k === 0 ? this.leadPose(s) : null;
    return p ? Object.assign({}, F, { ox: F.ox + p.x + F.dw * (1 - p.s) / 2, oy: F.oy + p.y + F.dh * (1 - p.s) / 2, dw: F.dw * p.s, dh: F.dh * p.s }) : F;
  }
  photo(im, pose, extra) {
    var F = this.frameOf(im);
    var mask = '';
    if (!F.full) {
      var top = F.oy > 0 ? 'transparent 0px, #000 46px' : '#000 0px';
      var g = 'linear-gradient(180deg, ' + top + ', #000 calc(100% - 90px), transparent 100%)';
      mask = ' -webkit-mask-image: ' + g + '; mask-image: ' + g + ';';
    }
    return { F: F, full: F.full, fill: !F.full,
      fillStyle: 'position: absolute; left: -40px; top: -40px; width: ' + (W + 80) + 'px; height: ' + (H + 80) + 'px; object-fit: cover; object-position: ' + im.fx + '% ' + im.fy + '%; filter: blur(24px) brightness(0.6) saturate(1.1);',
      style: 'position: absolute; left: ' + F.ox.toFixed(1) + 'px; top: ' + F.oy.toFixed(1) + 'px; width: ' + F.dw.toFixed(1) + 'px; height: ' + F.dh.toFixed(1) + 'px; max-width: none; transform-origin: 50% 50%; will-change: transform;' + mask + ' ' + poseCss(pose) + (extra || '') };
  }
  layerStyles(tr, p, dir, dragging) {
    var t = dragging ? 'none' : 'opacity ' + DUR + 'ms ease, clip-path ' + DUR + 'ms ease';
    var base = 'position: absolute; inset: 0; overflow: hidden; transition: ' + t + ';';
    var r = ((1 - p) * 100).toFixed(2) + '%';
    var inc = base;
    if (tr === 'opposite') inc += 'clip-path: ' + (dir > 0 ? 'inset(0 ' + r + ' 0 0)' : 'inset(0 0 0 ' + r + ')') + ';';
    else inc += 'opacity: ' + p.toFixed(3) + ';';
    return { cur: base, inc: inc };
  }
  // An edition card folded twice: first the bottom half up over the top, then the right half over the left.
  // t = 1 (off to the side) is fully folded into a small blank square; t = 0 (center) is flat.
  // Coming in, it opens left-to-right first, then top-to-bottom.
  fold(t, cardH, on, crease) {
    var ka = on ? clamp((t - 0.5) / 0.5, 0, 1) : 0, kb = on ? clamp(t / 0.5, 0, 1) : 0;
    return sheet({ w: CARD_W, h: cardH, a: A_MAX * ease(ka), b: B_MAX * ease(kb), lift: ka, flap: 'bottom', crease: on ? (crease === undefined ? CREASE : crease) : 0,
      cw: CARD_W, ch: cardH, offY: 0, inner: 'padding: 18px 18px 16px; display: flex; flex-direction: column; background: ' + PAPER + ';', r: RADIUS, rt: true, rb: true });
  }
  // The parts of a story that don't change while reading it: its cards (text between photos), photos,
  // captions and related stories. Every photo's gap sits where the photo sits on adn.com, except the
  // lead photo, whose gap comes after the opening paragraphs.
  storyData(s) {
    this.cache = this.cache || {};
    if (this.cache[s.id]) return this.cache[s.id];
    var self = this, B = s.breaks || [], n = s.paras.length, m = Math.min(B.length, s.imgs.length), cards = [];
    for (var j = 0; j <= m; j++) {
      var a = j === 0 ? 0 : B[j - 1], z = j < m ? B[j] : n;
      var paras = s.paras.slice(a, z).map(function (runs, q, arr) {
        var lastP = q === arr.length - 1, sub = !!(runs[0] && runs[0].sub);
        var style = sub ? 'margin: ' + (q === 0 ? 0 : 12) + 'px 0 ' + (lastP ? 0 : 8) + 'px; font-family: Inter, sans-serif; font-size: 17px; font-weight: 700; line-height: 1.3; color: #141414;'
          : 'margin: 0 0 ' + (lastP ? 0 : 16) + 'px; font-family: Newsreader, Georgia, serif; font-size: 18px; line-height: 1.55; color: #1E1E1E;';
        return { style: style, runs: runs.map(function (r) {
          // Links read as links: ADN blue with an underline. Tapping one opens that story.
          var st = (r.b ? 'font-weight: 700;' : '') + (r.i ? ' font-style: italic;' : '');
          if (r.href) st += ' color: ' + LINK + '; text-decoration: underline; text-decoration-color: rgba(29,90,150,0.45); text-decoration-thickness: 1.5px; text-underline-offset: 3px;';
          return { t: r.t, href: r.href || '', link: !!r.href, plain: !r.href, style: st };
        }) };
      });
      cards.push({ head: j === 0, paras: paras, gap: j < m, img: j < m ? s.imgs[j] : null, author: false, au: NOAU });
    }
    // The author card: its own card right after the story, before The Rabbit Hole.
    if (s.author && s.author.people && s.author.people.length) {
      cards.push({ head: false, paras: [], gap: false, img: null, author: true, au: { label: s.author.label, people: s.author.people.map(function (pp, k) {
        return { name: pp.name, bio: pp.bio, hasBio: !!pp.bio, img: pp.img, hasImg: !!pp.img, org: pp.org, hasOrg: !!pp.org, page: pp.page, hasPage: !!pp.page,
          more: 'More by ' + pp.name, row: k ? 'margin-top: 16px; padding-top: 16px; border-top: 1px solid #E3E3E0;' : 'margin-top: 14px;' };
      }) } });
    }
    var photos = s.imgs.slice(0, Math.max(1, m)).map(function (im) {
      var P = self.photo(im, STILL, ''); P.src = im.src; P.cap = im.cap; return P;
    });
    var r = s.related || { head: 'Keep reading', items: [] }, why = {};
    r.items.forEach(function (it) { why[it.why] = true; });
    var deep = isHoleStory(s);
    var sub = why.link && why.topic ? 'From this story’s links, and more on the topic' : why.link ? 'Earlier coverage linked in this story' : why.topic ? (deep ? 'More on this topic' : 'More on this topic today') : deep ? r.head : 'Also on adn.com today';
    var D = { m: m, cards: cards, photos: photos, rel: { head: 'The Rabbit Hole', sub: sub, items: r.items.slice(0, 4) } };
    this.cache[s.id] = D;
    return D;
  }
  // open: how far the edition card's top travels to open a story (as when swiping up on the edition), and so
  // the length of the lead above every story's first card.
  tl() { return { open: this.geom().cardTop - S_TOP }; }
  // The story's heading, for the top of its first card.
  headOf(s, D) {
    var self = this, nPh = D.photos.length;
    return Object.assign({ kicker: s.kicker, title: s.title, dek: s.dek, hasDek: !!s.dek,
      byline: s.byline === 'Anchorage Daily News' ? 'Anchorage Daily News' : 'By ' + s.byline,
      meta: s.mins + ' min read' + (nPh ? ' · ' + nPh + (nPh === 1 ? ' photo' : ' photos') : ''),
      save: function () { self.toggleSave(s.id); }, clip: function () { self.toggleClip(s.id); } }, this.marks(s, true));
  }
  // Which of a story's photos is behind it: photo k once the middle of card k passes the middle of the screen.
  bgOf(D, L) {
    var k = 0;
    for (var j = 1; j < D.m; j++) { var Lj = L && L.segs[j]; if (Lj && Lj.top - this.state.sy + Lj.h / 2 < H / 2) k = j; }
    return k;
  }
  // How far photo k of the open story has zoomed out: z 0 is framed full-screen as before, 1 is the whole photo
  // (round 26). d: how far the card above's bottom is from where it sits when the gap is centered on the screen.
  zoomOf(s, D, L, k, sy) {
    var Lk = L && L.segs[k];
    if (!Lk || k >= D.m || !D.cards[k] || !D.cards[k].gap) return { z: 0, d: 1e5 };
    var b = Lk.top + Lk.h - sy, d = b - GAP_MID, far = HOLD / 2 + Z_D;
    // The lead photo: if the first card is short, the zoom starts no sooner than the story does.
    if (k === 0 && d > 0) far = Math.min(far, Math.max(HOLD / 2 + 60, Lk.top + Lk.h - this.tl().open - GAP_MID));
    // Whole from HOLD / 2 before the middle of the gap on: it stays that way as the reader reads on.
    return { z: d <= HOLD / 2 ? 1 : 1 - clamp((d - HOLD / 2) / (far - HOLD / 2), 0, 1), d: d };
  }
  // A caption's height: measured, or remembered from the last time the story was drawn.
  capHOf(s, L, k) { var C = L && L.caps[k], hc = this.hc[s.id]; return C ? C.h : (hc && hc.caps[k]) || 100; }
  // Where the whole photo sits once it has zoomed out: as large as fits, centered on black with its caption
  // CAP_GAP under it, between the card above and the next card (each GAP_MID on screen at the middle of the
  // gap). capT: the caption's top there. sp: the space between the card above and the caption, so that the
  // caption, rising with that card, gets there just as the photo is whole (round 27).
  wholeRect(s, D, L, k) {
    var c = D.cards[k], im = s.imgs[k] || {}, capS = c && c.img && (c.img.cap || c.img.credit) ? this.capHOf(s, L, k) + CAP_GAP : 0;
    var top = GAP_MID + WHOLE_PAD, room = H - 2 * top, w = im.w || 1600, h = im.h || 1067;
    var sc = Math.min(W / w, Math.max(80, room - capS) / h), y = top + (room - h * sc - capS) / 2, capT = Math.round(y + h * sc + CAP_GAP);
    return { x: (W - w * sc) / 2, y: y, w: w * sc, h: h * sc, capT: capT, sp: Math.max(200, capT - GAP_MID - HOLD / 2) };
  }
  zoomRect(F, T, e) { return { x: F.ox + (T.x - F.ox) * e, y: F.oy + (T.y - F.oy) * e, w: F.dw + (T.w - F.dw) * e, h: F.dh + (T.h - F.dh) * e }; }
  // The photo drawn at rect R: its frame, moved and scaled from its top left corner. A photo framed over a
  // blurred copy of itself loses its soft edges as it zooms out, so the whole picture ends sharp on black.
  zoomStyle(F, R, e) {
    var mask = '';
    if (!F.full && e < 0.999) {
      var top = F.oy > 0 ? 'transparent 0px, #000 ' + (46 * (1 - e)).toFixed(1) + 'px' : '#000 0px';
      var g = 'linear-gradient(180deg, ' + top + ', #000 calc(100% - ' + (90 * (1 - e)).toFixed(1) + 'px), transparent 100%)';
      mask = ' -webkit-mask-image: ' + g + '; mask-image: ' + g + ';';
    }
    return 'position: absolute; left: ' + F.ox.toFixed(1) + 'px; top: ' + F.oy.toFixed(1) + 'px; width: ' + F.dw.toFixed(1) + 'px; height: ' + F.dh.toFixed(1) + 'px; max-width: none; transform-origin: 0 0; will-change: transform;' + mask +
      ' transform: translate(' + (R.x - F.ox).toFixed(1) + 'px, ' + (R.y - F.oy).toFixed(1) + 'px) scale(' + (R.w / F.dw).toFixed(4) + ');';
  }
  // A gap whose middle is within CATCH of the screen's middle (and not already there).
  nearGap(L, sy) {
    var s = this.storyS();
    if (!s || !L) return null;
    var D = this.storyData(s);
    for (var k = 0; k < D.m; k++) { var Z = this.zoomOf(s, D, L, k, sy); if (Math.abs(Z.d) <= CATCH && Math.abs(Z.d) > 1.5) return { k: k, d: Z.d }; }
    return null;
  }
  // The reader stopped near the middle of a photo's gap: ease there, so the whole photo is there to look at.
  catchPhoto() {
    var el = this.scrollEl, st = this.state;
    if (!el || st.story === null || st.sph !== 'open' || st.sw || st.view || st.black) return;
    var L = st.lay && st.lay.stories[0], g = this.nearGap(L, el.scrollTop);
    if (g) this.scrollTo(el, el.scrollTop + g.d);
  }
  tapPhoto(k) {
    var st = this.state, s = this.storyS();
    if (!s || st.sph !== 'open' || st.sw || st.black || st.view || this.recentDrag()) return;
    var L = st.lay && st.lay.stories[0];
    if (!L || this.zoomOf(s, this.storyData(s), L, k, st.sy).z < TAP_AT) return;
    this.openView(k);
  }
  // The viewer. The caption band's height, from the caption's length (about 44 characters a line).
  bandH(im) { return 52 + Math.ceil((im.cap || '').length / 44) * 22 + (im.credit ? 20 : 0); }
  viewFit(im) {
    var w = im.w || 1600, h = im.h || 1067, avail = H - this.bandH(im) - VIEW_TOP - 12, sc = Math.min(W / w, Math.max(120, avail) / h);
    return { x: (W - w * sc) / 2, y: VIEW_TOP + (avail - h * sc) / 2, w: w * sc, h: h * sc };
  }
  viewIm() { var s = this.storyS(), v = this.state.view; return s && v ? s.imgs[v.k] : null; }
  openView(k) {
    var self = this, st = this.state, s = this.storyS(), D = this.storyData(s), L = st.lay.stories[0], im = s.imgs[k];
    var R = this.zoomRect(this.photoF(s, D, k), this.wholeRect(s, D, L, k), ease(this.zoomOf(s, D, L, k, st.sy).z)), V = this.viewFit(im);
    // It starts exactly where the photo is in the story, and grows to fit as the rest melts away.
    var from = { s: R.w / V.w, x: R.x - V.x, y: R.y - V.y };
    clearTimeout(this.settleT); cancelAnimationFrame(this.soRaf); this.vPts = {}; this.vTap = null;
    this.setState({ view: { k: k, ph: 'in', from: from, s: from.s, x: from.x, y: from.y, anim: false } });
    this.later(20, function () { var v = self.state.view; if (v && v.ph === 'in') self.setState({ view: Object.assign({}, v, { ph: 'open', s: 1, x: 0, y: 0, anim: true }) }); });
  }
  closeView() {
    var self = this, v = this.state.view;
    if (!v || v.ph === 'out') return;
    this.vPts = {};
    this.setState({ view: Object.assign({}, v, { ph: 'out', s: v.from.s, x: v.from.x, y: v.from.y, anim: true }) });
    this.later(VIEW_MS, function () { if (self.state.view && self.state.view.ph === 'out') self.setState({ view: null }); });
  }
  // Keep a zoomed photo covering the screen (no black showing at an edge it could fill); one that's smaller
  // than the screen stays centered where it fits.
  vClamp(o, V) {
    var w = V.w * o.s, h = V.h * o.s;
    o.x = w <= W ? (W - w) / 2 - V.x : clamp(o.x, W - w - V.x, -V.x);
    o.y = h <= H ? clamp(V.y + V.h / 2 - h / 2, 0, H - h) - V.y : clamp(o.y, H - h - V.y, -V.y);
    return o;
  }
  // Zoom by f about the point (cx, cy), keeping that point of the photo under it.
  vZoom(v, f, cx, cy) {
    var V = this.viewFit(this.viewIm()), s2 = clamp(v.s * f, 1, ZOOM_MAX), g = s2 / v.s;
    return this.vClamp({ s: s2, x: cx - V.x - g * (cx - V.x - v.x), y: cy - V.y - g * (cy - V.y - v.y) }, V);
  }
  // A pointer's position on the screen, in the board's own pixels (the canvas may show it scaled).
  vLocal(e) {
    var t = e.currentTarget, r = t && t.getBoundingClientRect ? t.getBoundingClientRect() : null, k = r && r.width ? W / r.width : 1;
    return r ? { x: (e.clientX - r.left) * k, y: (e.clientY - r.top) * k } : { x: e.clientX, y: e.clientY };
  }
  vDown(e) {
    var v = this.state.view;
    if (!v || v.ph !== 'open') return;
    var p = this.vLocal(e), id = String(e.pointerId == null ? 1 : e.pointerId), now = Date.now();
    this.vPts = this.vPts || {}; this.vPts[id] = p;
    if (Object.keys(this.vPts).length > 1) { this.vTap = null; return; }
    // A double tap (or double click) zooms in on that spot, or back out.
    if (this.vTap && now - this.vTap.t < 320 && Math.abs(p.x - this.vTap.x) < 30 && Math.abs(p.y - this.vTap.y) < 30) {
      this.vTap = null;
      var o = v.s > 1.05 ? this.vClamp({ s: 1, x: 0, y: 0 }, this.viewFit(this.viewIm())) : this.vZoom(v, 2.5, p.x, p.y);
      this.setState({ view: Object.assign({}, v, o, { anim: true }) });
      return;
    }
    this.vTap = { t: now, x: p.x, y: p.y };
  }
  vMove(e) {
    var v = this.state.view, id = String(e.pointerId == null ? 1 : e.pointerId);
    if (!v || v.ph !== 'open' || !this.vPts || !this.vPts[id]) return;
    var prev = this.vPts[id], p = this.vLocal(e), ids = Object.keys(this.vPts), o;
    this.vPts[id] = p;
    if (Math.abs(p.x - prev.x) + Math.abs(p.y - prev.y) > 3) this.vTap = null;
    if (ids.length >= 2) {
      // Pinching: zoom by the change in distance between the fingers, about where their midpoint was, then move
      // with it, so the spot between the fingers stays between them.
      var a = this.vPts[ids[0]], b = this.vPts[ids[1]], a0 = ids[0] === id ? prev : a, b0 = ids[1] === id ? prev : b;
      var d0 = Math.hypot(a0.x - b0.x, a0.y - b0.y), d1 = Math.hypot(a.x - b.x, a.y - b.y);
      var mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2, mx0 = (a0.x + b0.x) / 2, my0 = (a0.y + b0.y) / 2;
      o = this.vZoom(v, d0 > 1 ? d1 / d0 : 1, mx0, my0);
      o = this.vClamp({ s: o.s, x: o.x + mx - mx0, y: o.y + my - my0 }, this.viewFit(this.viewIm()));
    } else {
      if (v.s <= 1.001) return;
      o = this.vClamp({ s: v.s, x: v.x + p.x - prev.x, y: v.y + p.y - prev.y }, this.viewFit(this.viewIm()));
    }
    this.setState({ view: Object.assign({}, v, o, { anim: false }) });
  }
  vUp(e) {
    if (!this.vPts) return;
    delete this.vPts[String(e && e.pointerId != null ? e.pointerId : 1)];
  }
  // A trackpad pinch arrives as a wheel event with ctrlKey; a plain wheel or two-finger drag pans a zoomed photo.
  vWheel(e) {
    var v = this.state.view;
    if (!v || v.ph !== 'open') return;
    if (e.preventDefault) e.preventDefault();
    var p = this.vLocal(e), dy = e.deltaY * (e.deltaMode === 1 ? 16 : 1), dx = (e.deltaX || 0) * (e.deltaMode === 1 ? 16 : 1), o;
    if (e.ctrlKey) o = this.vZoom(v, Math.exp(-dy * 0.01), p.x, p.y);
    else if (v.s > 1.001) o = this.vClamp({ s: v.s, x: v.x - dx, y: v.y - dy }, this.viewFit(this.viewIm()));
    else return;
    this.setState({ view: Object.assign({}, v, o, { anim: false }) });
  }
  viewVals() {
    var self = this, v = this.state.view, im = this.viewIm();
    if (!v || !im) return NOVIEW;
    var V = this.viewFit(im), shown = v.ph === 'open', fade = 'opacity ' + VIEW_MS + 'ms ease';
    var tr = v.anim ? 'transform ' + VIEW_MS + 'ms cubic-bezier(0.2, 0.7, 0.2, 1)' : 'none';
    return { on: true,
      layer: 'position: absolute; inset: 0; z-index: 9; overflow: hidden; touch-action: none; cursor: ' + (v.s > 1.001 ? 'grab' : 'zoom-in') + ';',
      bg: 'position: absolute; inset: 0; background: #000000; opacity: ' + (shown ? 1 : 0) + '; transition: ' + fade + ';',
      img: 'position: absolute; left: ' + V.x.toFixed(1) + 'px; top: ' + V.y.toFixed(1) + 'px; width: ' + V.w.toFixed(1) + 'px; height: ' + V.h.toFixed(1) + 'px; max-width: none; transform-origin: 0 0; will-change: transform; transform: translate(' + v.x.toFixed(1) + 'px, ' + v.y.toFixed(1) + 'px) scale(' + v.s.toFixed(4) + '); transition: ' + tr + ';',
      src: im.src, alt: im.cap || '',
      band: 'position: absolute; left: 0; right: 0; bottom: 0; padding: 34px 20px 24px; background: linear-gradient(rgba(0,0,0,0), rgba(0,0,0,0.78) 34px, rgba(0,0,0,0.88)); pointer-events: none; opacity: ' + (shown ? 1 : 0) + '; transition: ' + fade + ';',
      cap: im.cap || '', hasCap: !!im.cap, credit: im.credit || '', hasCredit: !!im.credit,
      x: 'position: absolute; top: 16px; right: 16px; width: 38px; height: 38px; padding: 0; border-radius: 19px; border: 1px solid rgba(255,255,255,0.28); background: rgba(0,0,0,0.55); color: #FFFFFF; display: flex; align-items: center; justify-content: center; cursor: pointer; opacity: ' + (shown ? 1 : 0) + '; transition: ' + fade + ';',
      close: function () { self.closeView(); },
      down: function (e) { self.vDown(e); }, move: function (e) { self.vMove(e); }, up: function (e) { self.vUp(e); }, wheel: function (e) { self.vWheel(e); } };
  }
  // The story in its scrolling column: its cards, photo gaps and captions, then The Rabbit Hole, which
  // pauses, and room to scroll on to the edition. The lead is above it.
  chainStory(s, i, L, skin, fold) {
    var self = this, list = this.E(), sy = this.state.sy, D = this.storyData(s), open = this.tl().open;
    var refold = this.opt('refold', true), unfS = this.unfS;
    // In the lead, the story is drawn as its card stretching (see storyVals); its own first card is hidden
    // until that card has opened exactly where this one sits.
    var hideHead = sy < (L ? L.top - S_TOP : open);
    var cards = D.cards.map(function (c, j) {
      var Lj = L && L.segs[j], flat = CARD_BASE + ' ' + CARD_PAD, F = NOF, foldOn = false;
      if (j === 0 && hideHead) flat += ' visibility: hidden;';
      // Folded notes that stay open: once a card has opened it is drawn flat from then on.
      if (fold && Lj && Lj.h > 0 && !(!refold && unfS[s.id + ':c' + j])) {
        var top = Lj.top - sy, h = Lj.h, bot = top + h;
        var start = j === 0 ? Math.min(FOLD_START, S_TOP + h) : FOLD_START;
        if (j > 0 && !c.author && top > H - UNF_R && top < H + 40) {
          // Rising from the bottom: its first stretch arrives as a folded square and opens up.
          var UH = Math.min(h, UNF_R + 30);
          F = paperFold(1 - clamp((H - top) / UNF_R, 0, 1), 'bottom', S_W, UH, h, 0, CARD_PAD, RADIUS, true, UH >= h); foldOn = true;
          flat += ' clip-path: inset(' + UH + 'px 0 0 0);';
        } else if (refold && bot < start && bot > -60 && !(j === 0 && hideHead)) {
          // Near the top: what's left on screen folds down on itself, then in half again.
          var FH = Math.min(h, FOLD_START);
          F = paperFold(clamp((start - bot) / Math.max(60, start - FOLD_END), 0, 1), 'top', S_W, FH, h, h - FH, CARD_PAD, RADIUS, FH >= h, true); foldOn = true;
          flat += ' clip-path: inset(0 0 ' + FH + 'px 0);';
        }
      }
      var cap = NOCAP, sp = GAP_A;
      if (c.gap) {
        var Gp = L && L.gaps[j], C = L && L.caps[j], nx = L && L.segs[j + 1], Wr = self.wholeRect(s, D, L, j);
        // The caption rises with the card above, sp behind it, and stops right under the whole photo (round
        // 27), getting there just as the photo has finished zooming out. It's fully there until the next card's
        // top comes up to it, and gone once that card has covered about a third of it: the card rises over the
        // caption as the caption dissolves.
        var capH = self.capHOf(s, L, j), capTop = Wr.capT, next = nx ? nx.top - sy : 1e5;
        sp = Wr.sp;
        var lo = capTop + capH * 0.35, op = clamp((next - lo) / (capTop + capH + WHOLE_PAD - lo), 0, 1);
        var box = 'box-sizing: border-box; width: ' + CAP_W + 'px; ' + CAP_PAD + ' border-radius: ' + CAP_RADIUS + 'px; ' + skin.box;
        var CF = NOF, cOn = false;
        if (fold && Gp && C && !(!refold && unfS[s.id + ':p' + j])) {
          var nat = Gp.top + sp - sy, cu = clamp((H - nat) / (H - capTop), 0, 1);
          if (cu < 1 && nat < H + 20) { CF = paperFold(1 - cu, 'bottom', CAP_W, capH, capH, 0, CAP_PAD, CAP_RADIUS, true, true, skin.fold); cOn = true; box += ' visibility: hidden;'; }
        }
        cap = { text: c.img.cap, credit: c.img.credit, hasText: !!c.img.cap, show: !!(c.img.cap || c.img.credit),
          wrap: 'position: sticky; top: ' + capTop.toFixed(0) + 'px; z-index: 1; width: ' + CAP_W + 'px; opacity: ' + op.toFixed(3) + ';', box: box,
          textStyle: skin.text, creditStyle: skin.credit, foldOn: cOn, F: CF };
      }
      // Cards after a photo overlap the end of its gap (see OVER); the author card sits just below the story.
      var wrap = 'position: relative; z-index: 2;' + (c.author ? ' margin-top: 16px;' : j > 0 ? ' margin-top: -' + OVER + 'px;' : '');
      // The space after the caption, so the next card's top is GAP_TOTAL below this card's bottom
      // whatever the caption's height (measured, or remembered from the last time the story was drawn).
      var gapB = 'height: ' + Math.max(0, GAP_TOTAL - sp - self.capHOf(s, L, j) + OVER) + 'px;';
      // While the photo is whole, its gap (and caption) open it in the viewer.
      var whole = c.gap && L && self.zoomOf(s, D, L, j, sy).z >= TAP_AT;
      return { head: c.head, paras: c.paras, gap: c.gap, author: c.author, au: c.au, wrap: wrap, flat: flat, foldOn: foldOn, F: F, cap: cap, gapA: 'height: ' + sp + 'px;', gapB: gapB,
        gapStyle: 'position: relative;' + (whole ? ' cursor: zoom-in;' : ''), tapPhoto: c.gap ? function () { self.tapPhoto(j); } : noop };
    });
    // Related stories: the reporter's links, then same-topic stories, never this story or (down the rabbit hole)
    // the one the reader went down from. With none, what's next in the edition (or shelf) the reader came from.
    var st = this.state, hole = st.kind === 'hole', b = hole ? st.back[st.back.length - 1] : null, from = b ? b.list[b.idx] : null;
    var items = D.rel.items.filter(function (it) { return it.id !== s.id && !(from && it.id === from.id); }).slice(0, 3), rel;
    if (items.length) rel = { head: D.rel.head, sub: D.rel.sub, items: items };
    else {
      var src = hole ? b.list : list, i0 = hole ? b.idx : i;
      for (var q = 1; q < src.length && items.length < 3; q++) {
        var at = (i0 + q) % src.length, o = src[at];
        if (o.id !== s.id) items.push({ title: o.title, meta: o.kicker + ' · ' + o.mins + ' min read', href: o.link, id: o.id, idx: at });
      }
      rel = { head: 'The Rabbit Hole', sub: 'Nothing related on adn.com yet, so here’s what’s next in ' + placeName(hole ? b.kind : st.kind), items: items };
    }
    rel.items = rel.items.map(function (it) { return Object.assign({}, it, { go: function () { self.relTap(it); } }); });
    // The Rabbit Hole rests at T, centered on the screen (round 30, see rest); with PAUSE 0 it doesn't stick there.
    var EW = L && L.endwrap[0], EL = L && L.end[0], rhH = EL && EL.h ? EL.h : 380;
    var T = rhStop(rhH), rhTop = null;
    if (EW) { var natT = EW.top - sy; rhTop = natT > T ? natT : Math.min(T, natT + PAUSE); }
    var endFlat = CARD_BASE + ' ' + END_PAD, EF = NOF, eOn = false;
    if (rhTop !== null) {
      // The one thing in the app that folds (the owner, round 26; plain cards everywhere else). Coming up from
      // the bottom it arrives as a folded square and opens, left to right and then top to bottom; leaving, it
      // folds away at the top as the screen goes dark, putting the story away (round 22).
      var eb = rhTop + rhH;
      // A short one is all open by the time it stops (at T).
      var UR = Math.min(UNF_R, H - T);
      if (rhTop > H - UR && rhTop < H + 40) {
        var UH2 = Math.min(rhH, UNF_R + 30);
        EF = paperFold(1 - clamp((H - rhTop) / UR, 0, 1), 'bottom', S_W, UH2, rhH, 0, END_PAD, RADIUS, true, UH2 >= rhH); eOn = true;
        endFlat += ' clip-path: inset(' + UH2 + 'px 0 0 0);';
      } else if (eb < FOLD_START && eb > -60) {
        var FH2 = Math.min(rhH, FOLD_START);
        EF = paperFold(clamp((FOLD_START - eb) / Math.max(60, FOLD_START - FOLD_END), 0, 1), 'top', S_W, FH2, rhH, rhH - FH2, END_PAD, RADIUS, FH2 >= rhH, true); eOn = true;
        endFlat += ' clip-path: inset(0 0 ' + FH2 + 'px 0);';
      }
    }
    return Object.assign(this.headOf(s, D), { full: true, box: '', cards: cards,
      endGap: 'height: ' + END_GAP + 'px;', endwrap: 'position: relative;',
      end: { wrap: 'position: sticky; top: ' + T.toFixed(0) + 'px; z-index: 2;', flat: endFlat, foldOn: eOn, F: EF },
      pause: 'height: ' + PAUSE + 'px;', rel: rel,
      // Room to scroll on until The Rabbit Hole has left the screen and the reader is on the edition.
      after: 'height: ' + (H + 40) + 'px;' });
  }
  storyVals() {
    var self = this, st = this.state, list = this.E();
    var s = this.storyS();
    if (!s) return NOSV;
    var fold = this.opt('fold', false), D = this.storyData(s), sy = st.sy, ph = st.sph, open = this.tl().open;
    var skin = CAP_SKINS[this.opt('captionStyle', 'glass')] || CAP_SKINS.glass;
    var L = st.lay ? st.lay.stories[0] : null, E = L && L.endwrap[0];
    var chain = [this.chainStory(s, st.story, L, skin, fold)];
    // Behind it, the story's photos. Leaving the story they fade to black, BLACK_D before the edition.
    var tr = st.bgSnap ? 'none' : 'opacity 1.2s ease', bk = this.bgOf(D, L);
    var oOut = E ? 1 - clamp((sy - (E.top + E.h - BLACK_D - OUT_D)) / OUT_D, 0, 1) : 1;
    // Each photo zooms out in its gap to show the whole picture, and back in (round 26).
    var zooming = !!L && (ph === 'open' || ph === 'handoff'), lp = this.leadPose(s);
    var bgs = [{ wrap: 'position: absolute; inset: 0; opacity: ' + oOut.toFixed(3) + ';',
      photos: D.photos.map(function (P, k) {
        var o = Object.assign({}, P, { wrap: 'position: absolute; inset: 0; overflow: hidden; opacity: ' + (k === bk ? 1 : 0) + '; transition: ' + tr + ';' });
        // The lead photo exactly as it is on the edition (round 28).
        if (k === 0 && lp) o.style = self.photo(s.imgs[0], lp).style;
        var e = zooming ? ease(self.zoomOf(s, D, L, k, sy).z) : 0, PF = self.photoF(s, D, k);
        if (e > 0.0005) { o.style = self.zoomStyle(PF, self.zoomRect(PF, self.wholeRect(s, D, L, k), e), e); o.fillStyle = P.fillStyle + ' opacity: ' + (1 - e).toFixed(3) + ';'; }
        return o;
      }) }];
    // The window: the edition card stretching into the story. It plays as a story opens from the edition
    // (st.op), and, following the scroll, as the reader scrolls up into the lead, where the story folds
    // back into its card.
    var w = NOWIN, lead = L ? L.top - S_TOP : open;
    if (ph === 'drag' || ph === 'opening') w = this.winFor(s, D, st.op, 1, H + 40);
    else if (ph === 'open' && sy < lead) {
      var hh = L && L.segs[0] ? L.segs[0].h : H;
      w = this.winFor(s, D, clamp((sy - lead + open) / open, 0, 1), 1, Math.min(H + 40, S_TOP + hh));
    }
    // A sideways swipe: the column slides with the finger, the other story's photo (framed as on the
    // edition) fades in, and its edition card comes in from the side, arcing up and growing (unfolding, in
    // the folded versions) to where it sits on the edition.
    var sw = st.sw, inc = NOINC, ecards = [];
    if (sw) {
      var pp = clamp(Math.abs(sw.dx) / W, 0, 1);
      if (sw.s) {
        var sT = sw.s, im = sT.imgs[0], P0 = this.photo(im, sw.pose || STILL), arI = SW_REACH * (1 - pp), FI = this.edFold(sT.id, Math.min(arI, 1));
        inc = { on: true, photoWrap: 'position: absolute; inset: 0; overflow: hidden; opacity: ' + pp.toFixed(3) + ';',
          fill: P0.fill, fillStyle: P0.fillStyle, style: P0.style, src: im.src };
        ecards.push(Object.assign(this.edFields(sT, sw.home ? -1 : sw.to), { F: FI.F, tap: noop, style: this.edPose(arI, sw.dir, FI.folds, FI.F) + ' z-index: 3; pointer-events: none;' }));
      }
      if (w.on) w = Object.assign({}, w, { win: w.win + ' transform: translateX(' + sw.dx.toFixed(1) + 'px);' });
    }
    var isOpen = ph === 'open';
    return { on: true,
      layer: 'position: absolute; inset: 0; z-index: 5; overflow: hidden;' + (ph === 'handoff' ? ' opacity: 0; transition: opacity ' + HANDOFF_MS + 'ms ease; pointer-events: none;' :
        st.view ? ' opacity: ' + (st.view.ph === 'open' ? 0 : 1) + '; transition: opacity ' + VIEW_MS + 'ms ease; pointer-events: none;' : ''),
      bg: 'position: absolute; inset: 0; overflow: hidden; background: #000000; opacity: ' + clamp((st.op - 0.1) / 0.6, 0, 1).toFixed(3) + ';',
      bgs: bgs, inc: inc, ecards: ecards, w: w,
      scroll: 'position: absolute; inset: 0; overflow-x: hidden; overflow-y: ' + (st.rest ? 'hidden' : 'auto') + '; overscroll-behavior: contain; scrollbar-width: none; -webkit-overflow-scrolling: touch; touch-action: pan-y; user-select: none; -webkit-user-select: none; opacity: ' + (isOpen ? 1 : 0) + '; pointer-events: ' + (isOpen ? 'auto' : 'none') + ';' + (sw ? ' transform: translateX(' + sw.dx.toFixed(1) + 'px);' : ''),
      scrollRef: this.scrollRef,
      content: 'position: relative; padding: ' + (S_TOP + open) + 'px ' + S_SIDE + 'px 0;',
      onScroll: function (e) {
        var el = e.currentTarget;
        if (self.scrollRaf) return;
        self.scrollRaf = requestAnimationFrame(function () { self.scrollRaf = 0; self.measure(el); });
      },
      chain: chain };
  }
  scrollTo(el, to) {
    var self = this, y0 = el.scrollTop, t0 = null, dur = OPEN_MS * clamp(Math.abs(to - y0) / this.tl().open, 0.3, 1);
    cancelAnimationFrame(this.soRaf);
    function frame(now) {
      if (t0 === null) t0 = now;
      var k = Math.min(1, (now - t0) / dur);
      el.scrollTop = y0 + (to - y0) * ease(k); self.measure(el);
      if (k < 1 && self.state.story !== null) self.soRaf = requestAnimationFrame(frame);
    }
    this.soRaf = requestAnimationFrame(frame);
  }
  // The stretching card. At op 0 it is exactly the edition card; at op 1 exactly the story's first card.
  // Its top rises to S_TOP, it widens to S_W and its bottom runs down to bottom. Inside, the story's first
  // card is drawn at full width, scaled to the card's width and pinned to its top, so the headline stays at
  // the top and the article text is pulled up with it. The edition card's own text fades out over the first
  // part of the stretch, as the story's fades in.
  winFor(s, D, op, alpha, bottom) {
    var st = this.state, G = this.geom(), x0 = (W - CARD_W) / 2, y0 = G.cardTop, b0 = G.cardTop + G.cardH;
    var wl = x0 + (S_SIDE - x0) * op, ww = CARD_W + (S_W - CARD_W) * op, wt = y0 + (S_TOP - y0) * op, wb = b0 + (bottom - b0) * op;
    var kIn = clamp(op / 0.16, 0, 1);
    return Object.assign(this.headOf(s, D), { on: true, first: D.cards[0],
      win: 'position: absolute; left: ' + wl.toFixed(1) + 'px; top: ' + wt.toFixed(1) + 'px; width: ' + ww.toFixed(1) + 'px; height: ' + (wb - wt).toFixed(1) + 'px; overflow: hidden; border-radius: ' + RADIUS + 'px; background: ' + PAPER + '; color: #141414; box-shadow: 0 18px 40px rgba(0,0,0,0.3); pointer-events: none; opacity: ' + alpha.toFixed(3) + ';',
      winStory: 'position: absolute; left: 0; top: 0; width: ' + S_W + 'px; box-sizing: border-box; ' + CARD_PAD + ' transform-origin: 0 0; transform: scale(' + (ww / S_W).toFixed(4) + '); opacity: ' + kIn.toFixed(3) + ';',
      winEd: 'position: absolute; left: 0; top: 0; width: ' + CARD_W + 'px; height: ' + G.cardH + 'px; box-sizing: border-box; padding: 18px 18px 16px; display: flex; flex-direction: column; opacity: ' + (1 - kIn).toFixed(3) + ';',
      ed: Object.assign({ kicker: s.kicker, title: s.title, dek: s.dek, showDek: this.opt('showDek', true),
        meta: s.mins + ' min read · ' + s.nphotos + (s.nphotos === 1 ? ' photo' : ' photos') }, this.marks(s)) });
  }
  renderVals() {
    var self = this, st = this.state, list = this.E(), N = list.length;
    var tr = this.opt('transition', 'fade');
    var showDek = this.opt('showDek', true);
    var fold = this.opt('fold', false), refold = this.opt('refold', true);
    var reading = st.story !== null, mastOpt = this.opt('masthead', 'current');
    var cur = list[st.idx], dir = st.to === null ? 1 : (st.to > st.idx ? 1 : -1);
    var curImgs = [];
    if (cur) cur.imgs.forEach(function (im, k) {
      var pose = st.poses[k] || self.pose(st.idx, k);
      var vis = k === st.photo;
      var tt = st.snap === k ? 'none' : 'transform ' + DRIFT_MS + 'ms linear';
      var P = self.photo(im, pose, ' transition: ' + tt + ';');
      P.src = im.src; P.cap = im.cap;
      P.wrap = 'position: absolute; inset: 0; overflow: hidden; opacity: ' + (vis && st.imgWait !== cur.id ? 1 : 0) + '; transition: ' + (st.blackSnap ? 'none' : 'opacity 1.6s ease') + ';';
      curImgs.push(P);
    });
    var L = this.layerStyles(tr, st.p, dir, st.dragging);
    var inS = st.to !== null ? list[st.to] : null;
    var inImg = inS && st.inPose ? Object.assign(this.photo(inS.imgs[0], st.inPose), { src: inS.imgs[0].src }) : { src: '', style: '', fill: false, fillStyle: '' };
    var curLayer = L.cur + (cur ? '' : ' background: #0B0B0B;');
    var inLayer = L.inc + ' background: #0B0B0B;';
    var G = this.geom(), cardH = G.cardH, cardTop = G.cardTop;
    var cards = [], idle = st.to === null && !st.dragging && !reading;
    for (var i = Math.max(0, st.idx - 2); i <= Math.min(N, st.idx + 2); i++) {
      if (i >= N && st.kind === 'hole') continue;
      var rel = (i - st.idx) + st.dx / W, ar = Math.abs(rel), t = Math.min(ar, 1), sg = rel < 0 ? -1 : 1;
      // Folded notes that stay open (refold off): a card that has been opened stays open, with faint
      // creases, and waits at the edge as a small open card, like the plain version.
      var P = this.edFold(i < N ? list[i].id : 'end' + st.ed, t), F = P.F;
      var tappable = idle && (i === st.idx || ar === 1);
      var style = this.edPose(ar, sg, P.folds, F) + ' z-index: ' + (50 - Math.round(ar * 10)) + '; cursor: ' + (i !== st.idx && tappable ? 'pointer' : 'auto') + '; pointer-events: ' + (tappable ? 'auto' : 'none') + ';';
      var tap = (function (i) { return function () { if (self.recentDrag()) return; if (i > self.state.idx) self.go(1); else if (i < self.state.idx) self.go(-1); }; })(i);
      var base = { style: style, F: F, showDek: showDek, tap: tap };
      if (i < N) {
        cards.push(Object.assign(base, this.edFields(list[i], i)));
      } else {
        cards.push(Object.assign(base, { isStory: false, isEnd: true }));
      }
    }
    var end = this.endCard(), kind = st.kind;
    // The masthead's links (round 23: in place of the count of saved stories): the Saved Edition and the Clippings Edition
    // from the edition; from either of those, the way back and the other one.
    var link = function (label, icon, fn) { return { label: label, bm: icon === 'bm', clip: icon === 'clip', back: icon === 'back',
      go: function () { var q = self.state; if (q.story === null && !q.black && q.to === null && !self.recentDrag()) fn(); } }; };
    var toSaved = link('Saved Edition', 'bm', function () { self.openShelf('saved'); }), toClips = link('Clippings Edition', 'clip', function () { self.openShelf('clips'); });
    var home = link('Today’s edition', 'back', function () { self.goBack(); });
    var links = kind === 'main' ? [toSaved, toClips] : kind === 'saved' ? [home, toClips] : kind === 'clips' ? [home, toSaved] : [];
    var nStories = function (n) { return n + (n === 1 ? ' story' : ' stories'); };
    var segs = list.map(function (s, i) {
      var c = i === st.idx ? 'rgba(255,255,255,0.85)' : st.saved[s.id] ? 'rgba(226,182,91,0.75)' : (st.passed[s.id] || i < st.idx) ? 'rgba(255,255,255,0.4)' : 'rgba(255,255,255,0.16)';
      return { style: 'flex: 1; height: 2px; border-radius: 1px; background: ' + c + '; transition: background 600ms ease;' };
    });
    var sv = this.storyVals();
    // While a story opens or closes, the masthead blurs away and the edition's cards and progress line
    // fade, all following the stretch.
    var k = reading ? clamp(st.op / 0.5, 0, 1) : 0, fade = reading ? 1 - clamp(st.op / 0.2, 0, 1) : 1;
    return {
      // One gesture handler for the edition: sideways moves between stories, upward opens the one in front.
      down: function (e) {
        if (self.state.view) return;
        if (self.state.story !== null) {
          // If the page didn't hand over the column (see scrollRef), find it from here.
          if (!self.scrollEl && e.currentTarget && e.currentTarget.querySelector) { self.scrollEl = e.currentTarget.querySelector('.adn-scroll'); self.placeTop(); }
          self.storyDown(e); return;
        }
        if (self.state.to !== null) return;
        self.startX = e.clientX; self.startY = e.clientY; self.axis = null; self.moved = false; self.vy = 0; self.lastY = e.clientY; self.lastT = Date.now();
      },
      move: function (e) {
        if (self.state.view) return;
        if (self.swX !== null) { self.storyMove(e); return; }
        if (self.startX === null) return;
        var dx = e.clientX - self.startX, dy = e.clientY - self.startY, now = Date.now();
        if (now > self.lastT) { self.vy = (e.clientY - self.lastY) / (now - self.lastT); self.lastY = e.clientY; self.lastT = now; }
        if (!self.axis) {
          if (Math.max(Math.abs(dx), Math.abs(dy)) < 8) return;
          self.axis = Math.abs(dy) > Math.abs(dx) ? 'y' : 'x';
          // Only an upward swipe on a story card opens it.
          if (self.axis === 'y' && (dy > 0 || self.state.idx >= N)) { self.startX = null; return; }
          // Down the rabbit hole there are no other stories on the edition to swipe to.
          if (self.axis === 'x' && self.state.kind === 'hole') { self.startX = null; return; }
          self.moved = true;
        }
        if (self.axis === 'y') { self.dragOpen(-dy); return; }
        var to = dx < 0 ? st.idx + 1 : st.idx - 1;
        if (to < 0 || to > N) { self.setState({ dragging: true, dx: dx * 0.25, p: 0 }); return; }
        var ch = { dragging: true, dx: dx, to: to, p: clamp(Math.abs(dx) / W, 0, 1) };
        if (st.to !== to) ch.inPose = self.pose(to, 0);
        self.setState(ch);
      },
      up: function () {
        if (self.state.view) return;
        if (self.swX !== null) { self.storyUp(); return; }
        if (self.startX === null) return;
        self.startX = null;
        if (!self.moved) return;
        self.dragEnd = Date.now();
        if (self.axis === 'y') { self.releaseOpen(self.vy < -0.6); return; }
        var s2 = self.state;
        if (s2.to !== null && s2.p > 0.3) { self.commit(s2.to, false); }
        else if (s2.to !== null || s2.dx !== 0) { self.snapBack(); }
      },
      wheel: function (e) { self.edWheel(e); },
      // The masthead: as it is, or with the app's name, Editions, set apart from the paper's (Tweak: masthead).
      mast: { adn: mastOpt === 'current', short: mastOpt === 'adn-editions', long: mastOpt === 'full-editions', twoCol: mastOpt !== 'full-editions' },
      curLayerStyle: curLayer, curImgs: curImgs,
      hasIncoming: st.to !== null, inLayerStyle: inLayer, inIsStory: !!inS, inImg: inImg,
      edLabel: kind === 'saved' ? 'Saved Edition · ' + nStories(N) : kind === 'clips' ? 'Clippings Edition · ' + nStories(N) : kind === 'hole' ? 'Down the rabbit hole' :
        'Thursday, Dec. 3 · ' + (st.ed === 0 ? 'Morning edition' : 'Edition ' + (st.ed + 1)),
      rootStyle: 'width: 390px; height: 844px; position: relative; overflow: hidden; background: #000000; font-family: Inter, system-ui, sans-serif; color: #FFFFFF; user-select: none; -webkit-user-select: none; touch-action: ' + (reading ? 'pan-y' : 'none') + ';',
      mastStyle: 'position: absolute; left: 20px; right: 16px; top: 22px; display: flex; align-items: flex-start; justify-content: space-between; text-shadow: 0 1px 6px rgba(0,0,0,0.5); filter: blur(' + (10 * k).toFixed(2) + 'px); opacity: ' + (1 - k).toFixed(3) + ';',
      counter: kind === 'hole' ? '' : st.idx < N ? (st.idx + 1) + ' of ' + N : N ? 'Done' : '', links: links,
      showProgress: this.opt('progressBar', true) && kind !== 'hole', segs: segs,
      progStyle: 'position: absolute; left: 24px; right: 24px; bottom: 14px; display: flex; gap: 3px; opacity: ' + fade.toFixed(3) + ';',
      cardsLayer: 'position: absolute; inset: 0; z-index: 1; pointer-events: none; opacity: ' + fade.toFixed(3) + ';',
      cards: cards, end: end,
      toast: st.toast, sv: sv, vw: this.viewVals(),
      blackStyle: 'position: absolute; inset: 0; z-index: 10; background: #000000; pointer-events: ' + (st.black ? 'auto' : 'none') + '; opacity: ' + st.black + '; transition: ' + (st.blackSnap ? 'none' : 'opacity ' + DUR + 'ms ease') + ';'
    };
  }
  restart() { this.setState({ idx: 0, photo: 0, prevPhoto: -1, poses: [this.pose(0, 0)], unf: this.markUnf(0) }); }
}
