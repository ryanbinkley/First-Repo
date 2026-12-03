// Headless check of the edition + story logic (round 16): no NaN/undefined/Infinity in anything rendered,
// across every story, both editions, plain, folded and folded-that-stays-open; then one continuous read from
// the Iditarod story to the end of the edition on a fake page (the Rabbit Hole's pause, the fades, the next
// story opening from its edition card, the end card), the swipes, the stay-open behavior, and editions.
const fs = require('fs');
const js = fs.readFileSync(process.argv[2], 'utf8');
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState(o) { Object.assign(this.state, typeof o === 'function' ? o(this.state) : o); } };
let rafT = 0, rafSync = false;
global.requestAnimationFrame = (f) => { if (rafSync) { rafT += 16; f(rafT); } return 0; }; global.cancelAnimationFrame = () => 0;
const [Comp, EDS, K] = new Function(js + '\nreturn [Component, EDITIONS, {H, S_TOP, S_SIDE, S_W, PAUSE, CAP_BOTTOM, END_GAP, UNF_R, EDITION_SIZE}];')();
let bad = 0;
function check(v, tag) {
  const str = JSON.stringify(v, (k, x) => typeof x === 'function' ? undefined : x);
  const k = str.search(/NaN|undefined|Infinity/);
  if (k >= 0) { bad++; if (bad < 6) console.log('BAD', tag, str.slice(Math.max(0, k - 90), k + 40)); }
  return str;
}
const num = (s, re) => { const m = s.match(re); return m ? +m[1] : null; };
// A fake page for one story, from text length (about 36 characters per line at 27.9px), measured from the
// story's own top. RH = the Rabbit Hole's height.
const RH = 380;
function fakeStory(c, s, last) {
  const D = c.storyData(s), T = c.tl(); let y = 0; const segs = [], gaps = [], caps = [];
  D.cards.forEach((card, j) => {
    let h = 50 + (card.head ? 230 : 0) + (card.author ? 130 * card.au.people.length : 0);
    card.paras.forEach(p => { const n = p.runs.reduce((a, r) => a + r.t.length, 0); h += Math.ceil(n / 36) * 27.9 + 16; });
    if (card.author) y += 16; else if (j > 0) y -= 260;   // OVER
    segs.push({ top: y, h: Math.round(h) }); y += Math.round(h);
    if (card.gap) { const capH = 30 + Math.ceil((card.img.cap || '').length / 56) * 19; const gh = 480 + capH + (844 - 80 - 480 - capH + 260); gaps.push({ top: y, h: gh }); caps.push({ top: 0, h: capH }); y += gh; }
  });
  y += K.END_GAP; const endwrap = [{ top: y, h: RH + K.PAUSE }], end = [{ top: 0, h: RH }]; y += RH + K.PAUSE;
  y += last ? T.gap + K.H + 40 - K.S_TOP - T.open - 160 : T.gap;
  return { h: y, segs, gaps, caps, endwrap, end };
}
// A fake scroller: it lays out the stories in the component's column, as the template would.
function fakeEl(c, F) {
  const node = (top, h, roles) => ({ offsetTop: top, offsetHeight: Math.round(h), getBoundingClientRect: () => ({ height: h }),
    querySelectorAll: (sel) => { const r = { seg: 'segs', gap: 'gaps', capbox: 'caps', endwrap: 'endwrap', end: 'end' }[sel.match(/data-role="(\w+)"/)[1]]; return (roles[r] || []).map(o => ({ offsetTop: o.top + top, offsetHeight: o.h })); } });
  const el = { scrollTop: 0, querySelectorAll() {
    const st = c.state, out = []; let y = 56;
    for (let i = st.chain0; i <= st.chainEnd; i++) { const f = F(i); out.push(node(y, f.h, f)); y += f.h; }
    el.maxScroll = y - K.H;
    return out;
  } };
  return el;
}
function setup(props) {
  const c = new Comp(props); c.later = (ms, fn) => fn();
  const cache = {}; const F = (k) => cache[k] || (cache[k] = fakeStory(c, c.E()[k], k === c.n() - 1));
  return { c, F, el: fakeEl(c, F) };
}
// 1. Everything renders, every story, every version, scrolled through its own page and on into the next.
const VERS = { plain: { fold: false }, folded: { fold: true, blurEdge: 'middle' }, stayOpen: { fold: true, refold: false, blurEdge: 'middle' } };
for (const [vn, vp] of Object.entries(VERS)) for (const ed of [0, 1]) EDS[ed].forEach((s, i) => {
  const { c, F, el } = setup(Object.assign({ openStory: s.id }, vp));
  if (c.state.story !== i || c.state.ed !== ed) { bad++; console.log('BAD open', s.id); }
  const total = F(i).h + 2600;
  for (let sy = 0; sy < total; sy += 37) { el.scrollTop = sy; c.measure(el); check(c.renderVals(), `${vn} ${s.id} sy=${sy}`); }
  for (const [ph, op] of [['drag', 0.05], ['opening', 0.8], ['open', 1], ['leaving', 1], ['closing', 0.3]]) { c.state.sph = ph; c.state.op = op; check(c.renderVals(), `${vn} ${s.id} ${ph}`); }
});
// 2. One continuous read from the Iditarod story to the end of the edition.
{
  const { c, F, el } = setup({ openStory: 'iditarod-names' }), list = c.E(), T = c.tl();
  console.log('distances: edition card opens over', T.open, 'px; Rabbit Hole to next first card', T.gap, 'px (764 between cards)');
  const ev = {}, mark = (k, sy, extra) => { if (!(k in ev)) ev[k] = [sy].concat(extra || []); };
  let prev = c.state.story;
  for (let sy = 0; sy < 40000; sy += 4) {
    el.scrollTop = sy; c.measure(el); if (sy > el.maxScroll) break;
    const v = c.renderVals(), sv = v.sv, st = c.state, k = st.story - st.chain0, Ls = st.lay.stories[k];
    const tag = list[st.story].id.slice(0, 14);
    if (c.zoneOf(st)) mark('swipe on ' + tag, sy);
    const ew = Ls.endwrap[0], T0 = num(sv.chain[k].end.wrap, /top: (\d+)/), nat = ew.top - sy, rhTop = nat > T0 ? nat : Math.min(T0, nat + K.PAUSE);
    if (rhTop === T0) { mark('Rabbit Hole stops ' + tag, sy); ev['Rabbit Hole moves on ' + tag] = [sy + 4]; }
    const ops = sv.bgs.map(b => num(b.wrap, /opacity: ([\d.]+)/)), mine = st.story - Math.max(st.chain0, st.story - 1), me = ops[mine];
    if (me < 1 && (st.story === st.chain0 || ev['open ' + tag])) mark('photo fading out ' + tag, sy, ['Rabbit Hole top ' + Math.round(rhTop)]);
    if (ops.every(o => o === 0)) mark('black ' + tag, sy, ['Rabbit Hole bottom ' + Math.round(rhTop + RH)]);
    if (st.story !== prev) { mark('now reading ' + list[st.story].id, sy, ['column ' + st.chain0 + '..' + st.chainEnd, 'edition card ' + st.idx, 'swipe ' + (c.zoneOf(st) ? 'on' : 'off')]); prev = st.story; }
    if (sv.w.on) {
      const a = num(sv.w.win, /opacity: ([\d.]+)/), top = num(sv.w.win, /top: ([\d.]+)px; width/), wd = num(sv.w.win, /width: ([\d.]+)/);
      mark('edition card fading in ' + tag, sy, ['top ' + top, 'width ' + wd]);
      if (a === 1) mark('edition card in, photo in ' + tag, sy, ['photo ' + ops[mine]]);
      if (top < c.geom().cardTop) mark('opening ' + tag, sy);
    }
    if (!sv.w.on && ev['opening ' + tag] && !ev['open ' + tag]) {
      const Lh = st.lay.stories[k].segs[0], head = sv.chain[k].cards[0];
      mark('open ' + tag, sy, ['first card at y ' + (Lh.top - sy), 'shown ' + !/visibility: hidden/.test(head.flat), 'last window: top ' + ev.lastWin]);
    }
    if (sv.w.on) ev.lastWin = num(sv.w.win, /top: ([\d.]+)px; width/) + ', left ' + num(sv.w.win, /left: ([\d.]+)/) + ', width ' + num(sv.w.win, /width: ([\d.]+)/);
    if (sv.endc.on) { const a = num(sv.endc.style, /opacity: ([\d.]+)/); mark('end card fading in', sy); if (a === 1) mark('end card in', sy, [sv.endc.e.title, sv.endc.e.primary, sv.endc.e.primarySub, 'buttons ' + /pointer-events: auto/.test(sv.endc.style)]); ev.endLast = [sy, a]; }
  }
  delete ev.lastWin;
  for (const [k, v] of Object.entries(ev)) console.log((k + ':').padEnd(50), v.join(' | '));
  console.log('max scroll', el.maxScroll);
  // the end card's button: load the next edition from the story
  c.state.saved['pebble'] = true; c.state.saved['clemency'] = true;
  const e = c.renderVals().sv.endc.e; console.log('end card now:', e.text, '|', e.primarySub);
  e.doPrimary(); console.log('after Load a new edition: story', c.state.story, '| edition', c.state.ed, '| stories', c.n(), c.E().map(s => s.id.slice(0, 12) + (s.carried ? '*' : '')).join(', '), '| black', c.state.black, '| toast', c.state.toast);
  c.state.idx = c.n(); let en = c.renderVals().end; console.log('end of edition 2:', en.title, '|', en.primary, '|', en.primarySub);
  en.doPrimary(); console.log('edition 3:', c.state.ed, c.n(), c.E().map(s => s.id.slice(0, 12) + (s.carried ? '*' : '')).join(', '));
  c.state.idx = c.n(); en = c.renderVals().end; console.log('end of edition 3:', en.title, '|', en.primary, '|', en.secondary);
  en.doSecondary(); console.log('back to morning:', c.state.ed, c.n(), 'fresh', c.fresh().length);
}
// 3. Swipes still work at the end of a story, and not before.
{
  const { c, F, el } = setup({ openStory: 'iditarod-names' }), list = c.E();
  const swipe = (x0, x1) => { c.renderVals().down({ clientX: x0, clientY: 500 }); c.renderVals().move({ clientX: x0 + (x1 > x0 ? 12 : -12), clientY: 502 }); c.renderVals().move({ clientX: x1, clientY: 505 });
    check(c.renderVals(), 'swipe'); rafSync = true; c.renderVals().up(); rafSync = false; return list[c.state.story].id + ' top ' + el.scrollTop; };
  el.scrollTop = 1500; c.measure(el); console.log('swipe mid-article ->', swipe(300, 80));
  el.scrollTop = F(5).endwrap[0].top - 600; c.measure(el); console.log('swipe at the end ->', swipe(320, 60));
}
// 4. Folded notes that stay open: in a story, nothing folds again, scrolling down or back up.
{
  for (const refold of [true, false]) {
    const { c, F, el } = setup({ openStory: 'iditarod-names', fold: true, refold, blurEdge: 'middle' });
    const n = { unfold: 0, foldTop: 0, capFold: 0, rhFold: 0 }, path = [];
    for (let sy = 0; sy < F(5).h; sy += 23) path.push(sy);
    for (let sy = F(5).h; sy > 0; sy -= 23) path.push(sy);
    let down = true; const back = { unfold: 0, foldTop: 0, capFold: 0 };
    path.forEach((sy, q) => { if (q > 0 && sy < path[q - 1]) down = false;
      el.scrollTop = sy; c.measure(el); const sv = c.renderVals().sv, cs = sv.chain[0];
      cs.cards.forEach(b => { if (b.foldOn) { const atTop = /100%/.test(b.F.lt[0].style); (down ? n : back)[atTop ? 'foldTop' : 'unfold']++; } if (b.cap.foldOn) (down ? n : back).capFold++; });
      if (cs.end.foldOn) n.rhFold++; });
    console.log(refold ? 'folded notes:' : 'stay open:   ', 'scrolling down', JSON.stringify(n), '| scrolling back up', JSON.stringify(back));
  }
  // and on the edition: cards opened stay open, with fainter creases, and wait as small open cards
  for (const refold of [true, false]) {
    const c = new Comp({ fold: true, refold, blurEdge: 'middle' }); c.later = (ms, fn) => fn();
    rafSync = true; c.go(1); c.go(1); rafSync = false;
    const cards = c.renderVals().cards, crease = (cd) => { const m = JSON.stringify(cd.F.lt[1].shade).match(/rgba\(0,0,0,([\d.]+)\) 0px/); return m ? +m[1] : 0; };
    console.log(refold ? 'edition, folded notes:' : 'edition, stay open:   ', cards.map(cd => (cd.isEnd ? 'end' : cd.title.slice(0, 10)) + ' scale ' + num(cd.style, /scale\(([\d.]+)\)/).toFixed(2) + ' crease ' + crease(cd)).join(' | '));
  }
}
console.log('bad', bad);
