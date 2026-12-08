// Headless check of the edition + story logic (round 23): no NaN/undefined/Infinity in anything rendered,
// across every story, both editions, plain, folded and folded-that-stays-open, in the lead, reading and
// mid-swipe; then reading on past a story's end to the edition at the next story (from black), a wheel
// opening it, and on through the edition to its end card; scrolling back up a story folding it back onto
// the edition (and settling); swipes anywhere in a story handing over to the edition at the other story;
// the stay-open behavior; and editions. Round 23: down the rabbit hole and back (swiping either way, reading on,
// scrolling back up, deeper, from a shelf); Saved Edition and Clippings Edition (masthead links, badges, leading the
// next edition once, reading two-thirds of a saved story). Round 26: photos zooming out to show the whole picture in
// their gaps (pegged to the scroll, held, caught), tapping one open in the viewer (pinch, pan, wheel, double tap,
// closing), and The Rabbit Hole as the one thing that folds in the plain version. Round 27: once whole, a photo stays
// whole as the reader reads on, and its caption stops right under it, arriving as the photo finishes zooming out.
// Round 28: the same photo, framed the same way, on the edition and in the story, with no jump as a story opens.
// Round 29: The Rabbit Hole comes on screen as the story's last card is three-quarters of the way up.
// Round 30: reading on, the page rests a second as The Rabbit Hole reaches mid screen; no gesture hints.
const fs = require('fs');
const js = fs.readFileSync(process.argv[2], 'utf8');
// A fake clock and timers, so waits can be stepped through.
let clock = 1e6, timers = [];
Date.now = () => clock;
global.setTimeout = (f, ms) => { const t = { f, at: clock + (ms || 0) }; timers.push(t); return t; };
global.clearTimeout = (t) => { timers = timers.filter(x => x !== t); };
global.setInterval = () => 0; global.clearInterval = () => 0;
function flush(ms) { const end = clock + ms; for (let guard = 0; guard < 200; guard++) { const due = timers.filter(t => t.at <= end).sort((x, y) => x.at - y.at)[0]; if (!due) break; timers = timers.filter(t => t !== due); clock = Math.max(clock, due.at); due.f(); } clock = end; }
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState(o) { Object.assign(this.state, typeof o === 'function' ? o(this.state) : o); } };
let rafT = 0, rafSync = false;
global.requestAnimationFrame = (f) => { if (rafSync) { rafT += 16; f(rafT); } return 0; }; global.cancelAnimationFrame = () => 0;
const sync = (f) => { rafSync = true; try { return f(); } finally { rafSync = false; } };
const [Comp, EDS, K] = new Function(js + '\nreturn [Component, EDITIONS, {H, W, S_TOP, S_SIDE, S_W, PAUSE, END_REST, CAP_BOTTOM, END_GAP, UNF_R, EDITION_SIZE, HANDOFF_MS, CARD_W, DUR, HOLE_OPEN_MS, READ_AT, HOLD, Z_D, CATCH, GAP_MID, TAP_AT, ZOOM_MAX, VIEW_MS, NEXT_AT, GAP_TOTAL, UNF_R, CAP_GAP, OVER}];')();
// Every note shown in the run, for the check that no scrolling instructions are left (round 30).
const shownToasts = new Set(); { const t0 = Comp.prototype.showToast; Comp.prototype.showToast = function (t) { shownToasts.add(t); return t0.call(this, t); }; }
let bad = 0;
function check(v, tag) {
  const str = JSON.stringify(v, (k, x) => typeof x === 'function' ? undefined : x);
  const k = str.search(/NaN|undefined|Infinity/);
  if (k >= 0) { bad++; if (bad < 6) console.log('BAD', tag, str.slice(Math.max(0, k - 90), k + 40)); }
  return str;
}
function expect(ok, tag) { if (!ok) { bad++; console.log('BAD', tag); } }
const num = (s, re) => { const m = s && s.match(re); return m ? +m[1] : null; };
// A fake page for one story, from text length (about 36 characters per line at 27.9px), measured from the
// story's own top. RH = the Rabbit Hole's height. After it, room to scroll on (H + 40).
const RH = 380;
function fakeStory(c, s) {
  const D = c.storyData(s); let y = 0; const segs = [], gaps = [], caps = [];
  D.cards.forEach((card, j) => {
    let h = 50 + (card.head ? 230 : 0) + (card.author ? 130 * card.au.people.length : 0);
    card.paras.forEach(p => { const n = p.runs.reduce((a, r) => a + r.t.length, 0); h += Math.ceil(n / 36) * 27.9 + 16; });
    if (card.author) y += 16; else if (j > 0) y -= 260;   // OVER
    segs.push({ top: y, h: Math.round(h) }); y += Math.round(h);
    if (card.gap) { const capH = 30 + Math.ceil((card.img.cap || '').length / 56) * 19; const gh = 480 + capH + (844 - 80 - 480 - capH + 260); gaps.push({ top: y, h: gh }); caps.push({ top: 0, h: capH }); y += gh; }
  });
  y += K.END_GAP; const endwrap = [{ top: y, h: RH + K.PAUSE }], end = [{ top: 0, h: RH }]; y += RH + K.PAUSE + K.H + 40;
  return { h: y, segs, gaps, caps, endwrap, end };
}
// A fake scroller holding the open story's column, below its lead (S_TOP + the lead), as the template lays it out.
function fakeEl(c, F) {
  const node = (top, h, roles) => ({ offsetTop: top, offsetHeight: Math.round(h), getBoundingClientRect: () => ({ height: h }),
    querySelectorAll: (sel) => { const r = { seg: 'segs', gap: 'gaps', capbox: 'caps', endwrap: 'endwrap', end: 'end' }[sel.match(/data-role="(\w+)"/)[1]]; return (roles[r] || []).map(o => ({ offsetTop: o.top + top, offsetHeight: o.h })); } });
  const el = { scrollTop: 0, maxScroll: 0, querySelectorAll() {
    const st = c.state; if (st.story === null) return [];
    const top = K.S_TOP + c.tl().open, f = F(st.story); el.maxScroll = top + f.h - K.H;
    return [node(top, f.h, f)];
  } };
  return el;
}
// The page: the story layer (and its scroller) mounts when a story is set and unmounts when it's gone, as
// the template's sc-if does; a fresh scroller starts at the top.
function setup(props) {
  const c = new Comp(props), cache = {};
  const F = (k) => { const s = c.E()[k]; return cache[s.id] || (cache[s.id] = fakeStory(c, s)); };
  const el = fakeEl(c, F);
  const page = () => {
    if (c.state.story === null && c.scrollEl) { c.scrollRef(null); el.scrollTop = 0; }
    else if (c.state.story !== null && !c.scrollEl) c.scrollRef(el);
  };
  page();
  const rests = [];
  const scroll = (y) => { el.scrollTop = Math.max(0, Math.min(y, el.maxScroll || y)); c.measure(el); page();
    if (c.state.rest && !c.holdRest) { rests.push({ sy: c.state.sy, at: clock }); flush(K.END_REST); page(); } };
  const wheel = (dy, dt) => { clock += dt; c.renderVals().wheel({ deltaY: dy, deltaMode: 0 }); page(); };
  return { c, F, el, page, scroll, wheel, rests };
}
const VERS = { plain: { fold: false }, folded: { fold: true, blurEdge: 'middle' }, stayOpen: { fold: true, refold: false, blurEdge: 'middle' } };
const winDesc = (sv) => sv.w.on ? 'card left ' + num(sv.w.win, /left: ([\d.]+)/) + ' top ' + num(sv.w.win, /top: ([\d.]+)px; width/) + ' width ' + num(sv.w.win, /width: ([\d.]+)/) : 'no card';
const headDesc = (sv) => { const b = sv.chain[0] && sv.chain[0].cards[0]; return b ? (/visibility: hidden/.test(b.flat) ? 'story hidden' : 'story shown') : '-'; };
const xform = (s) => (s.match(/transform: translate\([^)]*\) scale\([^)]*\)/) || ['?'])[0];
const cardDesc = (cd) => cd ? xform(cd.style).replace('transform: ', '') + ' paper ' + Math.round(cd.F.extW) + 'x' + Math.round(cd.F.extH) : 'none';
const midCard = (c) => { const v = c.renderVals(); return v.cards[c.state.idx - Math.max(0, c.state.idx - 2)]; };

