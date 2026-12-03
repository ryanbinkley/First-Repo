// Headless check of the edition + story logic (round 23): no NaN/undefined/Infinity in anything rendered,
// across every story, both editions, plain, folded and folded-that-stays-open, in the lead, reading and
// mid-swipe; then reading on past a story's end to the edition at the next story (from black), a wheel
// opening it, and on through the edition to its end card; scrolling back up a story folding it back onto
// the edition (and settling); swipes anywhere in a story handing over to the edition at the other story;
// the stay-open behavior; and editions. Round 23: down the rabbit hole and back (swiping either way, reading on,
// scrolling back up, deeper, from a shelf); Saved Edition and Clippings Edition (masthead links, badges, leading the
// next edition once, reading two-thirds of a saved story).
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
const [Comp, EDS, K] = new Function(js + '\nreturn [Component, EDITIONS, {H, W, S_TOP, S_SIDE, S_W, PAUSE, CAP_BOTTOM, END_GAP, UNF_R, EDITION_SIZE, HANDOFF_MS, CARD_W, DUR, HOLE_OPEN_MS, READ_AT}];')();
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
  const scroll = (y) => { el.scrollTop = Math.max(0, Math.min(y, el.maxScroll || y)); c.measure(el); page(); };
  const wheel = (dy, dt) => { clock += dt; c.renderVals().wheel({ deltaY: dy, deltaMode: 0 }); page(); };
  return { c, F, el, page, scroll, wheel };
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
  const { c, F, el, scroll, wheel } = setup({ openStory: 'iditarod-names' }), list = c.E(), open = c.tl().open;
  c.idle = () => {};
  let sv = c.renderVals().sv;
  console.log('opens at scrollTop', el.scrollTop, '(lead', open + ') | op', c.state.op, '|', winDesc(sv), '|', headDesc(sv));
  const ev = {}, mark = (k, sy, extra) => { if (!(k in ev)) ev[k] = [sy].concat(extra || []); };
  const at = c.state.story;
  for (let sy = open; sy < 60000; sy += 4) {
    wheel(4, 16); scroll(sy);
    if (c.state.story === null) { mark('on the edition', sy, ['card ' + c.state.idx + ' (' + list[c.state.idx].id + ')', 'black ' + c.state.black, 'snap ' + c.state.blackSnap]); break; }
    const v = c.renderVals(); sv = v.sv;
    const ew = c.state.lay.stories[0].endwrap[0], T0 = num(sv.chain[0].end.wrap, /top: (\d+)/), nat = ew.top - sy, rhTop = nat > T0 ? nat : Math.min(T0, nat + K.PAUSE);
    if (rhTop === T0) { mark('Rabbit Hole stops', sy); ev['Rabbit Hole moves on'] = [sy + 4]; }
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
  console.log('  hints:', toasts.filter(Boolean).join(' / '));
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
  for (const refold of [true, false]) {
    const { c, F, el, scroll } = setup({ openStory: 'iditarod-names', fold: true, refold, blurEdge: 'middle' }), open = c.tl().open;
    c.idle = () => {};
    const n = { unfold: 0, foldTop: 0, capFold: 0, rhFold: 0 }, back = { unfold: 0, foldTop: 0, capFold: 0 }, path = [];
    const endTop = open + F(c.state.story).endwrap[0].top;
    for (let sy = open; sy < endTop; sy += 23) path.push(sy);
    for (let sy = endTop; sy > open; sy -= 23) path.push(sy);
    let down = true;
    path.forEach((sy, q) => { if (q > 0 && sy < path[q - 1]) down = false;
      scroll(sy); const sv = c.renderVals().sv, cs = sv.chain[0];
      cs.cards.forEach(b => { if (b.foldOn) { const atTop = /100%/.test(b.F.lt[0].style); (down ? n : back)[atTop ? 'foldTop' : 'unfold']++; } if (b.cap.foldOn) (down ? n : back).capFold++; });
      if (cs.end.foldOn) n.rhFold++; });
    console.log(refold ? 'folded notes:' : 'stay open:   ', 'scrolling down', JSON.stringify(n), '| scrolling back up', JSON.stringify(back));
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
// 6. The masthead options.
for (const m of ['current', 'adn-editions', 'full-editions']) { const c = new Comp({ openStory: 'none', masthead: m }); console.log('masthead', m.padEnd(14), JSON.stringify(c.renderVals().mast)); }
console.log('bad', bad);
