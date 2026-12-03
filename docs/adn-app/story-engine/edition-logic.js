var EDITIONS = __DATA__;
var W = 390, H = 844, SPACING = 264, CARD_W = 244, DUR = 460, ROTATE_MS = 8000, DRIFT_MS = 9000, A_MAX = 174, B_MAX = 177;
// Folded notes wait at the screen edges at this size; a full swipe or tap plays over SLOW_MS.
var ARC_DROP = 58, FOLD_SCALE = 0.56, PLAIN_SCALE = 0.38, EDGE = 8, SLOW_MS = 1700, FAST_MS = 1000;
var SIDE = W - EDGE - (CARD_W / 4) * FOLD_SCALE - W / 2, PLAIN_SIDE = W - EDGE - (CARD_W / 2) * PLAIN_SCALE - W / 2;
// Story mode: the open story is a column of white cards over its photos, S_SIDE in from each edge.
var S_TOP = 56, S_SIDE = 14, S_W = W - 2 * S_SIDE;
// Each photo gets a gap where it shows on its own. Its caption, in a card as wide as the story cards,
// follows the card above up the screen GAP_A behind it and freezes with its bottom CAP_BOTTOM above the
// bottom of the screen. The next card starts coming up from the bottom when the card above has NEXT_AT
// pixels left on screen (the owner's mark, round 13), and slides over the caption as it fades. To let it
// slide over rather than push the frozen (sticky) caption up, the next card overlaps the end of the
// photo's gap by OVER pixels.
var CAP_Y = 548, CAP_BOTTOM = 60, CAP_W = S_W, GAP_A = 480, NEXT_AT = 80, OVER = 260;
// The author card sits 16 px below the story; The Rabbit Hole a little further below that, END_GAP (round 15).
var END_GAP = 28;
// From the bottom of one card to the top of the next: the whole screen less NEXT_AT.
var GAP_TOTAL = H - NEXT_AT;
// Between stories (rounds 14 and 16), the story column keeps going into the next story in the edition. The
// Rabbit Hole stops once it is all on screen, its bottom CAP_BOTTOM above the bottom of the screen like a
// caption, and holds there for PAUSE pixels of scrolling. Then it scrolls on up. When its bottom is RH_FADE_B
// from the top, the photo starts fading to black (over OUT_D pixels of scrolling); the screen stays black for
// BLACK_D while the card leaves; then the next story's photo fades in over IN_D with its edition card low on
// the screen, as on the edition (the owner's request, round 16). After HOLD more, scrolling opens that card
// into the story the way swiping up on the edition does: its top follows the scroll up to S_TOP. After the
// last story, the same fade brings in the end-of-edition card. (Distances in tl().)
var PAUSE = 240, OUT_D = 300, BLACK_D = 160, IN_D = 200, HOLD = 160, RH_FADE_B = 500;
// Editions (round 16): each starts with the reader's saved stories (any not opened yet), then new stories
// recommended for them, EDITION_SIZE in all. The mockup recommends today's stories in order (EDITIONS[1]);
// onboarding will drive this. The owner will move the size up or down with engagement.
var EDITION_SIZE = 8;
// Folded notes: the creases of an open card, and the fainter ones of the version that stays open (round 16).
var CREASE = 0.09, CREASE_FAINT = 0.035;
// Sideways swipes in a story move to the next or previous story, at any point in it (round 17; in round 14,
// only once its text had ended). Letting go past SWIPE_AT of the screen's width, or flicking, finishes it.
// The other story comes in as its edition card, from SW_REACH steps out, arcing in and growing (unfolding,
// in the folded versions) like a card on the edition. Every story starts the same way, however the reader
// got there (the owner's rule, round 17): its photo, with its edition card low on the screen. After a
// swipe the column starts with tl().open of scrolling above the story, and scrolling opens the card.
var SWIPE_MS = 420, SWIPE_AT = 0.3, SW_REACH = 1.5;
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
// Story photos are framed for the window above the lower third of the screen, and do not move.
var STORY_G = { cardTop: CAP_Y, cardH: 100, blurEdge: 'middle', winTop: 44 };
var PAPER = '#FAFAF8', CARD_PAD = 'padding: 24px 22px 26px;', CAP_PAD = 'padding: 14px 17px 15px;', END_PAD = 'padding: 18px 20px 6px;';
var CARD_BASE = 'position: relative; box-sizing: border-box; border-radius: ' + RADIUS + 'px; background: ' + PAPER + '; color: #141414; box-shadow: 0 18px 40px rgba(0,0,0,0.3);';
var STILL = { s: 1, x: 0, y: 0, h: 0 };
var NOF = { box: '', shadow: '', left: '', right: '', lt: [], rt: [] };
var NOCAP = { text: '', credit: '', hasText: false, show: false, wrap: '', box: '', textStyle: '', creditStyle: '', foldOn: false, F: NOF };
var NOAU = { label: '', people: [] };
function noop() {}
var NOHEAD = { kicker: '', title: '', dek: '', hasDek: false, byline: '', meta: '', saveLabel: '', save: noop };
var NOFIRST = { head: true, paras: [], author: false, au: NOAU };
var NOEND = { wrap: '', flat: '', foldOn: false, F: NOF };
var NOCS = Object.assign({ full: false, box: '', cards: [], endGap: '', endwrap: '', end: NOEND, pause: '', rel: { head: '', sub: '', items: [] }, link: '', after: '' }, NOHEAD);
var NOINC = { on: false, photoWrap: '', fill: false, fillStyle: '', style: '', src: '' };
var NOWIN = Object.assign({ on: false, first: NOFIRST, win: '', winStory: '', winEd: '', ed: { kicker: '', title: '', dek: '', showDek: false, carried: false, badge: '', meta: '', saveLabel: '' } }, NOHEAD);
var NOENDC = { on: false, style: '', e: { kicker: '', title: '', text: '', primary: '', primarySub: '', hasSub: false, doPrimary: noop, secondary: '', doSecondary: noop } };
var NOSV = { on: false, bg: '', bgs: [], inc: NOINC, ecards: [], w: NOWIN, endc: NOENDC, scroll: '', content: '', onScroll: noop, tap: noop, chain: [], gapA: '', closeStyle: '', close: noop };
function easeOut(k) { return 1 - Math.pow(1 - k, 3); }
function ease(k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
function findIdx(list, id) { for (var k = 0; k < list.length; k++) if (list[k].id === id) return k; return -1; }
// Automatic framing. Each photo carries a region of interest (people, or the salient part of a scene)
// found by the analysis step. The photo is scaled and placed so that region sits in the open window
// between the masthead and the story card. If filling the whole screen would crop the region, the photo
// is shown larger than the window but not full-screen, over a blurred, darkened copy of itself.
var WIN_TOP = 84;
function frameFor(im, G) {
  var cardTop = G.cardTop;
  var w = im.w || 1600, h = im.h || 1067, r = im.roi || [0.15, 0.15, 0.85, 0.85];
  var wy0 = G.winTop || WIN_TOP, wy1 = cardTop - 14, winH = wy1 - wy0;
  // Where the sharp photo gives way to the blur: the top of the card, or halfway down it.
  var edge = G.blurEdge === 'middle' ? cardTop + G.cardH / 2 : cardTop;
  var topReq = wy0 - 20, botReq = edge + 45;
  var rw = (r[2] - r[0]) * w, rh = (r[3] - r[1]) * h;
  var sCover = Math.max(W / w, H / h), sFit = Math.min(W * 0.94 / rw, winH * 0.94 / rh), sFloor = Math.max(W / w, (botReq - topReq) / h);
  // Judgement: textures (a city from the air, a crowd) fill the screen; so does any photo that would
  // only lose a sliver by filling. Everything else keeps its region of interest in view.
  var s = (im.fill || sFit >= sCover * 0.85) ? sCover : Math.max(sFit, sFloor);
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
    var saved = {}, self0 = this;
    EDITIONS[0].forEach(function (s) { if (s.carried) saved[s.id] = true; });
    // A board can open straight into a story, or start at the end of the edition.
    var id = this.opt('openStory', 'none'), ed = 0, list = EDITIONS[0], idx = 0, story = null, opened = {};
    if (id && id !== 'none') {
      var k = findIdx(EDITIONS[0], id);
      if (k < 0) { k = findIdx(EDITIONS[1], id); if (k >= 0) { ed = 1; list = EDITIONS[1]; } }
      if (k >= 0) { idx = k; story = k; opened[id] = true; }
    }
    if (story === null && this.opt('startAt', 'first') === 'end') idx = list.length;
    this.state = { ed: ed, list: list, idx: idx, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, poses: [],
      inPose: null, saved: saved, passed: {}, opened: opened, toast: '', black: 0,
      story: story, sph: story === null ? null : 'open', op: story === null ? 0 : 1, sy: 0, lay: null,
      chain0: story === null ? 0 : story, chainEnd: story === null ? 0 : Math.min(list.length - 1, story + 1), sw: null, bgSnap: false,
      unf: {}, shown: {}, lead: 0 };
    if (ed === 1) EDITIONS[1].forEach(function (s) { self0.state.shown[s.id] = true; });
    this.state.unf = this.markUnf(idx);
    this.state.poses = [this.pose(idx, 0)];
    this.startX = null; this.swX = null;
    // Measured sizes the story layout depends on (caption heights, a story's whole height), by story.
    this.hc = {};
    // Folded notes that stay open: the story cards and captions that have opened, by story.
    this.unfS = {};
    this.timers = [];
  }
  componentDidMount() {
    var self = this;
    this.kick = setTimeout(function () { self.step(); }, 60);
    this.driftTimer = setInterval(function () { self.step(); }, DRIFT_MS);
    this.rotTimer = setInterval(function () { self.rotate(); }, ROTATE_MS);
  }
  componentWillUnmount() {
    clearTimeout(this.kick); clearInterval(this.driftTimer); clearInterval(this.rotTimer); clearTimeout(this.toastT);
    cancelAnimationFrame(this.raf); cancelAnimationFrame(this.scrollRaf); cancelAnimationFrame(this.opRaf); cancelAnimationFrame(this.swRaf); cancelAnimationFrame(this.soRaf); this.timers.forEach(clearTimeout);
  }
  later(ms, fn) { this.timers.push(setTimeout(fn, ms)); }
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
    poses[st.photo] = this.pose(st.idx, st.photo, poses[st.photo]);
    this.setState({ poses: poses });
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
  toggleSave(id) {
    var saved = Object.assign({}, this.state.saved);
    if (saved[id]) { delete saved[id]; this.showToast('Removed from saved'); }
    else { saved[id] = true; this.showToast('Saved. It will lead your next edition.'); }
    this.setState({ saved: saved });
  }
  // Saved stories the reader hasn't opened yet. They lead the next edition.
  carry() {
    var st = this.state, seen = {};
    return EDITIONS[0].concat(EDITIONS[1]).filter(function (s) { var ok = st.saved[s.id] && !st.opened[s.id] && !seen[s.id]; seen[s.id] = true; return ok; })
      .map(function (s) { return Object.assign({}, s, { carried: true, badge: 'You saved this' }); });
  }
  // New stories not yet in an edition, in the order they are recommended.
  fresh() {
    var st = this.state;
    return EDITIONS[1].filter(function (s) { return !st.shown[s.id]; });
  }
  // The next edition: saved stories first, then new ones, EDITION_SIZE in all.
  nextEdition() {
    var c = this.carry().slice(0, EDITION_SIZE), f = this.fresh().slice(0, EDITION_SIZE - c.length);
    return { saved: c, fresh: f, list: c.concat(f) };
  }
  switchEdition(ed, list, toast, extra) {
    var self = this;
    this.setState({ black: 1 });
    this.later(DUR, function () {
      self.setState(Object.assign({ ed: ed, list: list, idx: 0, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, passed: {}, inPose: null, poses: [self.poseOf(list[0], 0)], snap: 0,
        unf: self.markUnf(0, list, ed) }, extra || {}));
      self.later(80, function () { self.setState({ black: 0, snap: -1 }); self.step(); if (toast) self.showToast(toast); });
    });
  }
  loadNext() {
    var N = this.nextEdition(), shown = Object.assign({}, this.state.shown), nc = N.saved.length;
    N.fresh.forEach(function (s) { shown[s.id] = true; });
    this.switchEdition(this.state.ed + 1, N.list, nc ? 'Your ' + nc + ' saved ' + (nc === 1 ? 'story leads' : 'stories lead') + ' this edition' : N.fresh.length + ' new stories', { shown: shown });
  }
  backToMorning() { this.switchEdition(0, EDITIONS[0], 'Back to the morning edition', { shown: {} }); }
  // The end of the edition: caught up, with the choice to keep going. The same card ends the edition's
  // swipe and the story column (round 16).
  endCard(inStory) {
    var self = this, st = this.state, N = this.n(), nCarry = this.carry().length, X = this.nextEdition();
    var act = function (fn) { return inStory ? function () { self.fromStory(fn); } : fn; };
    var restart = act(function () { self.restart(); }), next = act(function () { self.loadNext(); }), morning = act(function () { self.backToMorning(); });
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
  // From the end card in a story: fade to black, close the story, then do what was asked on the edition.
  fromStory(fn) {
    var self = this;
    if (this.state.black) return;
    this.setState({ black: 1 });
    this.later(DUR, function () {
      self.setState({ story: null, sph: null, op: 0, lay: null, sy: 0, sw: null, lead: 0 });
      fn();
      self.later(DUR + 120, function () { if (self.state.black && self.state.story === null) self.setState({ black: 0 }); });
    });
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
    this.tweenOp(1, OPEN_MS, fn, function () { self.setState({ sph: 'open', op: 1 }); });
  }
  openStory(i) {
    if (!this.E()[i] || this.state.story !== null || this.recentDrag()) return;
    this.setState({ story: i, chain0: i, chainEnd: Math.min(this.n() - 1, i + 1), sph: 'opening', op: 0, sy: 0, lay: null, sw: null, lead: 0 });
    this.finishOpen(ease);
  }
  // Swiping up on the edition pulls the story open under the finger.
  dragOpen(dist) {
    var st = this.state, op = clamp(dist / (this.geom().cardTop - S_TOP), 0, 1);
    if (st.story === null) this.setState({ story: st.idx, chain0: st.idx, chainEnd: Math.min(this.n() - 1, st.idx + 1), sph: 'drag', op: op, sy: 0, lay: null, sw: null, lead: 0 });
    else this.setState({ op: op });
  }
  releaseOpen(flick) {
    var self = this;
    if (this.state.story === null) return;
    if (this.state.op > 0.22 || flick) this.finishOpen(easeOut);
    else this.tweenOp(0, 500, easeOut, function () { self.setState({ story: null, sph: null, op: 0 }); });
  }
  // Closing: the story fades back to its top in the stretched card, which shrinks back into the edition.
  // "Next story" then swipes the edition on to the next card.
  closeStory(next) {
    var self = this;
    if (this.state.sph !== 'open') return;
    this.setState({ sph: 'leaving', op: this.cw && this.cw.on ? this.cw.op : 1 });
    this.later(220, function () {
      self.setState({ sph: 'closing' });
      self.tweenOp(0, CLOSE_MS, ease, function () {
        self.setState({ story: null, sph: null, op: 0, lay: null, sy: 0, sw: null, lead: 0 });
        if (next) self.later(200, function () { self.go(1); });
      });
    });
  }
  // A drag that ends on a button shouldn't also press it.
  recentDrag() { return Date.now() - (this.dragEnd || 0) < 350; }
  // Where each story, card, gap and caption sits in the scrolling column, read from the page on every
  // scroll frame. The story whose first card has come on screen is the one being read.
  measure(el) {
    this.scrollEl = el;
    var st = this.state, list = this.E(), ss = el.querySelectorAll('[data-role="story"]'), stories = [];
    function q(root, sel) { var out = [], ns = root.querySelectorAll(sel); for (var k = 0; k < ns.length; k++) out.push({ top: ns[k].offsetTop, h: ns[k].offsetHeight }); return out; }
    for (var k = 0; k < ss.length; k++) {
      var S = ss[k], L = { top: S.offsetTop, h: S.getBoundingClientRect().height, segs: q(S, '[data-role="seg"]'), gaps: q(S, '[data-role="gap"]'),
        caps: q(S, '[data-role="capbox"]'), endwrap: q(S, '[data-role="endwrap"]'), end: q(S, '[data-role="end"]') };
      stories.push(L);
      var sk = list[st.chain0 + k];
      if (sk && L.segs.length) this.hc[sk.id] = { caps: L.caps.map(function (c) { return c.h; }), h: L.h };
    }
    var sy = el.scrollTop, ch = { sy: sy, lay: { stories: stories } }, active = st.chain0, T = this.tl();
    // The next story is the one being read once its photo starts fading in.
    for (var k2 = 1; k2 < stories.length; k2++) if (sy >= stories[k2].top - S_TOP - T.open - HOLD - IN_D) active = st.chain0 + k2;
    if (this.opt('fold', false) && !this.opt('refold', true)) this.markOpened(stories, sy);
    if (st.story !== null && st.sph === 'open' && active !== st.story) Object.assign(ch, this.enterStory(active));
    this.setState(ch);
    // The first time a reader scrolls into a story, say that they can swipe to the others.
    var now = Object.assign({}, st, ch);
    if (!this.hinted && now.story !== null && now.sph === 'open' && sy > (now.lead || 0) + 300) {
      this.hinted = true;
      var hasNext = now.story < list.length - 1, hasPrev = now.story > 0;
      this.showToast(hasNext && hasPrev ? 'Swipe left for the next story, right for the previous one' : hasNext ? 'Swipe left for the next story' : 'Swipe right for the previous story');
    }
  }
  // Folded notes that stay open: a card counts as open once it has risen UNF_R up the screen (fully
  // unfolded), a caption once it has reached its stop. From then on they are drawn flat.
  markOpened(stories, sy) {
    var self = this, list = this.E(), c0 = this.state.chain0;
    stories.forEach(function (L, k) {
      var s = list[c0 + k];
      if (!s || !L.segs.length) return;
      self.storyData(s).cards.forEach(function (c, j) {
        var Lj = L.segs[j];
        if (Lj && j > 0 && Lj.top - sy <= H - UNF_R) self.unfS[s.id + ':c' + j] = true;
        var Gp = L.gaps[j], C = L.caps[j];
        if (c.gap && Gp && C && Gp.top + GAP_A - sy <= H - CAP_BOTTOM - C.h) self.unfS[s.id + ':p' + j] = true;
      });
    });
  }
  // Moving into another story in the column: the edition behind follows, so closing lands on its card.
  enterStory(i) {
    var st = this.state, list = this.E(), s = list[i];
    var opened = Object.assign({}, st.opened), passed = Object.assign({}, st.passed);
    opened[s.id] = true;
    if (st.story !== null && i > st.story) for (var k = st.story; k < i; k++) passed[list[k].id] = true;
    return { story: i, idx: i, photo: 0, prevPhoto: -1, poses: [this.pose(i, 0)], opened: opened, passed: passed, unf: this.markUnf(i),
      chainEnd: Math.max(st.chainEnd, Math.min(list.length - 1, i + 1)) };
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
    var dir = dx < 0 ? 1 : -1, to = this.state.story + dir;
    if (to < 0 || to >= this.n()) this.setState({ sw: { to: null, dir: dir, dx: dx * 0.25 } });
    else this.setState({ sw: { to: to, dir: dir, dx: dx } });
  }
  storyUp() {
    var sw = this.state.sw;
    this.swX = null;
    if (!sw) return;
    this.dragEnd = Date.now();
    var flick = Math.abs(this.swV) > 0.5 && (this.swV < 0 ? 1 : -1) === sw.dir;
    if (sw.to !== null && (Math.abs(sw.dx) > W * SWIPE_AT || flick)) this.swipeTo(sw);
    else this.swTween(0, function (self) { self.setState({ sw: null }); });
  }
  // In the folded versions, a card that unfolds as it comes in takes longer, as on the edition (SLOW_MS).
  swTween(toDx, done) {
    var self = this, sw = this.state.sw, d0 = sw.dx, t0 = null, sT = sw.to !== null ? this.E()[sw.to] : null;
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
  // Once the other story's edition card is in the middle, the column becomes that story, with the lead
  // (the opening's length) above it: the card waits low on the screen exactly where it landed, and
  // scrolling opens it, as swiping up does on the edition. The old column is off screen when it is reset.
  swipeTo(sw) {
    var to = sw.to;
    this.swTween(-sw.dir * W, function (self) {
      if (self.scrollEl) self.scrollEl.scrollTop = 0;
      self.setState(Object.assign(self.enterStory(to), { chain0: to, chainEnd: Math.min(self.n() - 1, to + 1), sw: null, sy: 0, lay: null, bgSnap: true, lead: self.tl().open }));
      self.later(40, function () { if (self.scrollEl) self.measure(self.scrollEl); });
      self.later(90, function () { self.setState({ bgSnap: false }); });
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
  edFields(s, i) {
    var self = this, st = this.state;
    return { isStory: true, isEnd: false, kicker: s.kicker, title: s.title, dek: s.dek, carried: !!s.carried, badge: s.badge || 'Saved this morning',
      meta: s.mins + ' min read · ' + s.nphotos + (s.nphotos === 1 ? ' photo' : ' photos'), showDek: this.opt('showDek', true),
      saveLabel: st.saved[s.id] ? 'Saved' : 'Later', save: function () { if (!self.recentDrag()) self.toggleSave(s.id); }, read: function () { self.openStory(i); } };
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
    return drift(s.tone === 'quiet', prev, frameFor(im, this.geom()));
  }
  // The sharp photo at its automatic frame, plus a blurred fill when it doesn't cover the screen.
  photo(im, pose, extra, G) {
    var F = frameFor(im, G || this.geom());
    var mask = '';
    if (!F.full) {
      var top = F.oy > 0 ? 'transparent 0px, #000 46px' : '#000 0px';
      var g = 'linear-gradient(180deg, ' + top + ', #000 calc(100% - 90px), transparent 100%)';
      mask = ' -webkit-mask-image: ' + g + '; mask-image: ' + g + ';';
    }
    return { full: F.full, fill: !F.full,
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
      var P = self.photo(im, STILL, '', STORY_G); P.src = im.src; P.cap = im.cap; return P;
    });
    var r = s.related || { head: 'Keep reading', items: [] }, why = {};
    r.items.forEach(function (it) { why[it.why] = true; });
    var sub = why.link && why.topic ? 'From this story’s links, and more on the topic' : why.link ? 'Earlier coverage linked in this story' : why.topic ? 'More on this topic today' : 'Also on adn.com today';
    var D = { m: m, cards: cards, photos: photos, rel: { head: 'The Rabbit Hole', sub: sub, items: r.items.slice(0, 3) } };
    this.cache[s.id] = D;
    return D;
  }
  // Scroll distances between stories. open: how far the edition card's top travels to open (as when swiping
  // up on the edition); X: from the photo starting to fade out to the next story being open; gap: from the
  // Rabbit Hole's bottom (after its pause) to the next story's first card.
  tl() {
    var open = this.geom().cardTop - S_TOP, X = open + HOLD + IN_D + BLACK_D + OUT_D;
    return { open: open, X: X, gap: X + S_TOP - RH_FADE_B };
  }
  // The story's heading, for the top of its first card.
  headOf(s, D) {
    var self = this, nPh = D.photos.length;
    return { kicker: s.kicker, title: s.title, dek: s.dek, hasDek: !!s.dek,
      byline: s.byline === 'Anchorage Daily News' ? 'Anchorage Daily News' : 'By ' + s.byline,
      meta: s.mins + ' min read' + (nPh ? ' · ' + nPh + (nPh === 1 ? ' photo' : ' photos') : ''),
      saveLabel: this.state.saved[s.id] ? 'Saved' : 'Save', save: function () { self.toggleSave(s.id); } };
  }
  // Which of a story's photos is behind it: photo k once the middle of card k passes the middle of the screen.
  bgOf(D, L) {
    var k = 0;
    for (var j = 1; j < D.m; j++) { var Lj = L && L.segs[j]; if (Lj && Lj.top - this.state.sy + Lj.h / 2 < H / 2) k = j; }
    return k;
  }
  // One story in the scrolling column: its cards, photo gaps and captions, then The Rabbit Hole, which
  // pauses, and the gap before the next story. k is its place in the column (0 for the story opened).
  chainStory(s, i, k, L, skin, fold) {
    var self = this, list = this.E(), sy = this.state.sy, D = this.storyData(s), hc = this.hc[s.id], TL = this.tl();
    var refold = this.opt('refold', true), unfS = this.unfS;
    // A story reached by scrolling, or by a swipe (the lead), opens from its edition card (see storyVals);
    // its own first card is hidden until that card has finished opening exactly where this one sits.
    var hideHead = (k > 0 || this.state.lead > 0) && (!L || sy < L.top - S_TOP);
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
      var cap = NOCAP;
      if (c.gap) {
        var Gp = L && L.gaps[j], C = L && L.caps[j], nx = L && L.segs[j + 1];
        // The caption stops with its bottom CAP_BOTTOM above the screen's bottom edge, holds, and is
        // fully there until the next card's top comes on screen; gone once that card has covered about a
        // third of it. So the card rises over the caption as the caption dissolves.
        var capH = C ? C.h : 110, capTop = H - CAP_BOTTOM - capH, next = nx ? nx.top - sy : 1e5;
        var lo = capTop + capH * 0.35, op = clamp((next - lo) / (H - CAP_BOTTOM + 24 - lo), 0, 1);
        var box = 'box-sizing: border-box; width: ' + CAP_W + 'px; ' + CAP_PAD + ' border-radius: ' + CAP_RADIUS + 'px; ' + skin.box;
        var CF = NOF, cOn = false;
        if (fold && Gp && C && !(!refold && unfS[s.id + ':p' + j])) {
          var nat = Gp.top + GAP_A - sy, cu = clamp((H - nat) / (H - capTop), 0, 1);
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
      var capHm = (L && L.caps[j]) ? L.caps[j].h : (hc && hc.caps[j]) || 100;
      var gapB = 'height: ' + Math.max(0, GAP_TOTAL - GAP_A - capHm + OVER) + 'px;';
      return { head: c.head, paras: c.paras, gap: c.gap, author: c.author, au: c.au, wrap: wrap, flat: flat, foldOn: foldOn, F: F, cap: cap, gapB: gapB };
    });
    // Related stories: the reporter's links, then same-topic stories. With none, what's next in the edition.
    var rel = D.rel;
    if (!rel.items.length) {
      var items = [];
      for (var q = 1; q < list.length && items.length < 3; q++) {
        var o = list[(i + q) % list.length];
        if (o.id !== s.id) items.push({ title: o.title, meta: o.kicker + ' · ' + o.mins + ' min read', href: o.link });
      }
      rel = { head: 'The Rabbit Hole', sub: 'Nothing related on adn.com yet, so here’s what’s next in your edition', items: items };
    }
    // The Rabbit Hole stops once it is all on screen (top T) and holds for PAUSE pixels of scrolling.
    var EW = L && L.endwrap[0], EL = L && L.end[0], rhH = EL && EL.h ? EL.h : 380;
    var T = Math.max(S_TOP, H - CAP_BOTTOM - rhH), rhTop = null;
    if (EW) { var natT = EW.top - sy; rhTop = natT > T ? natT : Math.min(T, natT + PAUSE); }
    var endFlat = CARD_BASE + ' ' + END_PAD, EF = NOF, eOn = false;
    if (fold && refold && rhTop !== null) {
      // Folded version: it comes up flat right behind the author card (as the author card follows the
      // story), and leaving, it folds away at the top like the story cards.
      var eb = rhTop + rhH;
      if (eb < FOLD_START && eb > -60) {
        var FH2 = Math.min(rhH, FOLD_START);
        EF = paperFold(clamp((FOLD_START - eb) / Math.max(60, FOLD_START - FOLD_END), 0, 1), 'top', S_W, FH2, rhH, rhH - FH2, END_PAD, RADIUS, FH2 >= rhH, true); eOn = true;
        endFlat += ' clip-path: inset(0 0 ' + FH2 + 'px 0);';
      }
    }
    var last = i >= list.length - 1;
    return Object.assign(this.headOf(s, D), { full: true, box: '', cards: cards,
      endGap: 'height: ' + END_GAP + 'px;', endwrap: 'position: relative;',
      end: { wrap: 'position: sticky; top: ' + T.toFixed(0) + 'px; z-index: 2;', flat: endFlat, foldOn: eOn, F: EF },
      pause: 'height: ' + PAUSE + 'px;', rel: rel, link: s.link,
      // After the last story, room to scroll until the end-of-edition card has faded in (see storyVals).
      after: 'height: ' + (last ? TL.gap + H + 40 - S_TOP - TL.open - HOLD : TL.gap) + 'px;' });
  }
  storyVals() {
    var self = this, st = this.state, list = this.E();
    var s = st.story !== null ? list[st.story] : null;
    if (!s) return NOSV;
    var fold = this.opt('fold', false), D = this.storyData(s), sy = st.sy, ph = st.sph, G = this.geom();
    var skin = CAP_SKINS[this.opt('captionStyle', 'glass')] || CAP_SKINS.glass;
    // The scrolling column: the story opened, every story read after it, and the next one waiting below.
    // Stories more than one back are drawn as empty space of the same height.
    var LS = st.lay ? st.lay.stories : [], c0 = st.chain0, cEnd = Math.max(st.chainEnd, st.story), chain = [];
    for (var i = c0; i <= cEnd; i++) {
      var hc = this.hc[list[i].id];
      if (i < st.story - 1 && hc) chain.push(Object.assign({}, NOCS, { box: 'height: ' + hc.h.toFixed(2) + 'px;' }));
      else chain.push(this.chainStory(list[i], i, i - c0, LS[i - c0], skin, fold));
    }
    // Where story k of the column starts (its first card's top), and when the reader passes each step
    // between stories (see tl): the photo before it fades out from fo, the screen is black, its photo and
    // edition card fade in from fi, and it opens from os, done at oe.
    var T = this.tl();
    function startOf(k) {
      if (LS[k]) return LS[k].top;
      if (k === 0) return st.lead ? S_TOP + st.lead : null;
      var P = LS[k - 1], E = P && P.endwrap[0];
      return E ? E.top + E.h + T.gap : null;
    }
    function steps(top) { var oe = top - S_TOP; return { oe: oe, os: oe - T.open, fi: oe - T.open - HOLD - IN_D, fo: oe - T.X }; }
    // Behind it: this story's photos and its neighbors'. Leaving a story, its photo fades to black, then the
    // next story's photo fades in (with its edition card) before that card opens into the story.
    var tr = st.bgSnap ? 'none' : 'opacity 1.2s ease', bgs = [];
    for (var i2 = Math.max(c0, st.story - 1); i2 <= Math.min(cEnd, st.story + 1); i2++) {
      var k2 = i2 - c0, L2 = LS[k2], D2 = this.storyData(list[i2]), oIn = k2 > 0 ? 0 : 1, oOut = 1;
      var top2 = k2 > 0 ? startOf(k2) : null, E2 = L2 && L2.endwrap[0];
      if (k2 > 0 && top2 !== null) oIn = clamp((sy - steps(top2).fi) / IN_D, 0, 1);
      if (E2) oOut = 1 - clamp((sy - steps(E2.top + E2.h + T.gap).fo) / OUT_D, 0, 1);
      var bk = this.bgOf(D2, L2);
      bgs.push({ wrap: 'position: absolute; inset: 0; opacity: ' + Math.min(oIn, oOut).toFixed(3) + ';',
        photos: D2.photos.map(function (P, k) { return Object.assign({}, P, { wrap: 'position: absolute; inset: 0; overflow: hidden; opacity: ' + (k === bk ? 1 : 0) + '; transition: ' + tr + ';' }); }) });
    }
    // The window: the edition card stretching into the story. It plays when a story opens from the edition
    // (st.op), and, driven by the scroll, when the column reaches a story it hasn't opened yet (round 16) or
    // starts with one that came in on a swipe (round 17).
    var w = NOWIN, ka = st.story - c0, top0 = ka > 0 ? (LS[ka] ? LS[ka].top : null) : st.lead ? startOf(0) : null;
    this.cw = { on: false, op: 1 };
    if (ph !== 'open') w = this.winFor(s, D, st.op, 1, H + 40);
    else if (top0 !== null) {
      var S2 = steps(top0);
      if (sy < S2.oe) {
        var opc = clamp((sy - S2.os) / T.open, 0, 1), hh = LS[ka] && LS[ka].segs[0] ? LS[ka].segs[0].h : H;
        var wa = clamp((sy - S2.fi) / IN_D, 0, 1);
        w = this.winFor(s, D, opc, wa, Math.min(H + 40, S_TOP + hh));
        this.cw = { on: true, op: opc, a: wa, oe: S2.oe };
      }
    }
    // After the last story: the same end-of-edition card as on the edition, where the edition card sits.
    var endc = NOENDC, kl = list.length - 1 - c0, LL = LS[kl], EL2 = LL && LL.endwrap[0];
    if (cEnd === list.length - 1 && EL2 && ph === 'open') {
      var ea = clamp((sy - steps(EL2.top + EL2.h + T.gap).fi) / IN_D, 0, 1);
      if (ea > 0) endc = { on: true, e: this.endCard(true),
        style: 'position: absolute; left: ' + ((W - CARD_W) / 2) + 'px; top: ' + G.cardTop + 'px; width: ' + CARD_W + 'px; height: ' + G.cardH + 'px; box-sizing: border-box; padding: 18px 18px 16px; display: flex; flex-direction: column; border-radius: ' + RADIUS + 'px; background: ' + PAPER + '; color: #141414; box-shadow: 0 18px 40px rgba(0,0,0,0.3); z-index: 3; opacity: ' + ea.toFixed(3) + '; pointer-events: ' + (ea > 0.5 ? 'auto' : 'none') + ';' };
    }
    // A sideways swipe: the column slides with the finger, the other story's photo fades in, and its edition
    // card comes in from the side, arcing up and growing (unfolding, in the folded versions) to where it
    // waits, low on the screen, at the start of that story. Leaving from the start of a story (its edition
    // card still low, not yet opening), that card goes off to the other side the same way, as on the
    // edition. Otherwise the opening card and the end-of-edition card slide with the finger.
    var sw = st.sw, inc = NOINC, ecards = [];
    if (sw) {
      var pp = clamp(Math.abs(sw.dx) / W, 0, 1), slide = ' transform: translateX(' + sw.dx.toFixed(1) + 'px);';
      if (sw.to !== null && list[sw.to]) {
        var sT = list[sw.to], P0 = this.storyData(sT).photos[0], arI = SW_REACH * (1 - pp), FI = this.edFold(sT.id, Math.min(arI, 1));
        inc = { on: true, photoWrap: 'position: absolute; inset: 0; overflow: hidden; opacity: ' + pp.toFixed(3) + ';',
          fill: P0.fill, fillStyle: P0.fillStyle, style: P0.style, src: P0.src };
        ecards.push(Object.assign(this.edFields(sT, sw.to), { F: FI.F, tap: noop, style: this.edPose(arI, sw.dir, FI.folds, FI.F) + ' z-index: 3; pointer-events: none;' }));
      }
      if (w.on && this.cw.on && this.cw.op === 0 && sw.to !== null) {
        var arO = SW_REACH * pp, FO = this.edFold(s.id, Math.min(arO, 1));
        ecards.push(Object.assign(this.edFields(s, st.story), { F: FO.F, tap: noop, style: this.edPose(arO, -sw.dir, FO.folds, FO.F, this.cw.a) + ' z-index: 3; pointer-events: none;' }));
        w = NOWIN;
      } else if (w.on) w = Object.assign({}, w, { win: w.win + slide });
      if (endc.on) endc = Object.assign({}, endc, { style: endc.style + slide });
    }
    var open = ph === 'open';
    return { on: true,
      bg: 'position: absolute; inset: 0; overflow: hidden; background: #000000; opacity: ' + clamp((st.op - 0.1) / 0.6, 0, 1).toFixed(3) + ';',
      bgs: bgs, inc: inc, ecards: ecards, w: w, endc: endc,
      scroll: 'position: absolute; inset: 0; overflow-x: hidden; overflow-y: auto; overscroll-behavior: contain; scrollbar-width: none; -webkit-overflow-scrolling: touch; touch-action: pan-y; user-select: none; -webkit-user-select: none; opacity: ' + (open ? 1 : 0) + '; transition: ' + (ph === 'leaving' ? 'opacity 220ms ease' : 'none') + '; pointer-events: ' + (open ? 'auto' : 'none') + ';' + (sw ? ' transform: translateX(' + sw.dx.toFixed(1) + 'px);' : ''),
      content: 'position: relative; padding: ' + S_TOP + 'px ' + S_SIDE + 'px 0;',
      tap: function (e) { self.tapStart(e); },
      onScroll: function (e) {
        var el = e.currentTarget;
        if (self.scrollRaf) return;
        self.scrollRaf = requestAnimationFrame(function () { self.scrollRaf = 0; self.measure(el); });
      },
      chain: chain, gapA: 'height: ' + GAP_A + 'px;',
      closeStyle: 'position: absolute; left: 12px; top: 6px; width: 44px; height: 44px; border-radius: 22px; border: none; padding: 0; background: rgba(18,18,18,0.55); -webkit-backdrop-filter: blur(12px); backdrop-filter: blur(12px); color: #FFFFFF; display: flex; align-items: center; justify-content: center; z-index: 4; opacity: ' + (open ? 1 : 0) + '; transition: opacity 220ms ease; pointer-events: ' + (open ? 'auto' : 'none') + ';',
      close: function () { self.closeStory(false); } };
  }
  // While a story waits at its start, its edition card works as it does on the edition: Later saves it, and
  // a tap anywhere else on it (Read) opens it, scrolling the column on to where the story is open.
  tapStart(e) {
    var cw = this.cw, el = this.scrollEl;
    if (!cw || !cw.on || cw.op > 0 || !el || this.recentDrag() || this.state.sw) return;
    var r = e.currentTarget.getBoundingClientRect(), k = r.width ? W / r.width : 1, x = (e.clientX - r.left) * k, y = (e.clientY - r.top) * k;
    var G = this.geom(), x0 = (W - CARD_W) / 2, s = this.E()[this.state.story];
    if (!s || x < x0 || x > x0 + CARD_W || y < G.cardTop || y > G.cardTop + G.cardH) return;
    if (y > G.cardTop + G.cardH - 64 && x < W / 2) this.toggleSave(s.id);
    else this.scrollOpen(el, cw.oe);
  }
  scrollOpen(el, to) {
    var self = this, y0 = el.scrollTop, t0 = null, dur = OPEN_MS * clamp((to - y0) / this.tl().open, 0.3, 1);
    cancelAnimationFrame(this.soRaf);
    function frame(now) {
      if (t0 === null) t0 = now;
      var k = Math.min(1, (now - t0) / dur);
      el.scrollTop = y0 + (to - y0) * ease(k); self.measure(el);
      if (k < 1) self.soRaf = requestAnimationFrame(frame);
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
      ed: { kicker: s.kicker, title: s.title, dek: s.dek, showDek: this.opt('showDek', true), carried: !!s.carried, badge: s.badge || 'Saved this morning',
        meta: s.mins + ' min read · ' + s.nphotos + (s.nphotos === 1 ? ' photo' : ' photos'), saveLabel: st.saved[s.id] ? 'Saved' : 'Later' } });
  }
  renderVals() {
    var self = this, st = this.state, list = this.E(), N = list.length;
    var tr = this.opt('transition', 'fade');
    var showDek = this.opt('showDek', true);
    var fold = this.opt('fold', false), refold = this.opt('refold', true);
    var reading = st.story !== null;
    var cur = list[st.idx], dir = st.to === null ? 1 : (st.to > st.idx ? 1 : -1);
    var curImgs = [];
    if (cur) cur.imgs.forEach(function (im, k) {
      var pose = st.poses[k] || self.pose(st.idx, k);
      var vis = k === st.photo;
      var tt = st.snap === k ? 'none' : 'transform ' + DRIFT_MS + 'ms linear';
      var P = self.photo(im, pose, ' transition: ' + tt + ';');
      P.src = im.src; P.cap = im.cap;
      P.wrap = 'position: absolute; inset: 0; overflow: hidden; opacity: ' + (vis ? 1 : 0) + '; transition: opacity 1.6s ease;';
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
    var end = this.endCard(false);
    var nSaved = Object.keys(st.saved).length;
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
        if (self.state.story !== null) { self.storyDown(e); return; }
        if (self.state.to !== null) return;
        self.startX = e.clientX; self.startY = e.clientY; self.axis = null; self.moved = false; self.vy = 0; self.lastY = e.clientY; self.lastT = Date.now();
      },
      move: function (e) {
        if (self.swX !== null) { self.storyMove(e); return; }
        if (self.startX === null) return;
        var dx = e.clientX - self.startX, dy = e.clientY - self.startY, now = Date.now();
        if (now > self.lastT) { self.vy = (e.clientY - self.lastY) / (now - self.lastT); self.lastY = e.clientY; self.lastT = now; }
        if (!self.axis) {
          if (Math.max(Math.abs(dx), Math.abs(dy)) < 8) return;
          self.axis = Math.abs(dy) > Math.abs(dx) ? 'y' : 'x';
          // Only an upward swipe on a story card opens it.
          if (self.axis === 'y' && (dy > 0 || self.state.idx >= N)) { self.startX = null; return; }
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
      curLayerStyle: curLayer, curImgs: curImgs,
      hasIncoming: st.to !== null, inLayerStyle: inLayer, inIsStory: !!inS, inImg: inImg,
      edLabel: 'Thursday, Dec. 3 · ' + (st.ed === 0 ? 'Morning edition' : 'Edition ' + (st.ed + 1)),
      rootStyle: 'width: 390px; height: 844px; position: relative; overflow: hidden; background: #000000; font-family: Inter, system-ui, sans-serif; color: #FFFFFF; user-select: none; -webkit-user-select: none; touch-action: ' + (reading ? 'pan-y' : 'none') + ';',
      mastStyle: 'position: absolute; left: 20px; right: 16px; top: 22px; display: flex; align-items: flex-start; justify-content: space-between; text-shadow: 0 1px 6px rgba(0,0,0,0.5); filter: blur(' + (10 * k).toFixed(2) + 'px); opacity: ' + (1 - k).toFixed(3) + ';',
      counter: st.idx < N ? (st.idx + 1) + ' of ' + N : 'Done', savedLabel: nSaved + ' saved',
      showProgress: this.opt('progressBar', true), segs: segs,
      progStyle: 'position: absolute; left: 24px; right: 24px; bottom: 14px; display: flex; gap: 3px; opacity: ' + fade.toFixed(3) + ';',
      cardsLayer: 'position: absolute; inset: 0; z-index: 1; pointer-events: none; opacity: ' + fade.toFixed(3) + ';',
      cards: cards, end: end,
      toast: st.toast, sv: sv,
      blackStyle: 'position: absolute; inset: 0; z-index: 10; background: #000000; pointer-events: ' + (st.black ? 'auto' : 'none') + '; opacity: ' + st.black + '; transition: opacity ' + DUR + 'ms ease;'
    };
  }
  restart() { this.setState({ idx: 0, photo: 0, prevPhoto: -1, poses: [this.pose(0, 0)], unf: this.markUnf(0) }); }
}