// 1. Everything renders, every story, every version: the lead, reading to the end (and on to the edition),
// mid-swipe, and every phase.
for (const [vn, vp] of Object.entries(VERS)) for (const ed of [0, 1]) EDS[ed].forEach((s, i) => {
  let { c, F, el, scroll } = setup(Object.assign({ openStory: s.id }, vp));
  c.idle = () => {};
  expect(c.state.story === i && c.state.ed === ed, 'open ' + s.id);
  expect(el.scrollTop === c.tl().open && c.state.op === 1, 'starts at the end of the lead ' + s.id + ' ' + el.scrollTop);
  const open = c.tl().open;
  for (let sy = open - 1; sy > 0; sy -= 37) { scroll(sy); check(c.renderVals(), `${vn} ${s.id} lead sy=${sy}`); }
  for (let sy = open; sy < 60000 && c.state.story !== null; sy += 37) { scroll(sy); check(c.renderVals(), `${vn} ${s.id} sy=${sy}`); }
  expect(c.state.story === null && c.state.idx === Math.min(c.n(), i + 1), 'read past the end ' + s.id);
  check(c.renderVals(), `${vn} ${s.id} edition after`); flush(100); check(c.renderVals(), `${vn} ${s.id} edition after 100ms`);
  ({ c, F, el, scroll } = setup(Object.assign({ openStory: s.id }, vp))); c.idle = () => {};
  for (const sy of [open - 200, open, open + 200, open + 900]) {
    scroll(sy);
    for (const dir of [1, -1]) for (const f of [0.1, 0.4, 0.8, 1]) { const to = i + dir; c.state.sw = { to: to >= 0 && to < c.n() ? to : null, s: c.E()[to] || null, dir, dx: -dir * f * 390, pose: to >= 0 && to < c.n() ? c.pose(to, 0) : undefined }; check(c.renderVals(), `${vn} ${s.id} sy ${sy} swipe ${dir} ${f}`); }
    c.state.sw = null;
  }
  for (const [ph, op] of [['drag', 0.05], ['opening', 0.8], ['open', 1], ['handoff', 0]]) { c.state.sph = ph; c.state.op = op; check(c.renderVals(), `${vn} ${s.id} ${ph}`); }
});

// 2. Reading on: past the Iditarod story's end, the edition at the next story, from black; a wheel opens it;
// and so on through the edition to its end card.
{
  const { c, F, el, scroll, wheel, rests } = setup({ openStory: 'iditarod-names' }), list = c.E(), open = c.tl().open;
  c.idle = () => {};
  let sv = c.renderVals().sv;
  console.log('opens at scrollTop', el.scrollTop, '(lead', open + ') | op', c.state.op, '|', winDesc(sv), '|', headDesc(sv));
  const ev = {}, mark = (k, sy, extra) => { if (!(k in ev)) ev[k] = [sy].concat(extra || []); };
  const at = c.state.story;
  for (let sy = open; sy < 60000; sy += 4) {
    wheel(4, 16); scroll(sy);
    if (c.state.story === null) { mark('on the edition', sy, ['card ' + c.state.idx + ' (' + list[c.state.idx].id + ')', 'black ' + c.state.black, 'snap ' + c.state.blackSnap]); break; }
    const v = c.renderVals(); sv = v.sv;
    const ew = c.state.lay.stories[0].endwrap[0], rhTop = ew.top - c.state.sy;
    if (rests.length) mark('Rabbit Hole rests ' + K.END_REST + ' ms', rests[0].sy, ['its top at ' + Math.round(ew.top - rests[0].sy) + ', middle at ' + Math.round(ew.top - rests[0].sy + RH / 2)]);
    const o = num(sv.bgs[0].wrap, /opacity: ([\d.]+)/);
    if (o < 1) mark('photo fading out', sy, ['Rabbit Hole top ' + Math.round(rhTop)]);
    if (o === 0) mark('black', sy, ['Rabbit Hole bottom ' + Math.round(rhTop + RH)]);
    if (v.toast) mark('hint: ' + v.toast, sy);
  }
  for (const [k, v] of Object.entries(ev)) console.log((k + ':').padEnd(34), v.join(' | '));
  let v = c.renderVals();
  console.log('  black layer', num(v.blackStyle, /opacity: ([\d.]+)/), v.blackStyle.includes('transition: none') ? '(no transition)' : '(fading)', '| masthead blur', num(v.mastStyle, /blur\(([\d.]+)px/), '| middle card', midCard(c).title.slice(0, 40));
  for (let k = 0; k < 3; k++) wheel(30, 16);
  flush(12); v = c.renderVals();
  console.log('  60 ms later (momentum still coming): black', num(v.blackStyle, /opacity: ([\d.]+)/), v.blackStyle.includes('transition: opacity') ? '(fading in)' : '', '| toast:', v.toast, '| progress', v.counter);
  // the scroll's momentum doesn't open the next story; a fresh scroll does, following it
  for (let k = 0; k < 60; k++) wheel(Math.round(40 * Math.pow(0.95, k)), 16);
  console.log('  the rest of the momentum (60 wheel events, 16 ms apart, dying away):', c.state.story === null ? 'ignored' : 'OPENED');
  const ops = [];
  for (let k = 0; k < 9; k++) { wheel(60, k === 0 ? 400 : 16); ops.push(c.state.op.toFixed(2)); }
  console.log('  a fresh scroll after a pause: story', c.state.story, c.state.sph, '| op', ops.join(' '));
  sync(() => flush(0));
  sv = c.renderVals().sv;
  console.log('  opened:', c.state.sph, '| scrollTop', el.scrollTop, '| op', c.state.op, '|', winDesc(sv), '|', headDesc(sv));
  // a wheel nudge that stops part way: opens, or falls back
  const b = setup({ openStory: 'none' }); b.wheel(100, 400); const op1 = b.c.state.op; sync(() => flush(200)); const r1 = b.c.state.sph;
  const b2 = setup({ openStory: 'none' }); b2.wheel(60, 400); const op2 = b2.c.state.op; sync(() => flush(200)); const r2 = b2.c.state.story === null ? 'fell back' : b2.c.state.sph;
  console.log('  wheel nudge 100px: op', op1.toFixed(2), '->', r1, '| 60px: op', op2.toFixed(2), '->', r2);
  // on through the edition
  let n = 0;
  while (c.state.story !== null && n < 30) {
    for (let sy = open; c.state.story !== null; sy += 40) scroll(sy);
    n++; flush(100);
    if (c.state.idx < c.n()) { for (let k = 0; k < 9; k++) wheel(60, k === 0 ? 400 : 16); sync(() => flush(0)); }
  }
  v = c.renderVals();
  console.log('read', n, 'stories to the end | idx', c.state.idx, 'of', c.n(), '| middle card', midCard(c).isEnd ? 'the end card' : 'NOT THE END', '|', v.end.title, '|', v.end.primary, '|', v.end.primarySub);
  wheel(200, 400); console.log('  wheel on the end card:', c.state.story === null ? 'nothing' : 'OPENED');
  c.state.saved['pebble'] = true; c.state.saved['clemency'] = true;
  let en = c.renderVals().end; console.log('end card now:', en.text, '|', en.primarySub);
  en.doPrimary(); flush(2000); console.log('Load a new edition: edition', c.state.ed, '| stories', c.n(), c.E().map(s => s.id.slice(0, 12) + (s.carried ? '*' : '')).join(', '), '| black', c.state.black, '| toast', c.state.toast);
  c.state.idx = c.n(); en = c.renderVals().end; console.log('end of edition 2:', en.title, '|', en.primary, '|', en.primarySub);
  en.doPrimary(); flush(2000); console.log('edition 3:', c.state.ed, c.n(), c.E().map(s => s.id.slice(0, 12) + (s.carried ? '*' : '')).join(', '));
  c.state.idx = c.n(); en = c.renderVals().end; console.log('end of edition 3:', en.title, '|', en.primary, '|', en.secondary);
  en.doSecondary(); flush(2000); console.log('back to morning:', c.state.ed, c.n(), 'fresh', c.fresh().length);
}

// 3. The way back: scrolling up past the headline folds the story back into its card on the edition.
for (const [vn, vp] of Object.entries(VERS)) {
  const { c, el, scroll } = setup(Object.assign({ openStory: 'iditarod-names' }, vp)), open = c.tl().open, G = c.geom(), i0 = c.state.story;
  let idleFn = null; c.idle = (ms, fn) => { idleFn = fn; };
  scroll(open + 1200); const toasts = [c.state.toast];
  const path = [];
  for (let y = open + 1200; y >= 0; y -= 8) {
    scroll(y); if (c.state.toast && !toasts.includes(c.state.toast)) toasts.push(c.state.toast);
    if (c.state.story === null) { path.push('0: on the edition at card ' + c.state.idx); break; }
    if ([open, Math.round(open * 0.75 / 8) * 8, Math.round(open / 2 / 8) * 8, Math.round(open / 4 / 8) * 8, 8].includes(y)) { const sv = c.renderVals().sv; path.push(y + ': op ' + c.state.op.toFixed(2) + ', ' + winDesc(sv).replace('card ', '') + ', ' + headDesc(sv)); }
  }
  console.log('--', vn, '| scrolling up:', path.join(' | '));
  console.log('  hints:', toasts.filter(Boolean).join(' / ') || 'none');
  expect(toasts.filter(Boolean).length === 0, vn + ' no hints scrolling back up');
  expect(c.state.story === null && c.state.idx === i0, vn + ' back on the edition at the same story');
  const md = midCard(c);
  console.log('  edition card at op 0: window left', (K.W - K.CARD_W) / 2, 'top', G.cardTop, 'width', K.CARD_W, '| edition card', cardDesc(md), '| masthead blur', num(c.renderVals().mastStyle, /blur\(([\d.]+)px/));
}
{
  const { c, el, scroll, page } = setup({ openStory: 'iditarod-names' }), open = c.tl().open;
  let idleFn = null; c.idle = (ms, fn) => { idleFn = fn; };
  scroll(open + 400); scroll(300); sync(() => idleFn()); page();
  const a = [300, el.scrollTop, c.state.story !== null ? 'still open' : 'closed'];
  scroll(open + 400); scroll(150); idleFn = null; scroll(150); sync(() => idleFn()); page();
  console.log('settling: let go at', a[0], '->', a[1], a[2], '| let go at 150 ->', c.state.story === null ? 'folded back onto the edition, card ' + c.state.idx : 'scrollTop ' + el.scrollTop);
  // a story opened from the edition by tapping Read
  c.dragEnd = 0; clock += 1000; const md = midCard(c); sync(() => md.read()); page();
  console.log('  Read on the edition card: story', c.state.story, c.state.sph, '| scrollTop', el.scrollTop, '| op', c.state.op);
}

// 4. Swipes anywhere in a story: the other story's edition card comes in (unfolding, in the folded
// versions); once it's in the middle, the reader is on the edition at that story.
for (const [vn, vp] of Object.entries(VERS)) {
  const { c, el, scroll, page } = setup(Object.assign({ openStory: 'iditarod-names' }, vp)), list = c.E(), open = c.tl().open;
  c.idle = () => {};
  const down = (x) => c.renderVals().down({ clientX: x, clientY: 500 });
  const move = (x, dt) => { clock += dt || 200; c.renderVals().move({ clientX: x, clientY: 502 }); return check(c.renderVals(), vn + ' swipe') && c.renderVals().sv; };
  const release = () => { sync(() => c.renderVals().up()); };
  console.log('--', vn);
  scroll(open + 1500); const from = c.state.story;
  down(330); move(318); const seen = [];
  for (const x of [300, 240, 180, 120, 60]) { const sv = move(x); seen.push(Math.round((330 - x) / 3.9) + '%: ' + cardDesc(sv.ecards[0])); }
  console.log('mid-article, coming in:', seen.join(' | '));
  c.state.sw.dx = -390; const landed = c.renderVals().sv, pose = c.state.sw.pose;
  let later = []; c.later = (ms, fn) => later.push(fn);
  release();
  let v = c.renderVals();
  console.log('  released: phase', c.state.sph, '| edition at card', c.state.idx, list[c.state.idx].id, '| story layer', /opacity: 0; transition: opacity (\d+)ms/.exec(v.sv.layer) ? 'fading out over ' + RegExp.$1 + ' ms' : 'NOT FADING');
  const ed = midCard(c);
  console.log('  same card:', xform(landed.ecards[0].style) === xform(ed.style) ? 'yes' : 'NO', '(' + cardDesc(ed) + ') | same pose:', c.state.poses[0] === pose ? 'yes' : 'NO',
    '| same photo:', v.curImgs[0].style.includes(landed.inc.style.split(' transition')[0]) ? 'yes' : 'NO', '| edition cards showing:', num(v.cardsLayer, /opacity: ([\d.]+)/), '| masthead blur', num(v.mastStyle, /blur\(([\d.]+)px/));
  later.forEach(f => f()); later = []; page(); c.later = (ms, fn) => c.timers.push(setTimeout(fn, ms));
  console.log('  after', K.HANDOFF_MS, 'ms: story', c.state.story, '| sw', c.state.sw, '| card', c.state.idx, '| black', c.state.black);
  expect(c.state.idx === from + 1, vn + ' swipe left goes to the next story');
  // and from there: scroll on into it
  for (let k = 0; k < 9; k++) { clock += k === 0 ? 400 : 16; c.renderVals().wheel({ deltaY: 60, deltaMode: 0 }); page(); }
  sync(() => flush(0));
  console.log('  then scrolling: story', c.state.story, list[c.state.story].id, c.state.sph, '| scrollTop', el.scrollTop);
  // swiping right from the very start of a story (no window: the story is drawn)
  scroll(open); down(60); move(72); let sv = move(200);
  console.log('from the start, swiping right:', sv.ecards.length, 'card coming in:', cardDesc(sv.ecards[0]), '|', winDesc(sv), '|', headDesc(sv));
  const at = c.state.story; release(); flush(K.HANDOFF_MS); page();
  console.log('  ->', list[at].id, 'to the edition at', c.state.idx, list[c.state.idx].id, '| story', c.state.story);
  // a short slow drag springs back; a short flick goes
  for (let k = 0; k < 9; k++) { clock += k === 0 ? 400 : 16; c.renderVals().wheel({ deltaY: 60, deltaMode: 0 }); page(); }
  sync(() => flush(0)); scroll(open + 700);
  const at2 = c.state.story; down(300); move(288); move(240); release(); console.log('short slow drag: story', at2 === c.state.story ? 'unchanged' : 'CHANGED', '| sw', c.state.sw);
  clock += 1000; down(300); move(288, 20); move(240, 20); c.swV = -1.2; release(); flush(K.HANDOFF_MS); page();
  console.log('short flick: edition at', c.state.idx, list[c.state.idx].id, '| story', c.state.story, '| hint:', c.state.toast || '(already shown)');
}
{
  // at the ends of the edition: the first and last stories give a little and spring back
  for (const [k, x] of [[0, 260], [EDS[0].length - 1, -140]]) {
    const a = setup({ openStory: EDS[0][k].id }); a.c.idle = () => {}; a.scroll(a.c.tl().open + 900);
    a.c.renderVals().down({ clientX: 120, clientY: 500 }); clock += 200; a.c.renderVals().move({ clientX: 132, clientY: 502 }); clock += 200; a.c.renderVals().move({ clientX: 120 + x, clientY: 502 });
    const rb = a.c.state.sw; check(a.c.renderVals(), 'rubber band'); sync(() => a.c.renderVals().up());
    console.log(k === 0 ? 'first story, swiping right:' : 'last story, swiping left: ', 'gives', Math.round(rb.dx), 'px, back', a.c.state.sw, '| story', a.c.state.story, a.c.state.sph);
  }
}

// 5. Folded notes that stay open: in a story, nothing folds again, scrolling down or back up.
{
  for (const refold of [true, false, null]) {
    const { c, F, el, scroll } = setup(refold === null ? { openStory: 'iditarod-names' } : { openStory: 'iditarod-names', fold: true, refold, blurEdge: 'middle' }), open = c.tl().open;
    c.idle = () => {};
    const n = { unfold: 0, foldTop: 0, capFold: 0, rhUnfold: 0, rhFold: 0 }, back = { unfold: 0, foldTop: 0, capFold: 0 }, path = [];
    const endTop = open + F(c.state.story).endwrap[0].top;
    for (let sy = open; sy < endTop + K.PAUSE + 300; sy += 23) path.push(sy);   // PAUSE is 0 since round 30
    for (let sy = endTop; sy > open; sy -= 23) path.push(sy);
    let down = true;
    path.forEach((sy, q) => { if (q > 0 && sy < path[q - 1]) down = false;
      if (c.state.story === null) return;
      scroll(sy); if (c.state.story === null) return; const sv = c.renderVals().sv, cs = sv.chain[0];
      cs.cards.forEach(b => { if (b.foldOn) { const atTop = /100%/.test(b.F.lt[0].style); (down ? n : back)[atTop ? 'foldTop' : 'unfold']++; } if (b.cap.foldOn) (down ? n : back).capFold++; });
      if (cs.end.foldOn && down) n[/100%/.test(cs.end.F.lt[0].style) ? 'rhFold' : 'rhUnfold']++; });
    if (refold === null) expect(n.unfold + n.foldTop + n.capFold + back.unfold + back.foldTop + back.capFold === 0 && n.rhUnfold > 0 && n.rhFold > 0, 'plain: only The Rabbit Hole folds');
    console.log(refold === null ? 'plain cards: ' : refold ? 'folded notes:' : 'stay open:   ', 'scrolling down', JSON.stringify(n), '| scrolling back up', JSON.stringify(back));
  }
  for (const refold of [true, false]) {
    const c = new Comp({ openStory: 'none', fold: true, refold, blurEdge: 'middle' }); c.later = (ms, fn) => fn();
    sync(() => { c.go(1); c.go(1); });
    const cards = c.renderVals().cards, crease = (cd) => { const m = JSON.stringify(cd.F.lt[1].shade).match(/rgba\(0,0,0,([\d.]+)\) 0px/); return m ? +m[1] : 0; };
    console.log(refold ? 'edition, folded notes:' : 'edition, stay open:   ', cards.map(cd => (cd.isEnd ? 'end' : cd.title.slice(0, 10)) + ' scale ' + num(cd.style, /scale\(([\d.]+)\)/).toFixed(2) + ' crease ' + crease(cd)).join(' | '));
  }
}
// 7. Photos (round 19): the edition never shows the finished story's photo while the next one loads. A
// fake image loader: each photo arrives when the test says so.
{
  const loads = {}, fetched = [];
  global.Image = class { set src(v) { this._src = v; fetched.push(v); loads[v] = () => { const f = this._ok; this._ok = null; if (f) f(); }; } get src() { return this._src; }
    decode() { const self = this; return { then(a) { self._ok = a; } }; } };
  const photo = (v) => { const w = v.curImgs[0].wrap; return 'photo ' + num(w, /opacity: ([\d.]+)/) + (w.includes('transition: none') ? ' (at once)' : ' (fading)'); };
  const blackOf = (c) => num(c.renderVals().blackStyle, /opacity: ([\d.]+)/);
  const readOut = (c, scroll) => { for (let sy = c.tl().open; c.state.story !== null; sy += 40) scroll(sy); };
  for (const mode of ['preloaded', 'slow (300 ms)', 'never arrives']) {
    const { c, scroll } = setup({ openStory: 'iditarod-names' }); c.idle = () => {};
    const next = c.E()[c.state.story + 1], src = next.imgs[0].src;
    c.state.photo = 2;   // the edition had moved on to the story's third photo before it was opened
    scroll(c.tl().open + 100);
    const early = fetched.includes(src);
    if (mode === 'preloaded') loads[src]();
    readOut(c, scroll);
    let v = c.renderVals();
    const at0 = 'black ' + blackOf(c) + ', ' + photo(v) + ', the old photo\'s slot ' + num(v.curImgs[2] && v.curImgs[2].wrap, /opacity: ([\d.]+)/);
    flush(60); const at60 = 'black ' + blackOf(c) + ', ' + photo(c.renderVals());
    let at300 = '', atCap = '', after = '';
    if (mode !== 'preloaded') {
      flush(240); if (mode === 'slow (300 ms)') loads[src](); flush(0);
      at300 = 'black ' + blackOf(c) + ', ' + photo(c.renderVals());
      flush(1000); atCap = 'black ' + blackOf(c) + ', ' + photo(c.renderVals());
      if (mode === 'never arrives') { loads[src](); after = ' | arrives later: ' + photo(c.renderVals()); }
    }
    console.log(mode.padEnd(14), '| fetched while reading:', early, '| switch:', at0, '| 60 ms:', at60, at300 ? '| 300 ms: ' + at300 : '', atCap ? '| 1.3 s: ' + atCap : '', after);
    expect(blackOf(c) === 0, 'black lifts: ' + mode);
  }
  { // swipe to a story whose photo hasn't arrived
    const { c, scroll } = setup({ openStory: 'iditarod-names' }); c.idle = () => {};
    scroll(c.tl().open + 600); const to = c.state.story + 1, src = c.E()[to].imgs[0].src;
    c.later = (ms, fn) => fn();
    c.renderVals().down({ clientX: 330, clientY: 500 }); clock += 200; c.renderVals().move({ clientX: 318, clientY: 502 }); clock += 200; c.renderVals().move({ clientX: 60, clientY: 502 });
    sync(() => c.renderVals().up());
    const v = c.renderVals(); loads[src](); const v2 = c.renderVals();
    console.log('swipe, photo not there yet: edition at', c.state.idx, '|', photo(v), '| once it arrives:', photo(v2));
  }
  delete global.Image;
}

// 8. Down the rabbit hole (round 23).
{
  const ids = (c) => c.E().map(s => s.id.slice(0, 14)).join(', ');
  const relOf = (c) => c.renderVals().sv.chain[0].rel;
  const toEnd = (c, scroll) => { for (let sy = c.tl().open; c.state.story !== null && sy < 60000; sy += 40) { scroll(sy); if (c.state.lay) { const e = c.state.lay.stories[0].endwrap[0]; if (sy >= e.top - 300) return sy; } } };
  const settleIn = (P) => { sync(() => flush(K.DUR + 80 + K.HOLE_OPEN_MS + 20)); P.page(); };
  const swipe = (c, x1, page) => { c.renderVals().down({ clientX: 200, clientY: 500 }); clock += 200; c.renderVals().move({ clientX: 212, clientY: 502 }); clock += 200; c.renderVals().move({ clientX: x1, clientY: 502 });
    const sv = c.renderVals().sv, card = sv.ecards[0]; sync(() => c.renderVals().up()); return card; };
  const P = setup({ openStory: 'iditarod-names' }), { c, scroll } = P; c.idle = () => {};
  const spot = c.state.story;
  toEnd(c, scroll); clock += 1000;
  let rel = relOf(c);
  console.log('Iditarod story, The Rabbit Hole:', rel.items.map(it => it.title.slice(0, 34) + ' [' + it.id + ']').join(' | '));
  rel.items[0].go(); settleIn(P);
  console.log('tap the first: kind', c.state.kind, '| list', ids(c), '| story', c.state.story, c.state.sph, '| way back to', c.state.back.map(b => b.kind + ' ' + b.list[b.idx].id).join(' > '), '| masthead', c.renderVals().edLabel, '| hint:', c.state.toast);
  expect(c.state.kind === 'hole' && c.E()[0].id === rel.items[0].id && c.state.sph === 'open', 'opens the hole story');
  const v0 = c.renderVals(); check(v0, 'hole story');
  console.log('  the edition behind it: cards', v0.cards.length, '(no end card) | counter', JSON.stringify(v0.counter), '| progress', v0.showProgress, '| links', v0.links.length);
  // swipe left, and right: the Iditarod story's card comes in, and the reader is back on the edition at it
  for (const x of [20, 380]) {
    const Q = setup({ openStory: 'iditarod-names' }), d = Q.c; d.idle = () => {};
    toEnd(d, Q.scroll); clock += 1000; relOf(d).items[0].go(); settleIn(Q); Q.scroll(d.tl().open + 700);
    const held = d.storyS().id; let later = []; d.later = (ms, fn) => later.push(fn);
    const card = swipe(d, x);
    const vh = d.renderVals(); check(vh, 'hole handoff');
    console.log('swipe ' + (x < 200 ? 'left' : 'right') + ' in it: card coming in', card ? card.title.slice(0, 30) : 'NONE', '| phase', d.state.sph, '| story layer still shows', vh.sv.chain[0] && vh.sv.chain[0].title.slice(0, 30), '(held: ' + (d.storyS().id === held) + ')',
      '| edition now', d.state.kind, 'at', d.state.idx, d.E()[d.state.idx].id);
    later.forEach(f => f()); Q.page();
    console.log('  after the handoff: story', d.state.story, '| toast:', d.state.toast, '| back', d.state.back.length);
    expect(d.state.kind === 'main' && d.state.idx === spot && d.state.story === null, 'swipe out of the hole lands at the spot');
  }
  // read on past its end: back to the spot, from black
  {
    const Q = setup({ openStory: 'iditarod-names' }), d = Q.c; d.idle = () => {};
    toEnd(d, Q.scroll); clock += 1000; relOf(d).items[0].go(); settleIn(Q);
    const hs = d.E()[0];
    for (let sy = d.tl().open; d.state.story !== null && sy < 60000; sy += 40) Q.scroll(sy);
    const b = d.state.black; flush(100);
    console.log('read past the end of', hs.id, ': back on', d.state.kind, 'at', d.state.idx, d.E()[d.state.idx].id, '| black', b, '->', d.state.black, '| toast:', d.state.toast);
    expect(d.state.kind === 'main' && d.state.idx === spot, 'reading on out of the hole lands at the spot');
  }
  // scroll back up past its headline: it folds back into its card, then back to the spot
  {
    const Q = setup({ openStory: 'iditarod-names' }), d = Q.c; d.idle = () => {};
    toEnd(d, Q.scroll); clock += 1000; relOf(d).items[0].go(); settleIn(Q);
    Q.scroll(d.tl().open + 600);
    for (let y = d.tl().open + 600; y >= 0 && d.state.story !== null; y -= 8) Q.scroll(y);
    const k1 = d.state.kind; flush(K.DUR + 100);
    console.log('scroll back up past its headline: folds onto', k1, '| then', d.state.kind, 'at', d.state.idx, d.E()[d.state.idx].id, '| black', d.state.black, '| toast:', d.state.toast);
    expect(d.state.kind === 'main' && d.state.idx === spot, 'folding back out of the hole lands at the spot');
  }
  // deeper: a hole story's own Rabbit Hole, never offering the story the reader went down from
  {
    const Q = setup({ openStory: 'pebble' }), d = Q.c; d.idle = () => {};
    const sp = d.state.story; toEnd(d, Q.scroll); clock += 1000;
    const r0 = relOf(d); r0.items.find(it => it.id === 'epa-to-issue-long').go(); settleIn(Q);
    toEnd(d, Q.scroll); clock += 1000;
    const r1 = relOf(d);
    console.log('Pebble > EPA 2023: its Rabbit Hole', r1.items.map(it => it.id).join(', '), '| offers Pebble (where they went down)?', r1.items.some(it => it.id === 'pebble'));
    r1.items[0].go(); settleIn(Q);
    console.log('  deeper, to', d.E()[0].id, '| way back still', d.state.back.map(b => b.list[b.idx].id).join(' > '));
    for (let sy = d.tl().open; d.state.story !== null && sy < 60000; sy += 40) Q.scroll(sy);
    flush(100); console.log('  read on: back on', d.state.kind, 'at', d.E()[d.state.idx].id);
    expect(d.state.idx === sp && d.state.kind === 'main', 'deeper keeps the way back');
  }
  // nothing left in a hole story's Rabbit Hole but the story they came from: what's next in the edition instead
  {
    const Q = setup({ openStory: 'clemency' }), d = Q.c; d.idle = () => {};
    toEnd(d, Q.scroll); clock += 1000; relOf(d).items[0].go(); settleIn(Q);
    toEnd(d, Q.scroll); clock += 1000; const r = relOf(d);
    console.log('Clemency > ' + d.E()[0].id + ': ' + r.sub + ' |', r.items.map(it => it.title.slice(0, 26)).join(' | '));
    r.items[0].go(); flush(100);
    console.log('  tap the first: on', d.state.kind, 'at', d.state.idx, d.E()[d.state.idx].id, '| story', d.state.story);
  }
  // a story with no related stories: what's next in the edition, tapping one goes there (not a detour)
  {
    const Q = setup({ openStory: 'this-weekend-around-anchorage' }), d = Q.c; d.idle = () => {};
    toEnd(d, Q.scroll); clock += 1000; const r = relOf(d);
    console.log('weekend story:', r.sub, '|', r.items.map(it => it.title.slice(0, 26)).join(' | '));
    r.items[1].go(); flush(100);
    console.log('  tap the second: on', d.state.kind, 'at', d.state.idx, d.E()[d.state.idx].id);
  }
}
// 8b. Every story The Rabbit Hole links to renders, in every version: down the hole from the Iditarod story,
// through its lead and to its end, mid-swipe both ways, and back to the edition.
{
  let n = 0;
  for (const [vn, vp] of Object.entries(VERS)) for (const s of EDS[2]) {
    const P = setup(Object.assign({ openStory: 'iditarod-names' }, vp)), c = P.c; c.idle = () => {};
    c.enterHole(s.id); sync(() => flush(K.DUR + 80 + K.HOLE_OPEN_MS + 20)); P.page();
    if (c.state.kind !== 'hole' || c.state.sph !== 'open') { expect(false, 'hole opens ' + s.id); continue; }
    const open = c.tl().open;
    for (let sy = open - 1; sy > 0; sy -= 61) { P.scroll(sy); check(c.renderVals(), `${vn} hole ${s.id} lead sy=${sy}`); }
    for (const f of [0.2, 0.7]) for (const dir of [1, -1]) { const b = c.state.back[0]; c.state.sw = { to: -1, home: true, s: b.list[b.idx], dir, dx: -dir * f * 390, pose: c.poseOf(b.list[b.idx], 0) }; check(c.renderVals(), `${vn} hole ${s.id} swipe`); }
    c.state.sw = null;
    for (let sy = open; sy < 60000 && c.state.story !== null; sy += 53) { P.scroll(sy); check(c.renderVals(), `${vn} hole ${s.id} sy=${sy}`); }
    flush(100); check(c.renderVals(), `${vn} hole ${s.id} back`);
    expect(c.state.kind === 'main' && c.E()[c.state.idx].id === 'iditarod-names', 'back from ' + s.id); n++;
  }
  console.log('rendered', n, 'trips down the rabbit hole (' + EDS[2].length + ' stories x 3 versions), each back on the edition at the Iditarod story');
}
// 9. Saved Edition and Clippings Edition (round 23).
{
  const lk = (v) => v.links.map(l => l.label).join(' + ');
  const P = setup({ openStory: 'none' }), { c } = P; c.idle = () => {};
  const go = (label) => { clock += 1000; c.renderVals().links.find(l => l.label === label).go(); flush(K.DUR + 100); };
  let v = c.renderVals();
  console.log('edition masthead:', v.edLabel, '|', v.counter, '|', lk(v), '| first card badges: saved', v.cards[0].isSaved, 'clipped', v.cards[0].isClipped);
  sync(() => { c.go(1); c.go(1); }); flush(3000); const at = c.state.idx;
  go('Saved Edition'); v = c.renderVals();
  console.log('Saved Edition:', v.edLabel, '|', v.counter, '|', lk(v), '|', c.E().map(s => s.id).join(', '), '| badges', v.cards.filter(x => x.isStory).map(x => (x.isSaved ? 'S' : '-') + (x.isClipped ? 'C' : '-')).join(' '));
  check(v, 'saved shelf');
  clock += 1000; v.cards[0].unsave(); v = c.renderVals();
  console.log('  tap the badge: saved', JSON.stringify(Object.keys(c.state.saved)), '| still in the list', c.n(), '| badge now', v.cards[0].isSaved, '| toast:', c.state.toast);
  go('Clippings Edition'); v = c.renderVals();
  console.log('Clippings Edition:', v.edLabel, '|', lk(v), '|', c.E().map(s => s.id).join(', '), '| badges', v.cards.filter(x => x.isStory).map(x => (x.isSaved ? 'S' : '-') + (x.isClipped ? 'C' : '-')).join(' '));
  c.state.idx = c.n(); v = c.renderVals(); console.log('  end card:', v.end.title, '|', v.end.text, '|', v.end.primary, '/', v.end.secondary);
  go('Today’s edition'); v = c.renderVals();
  console.log('back:', c.state.kind, 'at', c.state.idx, '(was ' + at + ') |', v.edLabel, '|', lk(v));
  expect(c.state.kind === 'main' && c.state.idx === at, 'back from the shelves to the same spot');
  // empty Saved Edition
  c.state.saved = {}; go('Saved Edition'); v = c.renderVals();
  console.log('empty Saved Edition:', v.edLabel, '| counter', JSON.stringify(v.counter), '|', v.end.title, '|', v.end.text); check(v, 'empty shelf');
  go('Today’s edition');
  // the badge on a side card does nothing (the card's tap moves to it instead)
  c.state.saved = { 'pebble': 50 }; c.state.idx = 1; v = c.renderVals(); clock += 1000;
  const side = v.cards.find(x => x.title && x.title.startsWith('Federal judge')); side.unsave();
  console.log('badge on a side card: still saved', !!c.state.saved['pebble']);
  // Save on the edition card; it leads the next edition once, then waits in Saved Edition only
  const Q = setup({ openStory: 'none' }), d = Q.c; d.idle = () => {};
  sync(() => { d.go(1); d.go(1); }); flush(3000); clock += 1000; let w = d.renderVals(), mid = w.cards[d.state.idx - Math.max(0, d.state.idx - 2)];
  mid.save(); w = d.renderVals(); mid = w.cards[d.state.idx - Math.max(0, d.state.idx - 2)];
  console.log('Save on', d.E()[d.state.idx].id + ':', d.state.toast, '| button', mid.saveLabel, /FBF3E0/.test(mid.saveBtn) ? '(gold)' : '', '| badge', mid.isSaved);
  clock += 1000; mid.clip(); w = d.renderVals(); mid = w.cards[d.state.idx - Math.max(0, d.state.idx - 2)];
  console.log('Clip it too:', d.state.toast, '| clip button', /E8EFF6/.test(mid.clipBtn) ? 'blue' : 'plain', '| badges', mid.isSaved, mid.isClipped);
  clock += 1000; mid.clip();
  const sid = d.E()[d.state.idx].id;
  d.state.idx = d.n(); let en = d.renderVals().end; console.log('end of the morning edition:', en.text, '|', en.primarySub);
  en.doPrimary(); flush(2000);
  console.log('edition 2:', d.E().map(s => s.id.slice(0, 12) + (s.carried ? '*' : '')).join(', '), '| led', JSON.stringify(Object.keys(d.state.led)));
  expect(d.E()[0].id === sid, 'a saved story leads the next edition');
  d.state.idx = d.n(); en = d.renderVals().end; en.doPrimary(); flush(2000);
  console.log('edition 3 (not read in edition 2):', d.E().map(s => s.id.slice(0, 12) + (s.carried ? '*' : '')).join(', ') || '(none)', '| still in Saved Edition:', d.shelf('saved').map(s => s.id).join(', '));
  expect(!d.E().some(s => s.id === sid) && d.shelf('saved').some(s => s.id === sid), 'leads once, then stays in Saved Edition');
}
// Reading two-thirds of a saved story takes it out of the Saved Edition; a clipped one stays in the Clippings Edition (round 25).
for (const clipFirst of [false, true]) {
  const P = setup({ openStory: 'housing-density' }), { c, scroll } = P; c.idle = () => {};
  if (clipFirst) c.state.clipped['housing-density'] = 99;
  const D = c.storyData(c.E()[c.state.story]); let hit = null, frac = null;
  for (let sy = c.tl().open; c.state.story !== null && sy < 60000; sy += 10) {
    scroll(sy);
    if (c.state.read['housing-density'] && hit === null) {
      const L = c.state.lay.stories[0], nT = D.cards.filter(x => !x.author).length, a = L.segs[0], z = L.segs[nT - 1];
      hit = sy; frac = (sy + K.H / 2 - a.top) / (z.top + z.h - a.top);
    }
  }
  console.log((clipFirst ? 'saved and clipped' : 'saved').padEnd(18), '| read at scrollTop', hit, '(' + (frac * 100).toFixed(1) + '% of the text) | still saved:', !!c.state.saved['housing-density'], '| still clipped:', !!c.state.clipped['housing-density'], '| toast:', c.state.toast || '-');
  expect(!c.state.saved['housing-density'] && !!c.state.clipped['housing-density'] === clipFirst, 'two-thirds rule ' + clipFirst);
}
{ // saved while reading it (under two-thirds): it still leads the next edition
  const P = setup({ openStory: 'pebble' }), { c, scroll } = P; c.idle = () => {};
  scroll(c.tl().open + 300); clock += 1000; c.renderVals().sv.chain[0].save();
  const t = c.state.toast; scroll(c.tl().open + 500); c.backToEdition();
  console.log('saved while reading (not read yet):', t, '| leads next:', c.nextEdition().saved.map(s => s.id).join(', '));
}
// 10. Photos in story view (rounds 26 and 27). Every gap in every story: the photo zooms out with the scroll, is
// whole from HOLD / 2 before the middle of the gap, and stays whole from there on (round 27); its caption stops
// right under it; nothing zooms at the start of a story or in its lead.
const rectOf = (st) => { const n = (re) => +(st.match(re) || [0, NaN])[1];
  const l = n(/left: ([-\d.]+)px/), t = n(/top: ([-\d.]+)px/), w = n(/width: ([-\d.]+)px/), h = n(/height: ([-\d.]+)px/);
  const m = st.match(/translate\(([-\d.]+)px, ([-\d.]+)px\) scale\(([\d.]+)\)/);
  return m ? { x: l + +m[1], y: t + +m[2], w: w * +m[3], h: h * +m[3] } : { x: l, y: t, w, h }; };
{
  let gaps = 0, leadZoom = 0, startZ = 0, curve = 0, fit = 0, shownK = 0, leadCap = 0; const capRows = [];
  for (const ed of [0, 1]) EDS[ed].forEach((s) => {
    { const { c, scroll } = setup({ openStory: s.id }); c.idle = () => {};
      for (let sy = c.tl().open - 1; sy > 0 && c.state.story !== null; sy -= 41) { scroll(sy); const B = c.renderVals().sv.bgs; (B[0] ? B[0].photos : []).forEach(P => { if (/transform-origin: 0 0/.test(P.style)) leadZoom++; }); } }
    const { c, scroll } = setup({ openStory: s.id }); c.idle = () => {};
    const open = c.tl().open, S = c.E()[c.state.story], D = c.storyData(S);
    scroll(open); const L = c.state.lay.stories[0];
    { const B0 = c.renderVals().sv.chain[0].cards[0]; if (B0.gap && L.segs[0].top + L.segs[0].h - open + num(B0.gapA, /height: ([\d.]+)px/) < K.H) leadCap++; }
    for (let k = 0; k < D.m; k++) startZ = Math.max(startZ, c.zoomOf(S, D, L, k, open).z);
    for (let k = 0; k < D.m; k++) {
      if (!D.cards[k].gap) continue; gaps++;
      const Lk = L.segs[k], at = (d) => Lk.top + Lk.h - K.GAP_MID - d, z = (d) => c.zoomOf(S, D, L, k, at(d)).z;
      const out = K.HOLD / 2 + K.Z_D;
      let ok = z(0) === 1 && z(K.HOLD / 2) === 1 && z(-K.HOLD / 2) === 1 && z(-out) === 1 && z(-out - 600) === 1 && z(out) === 0 && z(out + 60) === 0;
      if (k > 0) ok = ok && z(K.HOLD / 2 + K.Z_D / 2) === 0.5;
      for (let d = -900; d < 600; d += 7) { const a = z(d), b = z(d + 7); if (!(a >= 0 && a <= 1) || b > a || (d <= K.HOLD / 2 && a !== 1)) ok = false; }
      if (!ok) { curve++; console.log('BAD curve', s.id, k, [600, 380, 240, 100, 0, -100, -240, -380, -800].map(d => z(d).toFixed(2)).join(' ')); }
      // At the middle of the gap: the photo is the one showing, whole, centered with its caption right under it,
      // between the card above and the next card. The caption's flow position reaches that spot just as the
      // photo becomes whole, and it's fully there.
      scroll(at(0)); const sv = c.renderVals().sv, P = sv.bgs[0].photos[k], R = rectOf(P.style), C = c.state.lay.stories[0].caps[k], Bc = sv.chain[0].cards[k];
      if (!/opacity: 1;/.test(P.wrap)) shownK++;
      const hasCap = !!(D.cards[k].img.cap || D.cards[k].img.credit), capS = hasCap ? C.h + K.CAP_GAP : 0, lo = K.GAP_MID + 16, hi = K.H - K.GAP_MID - 16;
      const inside = R.x > -0.6 && R.x + R.w < K.W + 0.6 && R.y > lo - 0.6 && R.y + R.h + capS < hi + 0.6;
      const fills = Math.abs(R.w - K.W) < 1 || Math.abs(R.h - (hi - lo - capS)) < 1;
      const centered = Math.abs((R.y - lo) - (hi - R.y - R.h - capS)) < 1;
      const faded = !P.fill || /opacity: 0\.000;/.test(P.fillStyle);
      const capT = num(Bc.cap.wrap, /top: ([\d.]+)px/), sp = num(Bc.gapA, /height: ([\d.]+)px/), gB = num(Bc.gapB, /height: ([\d.]+)px/);
      const capOk = !hasCap || (Math.abs(capT - (R.y + R.h + K.CAP_GAP)) <= 0.6 && K.GAP_MID + K.HOLD / 2 + sp === capT && sp + C.h + gB === K.GAP_TOTAL + K.OVER && /opacity: 1\.000;/.test(Bc.cap.wrap));
      if (hasCap) capRows.push(capT + C.h);
      if (!(inside && fills && centered && faded && capOk)) { fit++; console.log('BAD whole photo', s.id, k, JSON.stringify(R), 'caption', capT, 'space', sp, gB, inside, fills, centered, faded, capOk); }
      // reading on: the photo is still whole when the next card has covered the screen, and the caption has faded
      scroll(at(-500)); const P2 = c.renderVals().sv.bgs[0].photos[k], R2 = rectOf(P2.style), B2 = c.renderVals().sv.chain[0].cards[k];
      if (Math.abs(R2.w - R.w) > 0.5 || Math.abs(R2.y - R.y) > 0.5 || !/opacity: 0\.000;/.test(B2.cap.wrap)) { fit++; console.log('BAD read on', s.id, k, JSON.stringify(R2), B2.cap.wrap.slice(-20)); }
      check(c.renderVals(), 'whole ' + s.id + ' ' + k);
    }
  });
  console.log('photo zoom:', gaps, 'gaps in', EDS[0].length + EDS[1].length, 'stories | curve wrong', curve, '| whole photo out of place', fit, '| wrong photo showing', shownK, '| zoomed in the lead', leadZoom, '| zoom at story start', startZ, '| lead caption on screen at the start', leadCap, '| caption bottoms', Math.min(...capRows) + '-' + Math.max(...capRows));
  expect(gaps > 20 && !curve && !fit && !shownK && !leadZoom && startZ === 0 && !leadCap, 'photo zoom');
  // One gap's zoom and frame as the reader scrolls through it.
  const { c, scroll } = setup({ openStory: 'iditarod-names' }); c.idle = () => {}; scroll(c.tl().open);
  const S = c.E()[c.state.story], D = c.storyData(S), L = c.state.lay.stories[0], k = 1, Lk = L.segs[k];
  console.log('iditarod gap 1 (d = card above bottom - 40; photo w x h @ top; caption top, opacity):\n  ' + [420, 300, 200, 100, 0, -100, -200, -300, -420].map(d => {
    scroll(Lk.top + Lk.h - K.GAP_MID - d); const v = c.renderVals().sv, R = rectOf(v.bgs[0].photos[k].style), Bc = v.chain[0].cards[k];
    const capY = Math.max(Lk.top + Lk.h - c.state.sy + num(Bc.gapA, /height: ([\d.]+)px/), num(Bc.cap.wrap, /top: ([\d.]+)px/));
    return d + ': z ' + c.zoomOf(S, D, L, k, c.state.sy).z.toFixed(2) + ' ' + Math.round(R.w) + 'x' + Math.round(R.h) + '@' + Math.round(R.y) + ' cap ' + Math.round(capY) + ' ' + num(Bc.cap.wrap, /opacity: ([\d.]+)/); }).join('\n  '));
}
// The catch: a reader who stops within CATCH of a gap's middle is eased there; further away, or already there,
// nothing moves.
{
  const { c, el, scroll } = setup({ openStory: 'iditarod-names' }); scroll(c.tl().open);
  const L = c.state.lay.stories[0], Lk = L.segs[1], mid = Lk.top + Lk.h - K.GAP_MID, res = [];
  for (const d of [60, -60, 139, -139, 145, 300, 0]) {
    scroll(mid - d); sync(() => flush(1200));
    const want = Math.abs(d) <= K.CATCH ? mid : mid - d; res.push(d + ' -> ' + (mid - el.scrollTop));
    expect(el.scrollTop === want, 'catch ' + d + ' landed ' + el.scrollTop + ' want ' + want);
  }
  console.log('catch (stopped at d -> ended at d):', res.join(', '));
}
// Tapping the whole photo opens the viewer, growing out of the photo's place; the rest melts away. Then
// pinching, panning, a trackpad pinch, a double tap, and the X and Escape back to the story.
{
  const { c, el, scroll } = setup({ openStory: 'iditarod-names' }); c.idle = () => {}; scroll(c.tl().open);
  const L = c.state.lay.stories[0], k = 1, Lk = L.segs[k], mid = Lk.top + Lk.h - K.GAP_MID;
  const card = () => c.renderVals().sv.chain[0].cards[k];
  scroll(mid - 300); card().tapPhoto(); expect(!c.state.view && !/zoom-in/.test(card().gapStyle), 'no viewer while it is zoomed in');
  c.renderVals().sv.chain[0].cards[c.storyData(c.E()[c.state.story]).cards.findIndex(x => !x.gap)].tapPhoto(); expect(!c.state.view, 'a card without a photo');
  scroll(mid - 25); expect(/zoom-in/.test(card().gapStyle), 'zoom-in cursor when whole');
  const before = rectOf(c.renderVals().sv.bgs[0].photos[k].style);
  card().tapPhoto(); let v = c.renderVals().vw; const start = rectOf(v.img);
  expect(c.state.view && c.state.view.ph === 'in' && Math.abs(start.x - before.x) + Math.abs(start.y - before.y) + Math.abs(start.w - before.w) < 1, 'the viewer starts where the photo is');
  flush(30); v = c.renderVals().vw; const V = c.viewFit(c.viewIm()), sv = c.renderVals().sv;
  expect(c.state.view.ph === 'open' && c.state.view.s === 1 && /opacity: 0;/.test(sv.layer) && /pointer-events: none/.test(sv.layer) && /opacity: 1;/.test(v.bg), 'viewer open, story melted away');
  console.log('viewer:', 'from', JSON.stringify(c.state.view.from, (key, x) => typeof x === 'number' ? +x.toFixed(2) : x), '| fit', JSON.stringify(V, (key, x) => typeof x === 'number' ? +x.toFixed(1) : x), '| band', c.bandH(c.viewIm()), '| caption', (v.cap || '').slice(0, 40) + '...', '|', v.credit);
  check(c.renderVals(), 'viewer open');
  const T = { getBoundingClientRect: () => ({ left: 0, top: 0, width: K.W, height: K.H }) };
  const ev = (x, y, id) => ({ clientX: x, clientY: y, pointerId: id, currentTarget: T });
  const vs = () => c.state.view, sx = (px) => V.x + vs().x + vs().s * (px - V.x);   // where a point of the fitted photo is now
  // the story's own gestures wait while the viewer is open
  c.renderVals().down(ev(100, 400, 9)); expect(c.swX === null || c.swX === undefined, 'story ignores the viewer\'s pointers');
  // pinch: fingers 100 apart, then 200 apart and moved 50 right
  const p0 = 200; c.renderVals().vw.down(ev(150, 400, 1)); c.renderVals().vw.down(ev(250, 400, 2)); c.renderVals().vw.move(ev(350, 400, 2));
  const spot = V.x + (p0 - V.x);   // the photo point that was between the fingers (at scale 1)
  expect(Math.abs(vs().s - 2) < 1e-9 && Math.abs(sx(spot) - 250) < 0.01, 'pinch to 2x keeps the spot between the fingers: ' + vs().s + ' ' + sx(spot));
  const pinched = Object.assign({}, vs()); c.renderVals().vw.up(ev(350, 400, 2));
  c.renderVals().vw.move(ev(90, 400, 1)); expect(Math.abs(vs().x - (pinched.x - 60)) < 1e-6, 'drag pans');
  c.renderVals().vw.move(ev(-2000, -2000, 1)); const w2 = V.w * vs().s;
  expect(Math.abs(V.x + vs().x + w2 - K.W) < 1e-6, 'clamped at the right edge');
  c.renderVals().vw.up(ev(0, 0, 1));
  // pinching back in past 1x stops at the fitted photo
  c.renderVals().vw.down(ev(100, 400, 1)); c.renderVals().vw.down(ev(300, 400, 2)); c.renderVals().vw.move(ev(110, 400, 2));
  expect(vs().s === 1 && Math.abs(vs().x) < 1e-9 && Math.abs(vs().y) < 1e-9, 'pinch in stops at 1x, fitted: ' + JSON.stringify(vs()));
  c.renderVals().vw.up(ev(0, 0, 1)); c.renderVals().vw.up(ev(0, 0, 2));
  // a trackpad pinch (ctrl + wheel), then a two-finger trackpad pan
  let prevented = 0; const wev = (o) => Object.assign({ deltaMode: 0, clientX: 195, clientY: 400, currentTarget: T, preventDefault: () => prevented++ }, o);
  c.renderVals().vw.wheel(wev({ ctrlKey: true, deltaY: -100 })); expect(Math.abs(vs().s - Math.E) < 1e-9 && prevented === 1, 'trackpad pinch ' + vs().s);
  const xw = vs().x; c.renderVals().vw.wheel(wev({ deltaX: 40, deltaY: 0 })); expect(Math.abs(vs().x - (xw - 40)) < 1e-6, 'trackpad pan');
  c.renderVals().vw.wheel(wev({ ctrlKey: true, deltaY: 5000 })); expect(vs().s === 1, 'trackpad pinch out stops at 1x');
  // double tap in, double tap out
  const tap = (x, y) => { c.renderVals().vw.down(ev(x, y, 1)); c.renderVals().vw.up(ev(x, y, 1)); clock += 120; };
  tap(120, 380); tap(122, 381); const sTap = vs().s; clock += 1000; tap(200, 400); tap(200, 400);
  expect(Math.abs(sTap - 2.5) < 1e-9 && vs().s === 1, 'double tap ' + sTap + ' then ' + vs().s);
  check(c.renderVals(), 'viewer after gestures');
  // the X: shrinks back into the story where the reader was
  const syWas = el.scrollTop; c.renderVals().vw.close(); expect(c.state.view.ph === 'out' && c.state.view.s === c.state.view.from.s, 'closing');
  check(c.renderVals(), 'viewer closing'); flush(400);
  expect(c.state.view === null && el.scrollTop === syWas && !/opacity: 0;/.test(c.renderVals().sv.layer) && !c.renderVals().vw.on, 'closed, back in the story');
  // Escape, on a computer
  c.componentDidMount(); clearTimeout(c.kick); card().tapPhoto(); flush(30); c.onKey({ key: 'Escape' }); flush(400);
  expect(c.state.view === null, 'Escape closes the viewer');
  // the catch and the story's settle wait while the viewer is open
  scroll(mid - 60); card().tapPhoto(); const yv = el.scrollTop; sync(() => flush(1200)); expect(el.scrollTop === yv || !c.state.view, 'no catch under the viewer');
  console.log('viewer gestures: pinch', pinched.s, '| pan clamp ok | trackpad', Math.E.toFixed(3), '| double tap', sTap, '| closed', c.state.view === null || c.state.view.ph);
}
// A short Rabbit Hole is all open by the time it stops; a tall one too.
for (const rh of [180, 380, 700]) {
  const { c, F, scroll, rests } = setup({ openStory: 'iditarod-names' }); c.idle = () => {};
  const f = F(c.state.story); f.end[0].h = rh; f.endwrap[0].h = rh + K.PAUSE; scroll(c.tl().open);
  const EW = c.state.lay.stories[0].endwrap[0], T = Math.max(K.S_TOP, Math.round((K.H - rh) / 2));
  let seen = 0, parked = 0, foldedParked = 0;
  for (let sy = EW.top - K.H - 50; sy < EW.top - T + 60; sy += 5) {
    const n0 = rests.length; scroll(sy); const e = c.renderVals().sv.chain[0].end, natT = c.state.lay.stories[0].endwrap[0].top - c.state.sy;
    if (e.foldOn) seen++;
    if (rests.length > n0) { parked++; if (e.foldOn || natT !== T) foldedParked++; }
  }
  console.log('Rabbit Hole ' + rh + 'px: unfolding frames', seen, '| rested', parked, 'time(s), its top at', T, '| folded or off the middle then', foldedParked);
  expect(seen > 0 && parked === 1 && foldedParked === 0, 'Rabbit Hole ' + rh + ' open when it rests');
}
// 11. The same photo on the edition and in the story (round 28): one framing per photo, the more zoomed in of the
// two layouts'; and opening a story stops the edition photo's drift where it is on screen, with the story's
// lead photo drawn exactly there, so swiping up never zooms or moves the photo.
{
  const box = (st) => { const n = (re) => +(st.match(re) || [0, NaN])[1];
    const l = n(/left: ([-\d.]+)px/), t = n(/top: ([-\d.]+)px/), w = n(/width: ([-\d.]+)px/), h = n(/height: ([-\d.]+)px/);
    const m = st.match(/translate\(([-\d.]+)px, ([-\d.]+)px\) scale\(([\d.]+)\)/), s = m ? +m[3] : 1, tx = m ? +m[1] : 0, ty = m ? +m[2] : 0;
    return /transform-origin: 0 0/.test(st) ? { x: l + tx, y: t + ty, w: w * s, h: h * s } : { x: l + tx + w * (1 - s) / 2, y: t + ty + h * (1 - s) / 2, w: w * s, h: h * s }; };
  const near = (a, b, tol) => Math.abs(a.x - b.x) <= tol && Math.abs(a.y - b.y) <= tol && Math.abs(a.w - b.w) <= tol && Math.abs(a.h - b.h) <= tol;
  const { frameFor, STORY_G } = new Function(js + '\nreturn { frameFor, STORY_G };')();
  let photos = 0, notMax = 0, opens = 0, mism = [], held = 0, resumed = 0, zoomJump = 0;
  { const c = new Comp({ openStory: 'none' }); EDS.forEach(list => list.forEach(s => s.imgs.forEach((im) => { photos++; const F = c.frameOf(im), a = frameFor(im, c.geom()), b = frameFor(im, STORY_G); if (F.s !== Math.max(a.s, b.s)) notMax++; }))); }
  for (const ed of [0, 1]) EDS[ed].forEach((s, i) => {
    s.imgs.forEach((im) => { });
    if (ed === 1) return;   // the morning edition's stories, opened from the edition
    for (const how of ['swipe', 'tap']) {
      const d = new Comp({ openStory: 'none' }); d.later = () => {}; d.idle = () => {};
      Object.assign(d.state, { idx: i, photo: 0, poses: [d.poseOf(s, 0)], snap: -1 }); d.leg = null;
      d.step(); clock += 3700;   // partway along a drift leg
      const g = d.leg, t = 3700 / K.DUR / (9000 / K.DUR), onScreen = { s: g.from.s + (g.to.s - g.from.s) * t, x: g.from.x + (g.to.x - g.from.x) * t, y: g.from.y + (g.to.y - g.from.y) * t };
      if (how === 'swipe') d.dragOpen(120); else d.openStory(i);
      opens++;
      const v = d.renderVals(), edImg = v.curImgs[0], stImg = v.sv.bgs[0].photos[0];
      const fr = d.state.poses[0], heldOk = d.state.snap === 0 && /transition: none/.test(edImg.style) && Math.abs(fr.s - onScreen.s) < 1e-9 && Math.abs(fr.x - onScreen.x) < 1e-9 && Math.abs(fr.y - onScreen.y) < 1e-9;
      if (heldOk) held++;
      const A = box(edImg.style), B = box(stImg.style);
      if (!near(A, B, 0.06) || edImg.fill !== stImg.fill) mism.push(s.id + ' ' + how + ' ' + JSON.stringify(A) + ' vs ' + JSON.stringify(B));
      if (how === 'tap') {
        // reading: the edition's drift holds; the story's lead photo doesn't move; its zoom-out starts from exactly there
        const P = setup({ openStory: 'none' }), q = P.c; q.idle = () => {}; q.later = (ms, fn) => fn();
        Object.assign(q.state, { idx: i, photo: 0, poses: [Object.assign({}, fr)], snap: 0 }); q.leg = null;
        q.openStory(i); Object.assign(q.state, { sph: 'open', op: 1 }); P.page(); P.scroll(q.tl().open);
        const before = q.renderVals().sv.bgs[0].photos[0].style; q.step(); q.step(); const after = q.renderVals().sv.bgs[0].photos[0].style;
        if (before !== after || q.state.poses[0] !== q.state.poses[0]) held = -999;
        const D = q.storyData(q.E()[q.state.story]), L = q.state.lay.stories[0], Lk = L.segs[0], S = q.E()[q.state.story];
        if (D.cards[0].gap) {
          let sy = Lk.top + Lk.h - K.GAP_MID - (K.HOLD / 2 + K.Z_D) + 2; while (q.zoomOf(S, D, L, 0, sy).z === 0) sy++;
          P.scroll(sy); const Z = box(q.renderVals().sv.bgs[0].photos[0].style), B0 = box(before);
          if (!near(Z, B0, 1.5)) { zoomJump++; console.log('BAD zoom start', s.id, JSON.stringify(Z), JSON.stringify(B0)); }
        }
        // back on the edition (scrolling up past the headline), the drift picks up from the held pose
        Object.assign(q.state, { story: null, sph: null, op: 0, lay: null, sy: 0 }); P.page(); q.step();
        if (q.leg && q.leg.from === q.state.poses[0] || (q.leg && q.leg.from.s === fr.s && q.leg.from.x === fr.x && q.state.snap === -1)) resumed++;
      }
    }
  });
  console.log('one framing:', photos, 'photos, not the more zoomed', notMax, '| opened', opens, 'times: drift held where it was on screen', held, '| edition and story photo differ', mism.length, '| drift resumes on the edition', resumed, '| zoom-out starting off the photo', zoomJump);
  mism.slice(0, 4).forEach(m => console.log('BAD', m));
  expect(notMax === 0 && held === opens && mism.length === 0 && resumed === EDS[0].length && zoomJump === 0, 'edition and story photo the same');
}
// 12. The Rabbit Hole, a bonus at the end (round 29): in every story it comes on screen, folded and unfolding, just
// as the bottom of the story's last card (the author card) is three-quarters of the way up the screen.
{
  let stories = 0, off = 0, notFolded = 0, early = 0; const rows = [];
  for (const ed of [0, 1]) EDS[ed].forEach((s) => {
    const { c, scroll } = setup({ openStory: s.id }); c.idle = () => {};
    scroll(c.tl().open); const L = c.state.lay.stories[0], last = L.segs[L.segs.length - 1], EW = L.endwrap[0];
    const D = c.storyData(c.E()[c.state.story]), auth = D.cards[D.cards.length - 1].author;
    // the first scroll position where The Rabbit Hole's top is on screen
    const enter = EW.top - K.H + 1;
    scroll(enter - 1); if (EW.top - c.state.sy < K.H || c.state.story === null) early++;   // still below the screen
    scroll(enter); const at = c.renderVals().sv.chain[0], bio = last.top + last.h - c.state.sy;
    stories++; rows.push(bio);
    if (Math.abs(bio - K.H / 4) > 2) { off++; console.log('BAD end gap', s.id, 'last card bottom at', bio, auth ? '(author card)' : '(story card)'); }
    if (!at.end.foldOn) notFolded++;
  });
  console.log('The Rabbit Hole comes on screen in', stories, 'stories with the last card\'s bottom at', Math.min(...rows), '-', Math.max(...rows), 'px (3/4 up: ' + K.H / 4 + ') | off', off, '| not folded as it comes in', notFolded, '| on screen early', early, '| END_GAP', K.END_GAP);
  expect(stories > 0 && off === 0 && notFolded === 0 && early === 0, 'The Rabbit Hole comes in at 3/4');
}
// 13. The Rabbit Hole's rest (round 30): in every story, reading on, the page stops once, as The Rabbit Hole reaches
// the middle of the screen (open, not folded), holds still for a second however the reader scrolls, then scrolls
// on; a trackpad's leftover momentum keeps it still until it dies away; it rests again only after going back below
// the screen.
{
  let stories = 0, offMid = 0, folded = 0, notHeld = 0, notFreed = 0, twice = 0, again = 0, flow = 0; const tops = [];
  for (const ed of [0, 1]) EDS[ed].forEach((s) => {
    const P = setup({ openStory: s.id }), { c, el, scroll } = P; c.idle = () => {}; c.holdRest = true;
    const open = c.tl().open; scroll(open);
    const L = c.state.lay.stories[0], EW = L.endwrap[0], rh = L.end[0].h, T = Math.max(K.S_TOP, Math.round((K.H - rh) / 2)), at = EW.top - T;
    let hit = null;
    for (let sy = open; sy < EW.top + EW.h && c.state.story !== null; sy += 37) { scroll(sy); if (c.state.rest) { hit = sy; break; } }
    stories++;
    if (hit === null) { offMid++; console.log('BAD no rest', s.id); return; }
    const natT = EW.top - c.state.sy; tops.push(natT);
    if (c.state.sy !== at || el.scrollTop !== at || (rh <= K.H - 2 * K.S_TOP && Math.abs(natT + rh / 2 - K.H / 2) > 1)) { offMid++; console.log('BAD rest at', s.id, c.state.sy, at, natT); }
    const v = c.renderVals();
    if (v.sv.chain[0].end.foldOn) folded++;
    if (!/overflow-y: hidden/.test(v.sv.scroll) || /^(Read|Swipe|Scroll|Keep)/.test(v.toast || '')) flow++;
    // scrolling on (or back) during the second does nothing
    scroll(at + 200); flush(400); scroll(at - 120); flush(500);
    if (!c.state.rest || c.state.sy !== at) notHeld++;
    flush(110);
    if (c.state.rest || !/overflow-y: auto/.test(c.renderVals().sv.scroll)) notFreed++;
    scroll(at + 60); if (c.state.rest || c.state.sy !== at + 60) twice++;
    // back up until it's below the screen, and down again: it rests again
    scroll(EW.top - K.H - 20); scroll(at - 30); scroll(at + 15);
    if (!(c.state.rest && c.state.sy === at)) again++;
    flush(K.END_REST + 10); c.holdRest = false;
    for (let sy = at + 40; c.state.story !== null && sy < 60000; sy += 37) scroll(sy);
    if (c.state.story !== null || P.rests.length) flow++;
  });
  console.log('The Rabbit Hole rests in', stories, 'stories, its top at', Math.min(...tops), '-', Math.max(...tops), 'px | off the middle', offMid, '| folded while resting', folded,
    '| not held for the second', notHeld, '| not free after it', notFreed, '| stopped twice on the way down', twice, '| not again after going back below', again, '| other trouble', flow);
  expect(stories > 0 && offMid + folded + notHeld + notFreed + twice + again + flow === 0, 'The Rabbit Hole rests a second at mid screen');
  // a trackpad's momentum still coming in: it stays still until the wheel has been quiet for 160 ms
  const { c, scroll } = setup({ openStory: 'iditarod-names' }); c.idle = () => {}; c.holdRest = true; scroll(c.tl().open);
  const L = c.state.lay.stories[0], at = L.endwrap[0].top - Math.max(K.S_TOP, Math.round((K.H - L.end[0].h) / 2));
  scroll(at + 5); const t0 = clock;
  for (let k = 0; k < 90; k++) { flush(16); c.renderVals().wheel({ deltaY: 10, deltaMode: 0 }); }
  const during = c.state.rest; flush(140); const just = c.state.rest; flush(100);
  console.log('momentum for', clock - t0 - 240, 'ms: still resting', during, '| 140 ms after the last wheel', just, '| 240 ms after', c.state.rest);
  expect(during && just && !c.state.rest, 'momentum keeps the rest');
}
// 14. No scrolling or swiping instructions, and no note when reading takes a story out of the Saved Edition (round 30).
{
  const bad14 = [...shownToasts].filter(t => /swipe|scroll|^Read\./i.test(t));
  console.log('notes shown in this run:', [...shownToasts].join(' / '), '| instructions or "Read." notes', bad14.length);
  expect(bad14.length === 0, 'no hints');
}
// 6. The masthead options.
for (const m of ['current', 'adn-editions', 'full-editions']) { const c = new Comp({ openStory: 'none', masthead: m }); console.log('masthead', m.padEnd(14), JSON.stringify(c.renderVals().mast)); }
console.log('bad', bad);
