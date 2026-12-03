// Headless check of the edition + story logic (round 14): no NaN/undefined/Infinity in anything rendered,
// across every story, both editions, folded and plain; then one continuous read through three stories
// with a fake page (scroll positions, the Rabbit Hole's pause, the fades between stories, where sideways
// swipes work) and the swipes themselves.
const fs = require('fs');
const js = fs.readFileSync(process.argv[2], 'utf8');
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState(o) { Object.assign(this.state, typeof o === 'function' ? o(this.state) : o); } };
let rafT = 0, rafSync = false;
global.requestAnimationFrame = (f) => { if (rafSync) { rafT += 16; f(rafT); } return 0; }; global.cancelAnimationFrame = () => 0;
const C = new Function(js + '\nreturn [Component, EDITIONS, {H, S_TOP, PAUSE, STORY_GAP, GAP_TOTAL, CAP_BOTTOM, OUT_A, OUT_B, IN_A, IN_B, END_GAP}];')();
const [Comp, EDS, K] = C;
let bad = 0;
function check(v, tag) {
  const str = JSON.stringify(v, (k, x) => typeof x === 'function' ? undefined : x);
  const k = str.search(/NaN|undefined|Infinity/);
  if (k >= 0) { bad++; if (bad < 6) console.log('BAD', tag, str.slice(Math.max(0, k - 90), k + 40)); }
  return str;
}
// A fake page for one story, from text length (about 36 characters per line at 27.9px), measured from the
// story's own top. RH = the Rabbit Hole's height.
const RH = 380;
function fakeStory(c, s, last) {
  const D = c.storyData(s); let y = 0; const segs = [], gaps = [], caps = [];
  D.cards.forEach((card, j) => {
    let h = 50 + (card.head ? 230 : 0) + (card.author ? 130 * card.au.people.length : 0);
    card.paras.forEach(p => { const n = p.runs.reduce((a, r) => a + r.t.length, 0); h += Math.ceil(n / 36) * 27.9 + 16; });
    if (card.author) y += 16; else if (j > 0) y -= 260;   // OVER
    segs.push({ top: y, h: Math.round(h) }); y += Math.round(h);
    if (card.gap) { const capH = 30 + Math.ceil((card.img.cap || '').length / 56) * 19; const gh = 480 + capH + (844 - 80 - 480 - capH + 260); gaps.push({ top: y, h: gh }); caps.push({ top: 0, h: capH }); y += gh; }
  });
  y += K.END_GAP; const endwrap = [{ top: y, h: RH + K.PAUSE }], end = [{ top: 0, h: RH }]; y += RH + K.PAUSE;
  y += last ? 62 : K.STORY_GAP;
  return { h: y, segs, gaps, caps, endwrap, end };
}
// A fake scroller: it lays out the stories in the component's column, as the template would.
function fakeEl(c, F) {
  const node = (top, h, roles) => ({ offsetTop: top, offsetHeight: Math.round(h), getBoundingClientRect: () => ({ height: h }),
    querySelectorAll: (sel) => { const r = { seg: 'segs', gap: 'gaps', capbox: 'caps', endwrap: 'endwrap', end: 'end' }[sel.match(/data-role="(\w+)"/)[1]]; return (roles[r] || []).map(o => ({ offsetTop: o.top + top, offsetHeight: o.h })); } });
  return { scrollTop: 0, querySelectorAll() {
    const st = c.state, out = []; let y = 56;
    for (let i = st.chain0; i <= st.chainEnd; i++) { const f = F(i); out.push(node(y, f.h, f)); y += f.h; }
    return out;
  } };
}
// 1. Everything renders, every story, folded and plain, scrolled through its own page.
for (const fold of [false, true]) for (const ed of [0, 1]) EDS[ed].forEach((s, i) => {
  const c = new Comp({ fold, openStory: s.id, blurEdge: fold ? 'middle' : 'top' }); c.later = (ms, fn) => fn();
  if (c.state.story !== i || c.state.ed !== ed) { bad++; console.log('BAD open', s.id); }
  const cache = {}; const F = (k) => cache[k] || (cache[k] = fakeStory(c, c.E()[k], k === c.n() - 1));
  const el = fakeEl(c, F), total = F(i).h + 1200;
  for (let sy = 0; sy < total; sy += 37) { el.scrollTop = sy; c.measure(el); check(c.renderVals(), `${fold} ${s.id} sy=${sy}`); }
  for (const [ph, op] of [['drag', 0.05], ['opening', 0.8], ['open', 1], ['leaving', 1], ['closing', 0.3]]) { c.state.sph = ph; c.state.op = op; check(c.renderVals(), `${fold} ${s.id} ${ph}`); }
});
// 2. One continuous read from the Iditarod story (plain and folded).
for (const fold of [false, true]) {
  const c = new Comp({ fold, openStory: 'iditarod-names' }); c.later = (ms, fn) => fn();
  const cache = {}; const F = (k) => cache[k] || (cache[k] = fakeStory(c, c.E()[k], k === c.n() - 1));
  const el = fakeEl(c, F), i0 = c.state.story, list = c.E();
  const ev = {}, mark = (k, sy, extra) => { if (!(k in ev)) ev[k] = [sy].concat(extra || []); };
  let prev = null, fs = 0;
  for (let sy = 0; sy < 3 * 9000; sy += 4) {
    el.scrollTop = sy; c.measure(el); const v = c.renderVals(), sv = v.sv, st = c.state;
    if (fold) { check(v, 'fold read ' + sy); continue; }
    const k = st.story - st.chain0, Ls = st.lay.stories[k], D = c.storyData(list[st.story]);
    const zone = c.zoneOf(st), op = sv.bgs.map(b => +b.wrap.match(/opacity: ([\d.]+)/)[1]);
    const cs = sv.chain[k], T = +cs.end.wrap.match(/top: (\d+)/)[1], ew = Ls.endwrap[0];
    const nat = ew.top - sy, rhTop = nat > T ? nat : Math.min(T, nat + K.PAUSE);
    const tag = list[st.story].id.slice(0, 14);
    const jt = D.cards.length - (D.cards[D.cards.length - 1].author ? 2 : 1), textEnd = Ls.segs[jt].top + Ls.segs[jt].h - sy;
    if (zone) mark('zone on ' + tag, sy, ['text ends at y=' + textEnd]);
    if (rhTop === T) mark('RH stops ' + tag, sy, ['top ' + T + ', bottom ' + (T + RH)]);
    if (rhTop === T) ev['RH leaves ' + tag] = [sy + 4];
    const nextL = st.lay.stories[k + 1];
    if (nextL) {
      const u = sy - (nextL.top - 844), me = op[sv.bgs.length - 2], nx = op[sv.bgs.length - 1];
      if (me < 1) mark('photo starts fading ' + tag, sy, ['RH top ' + Math.round(rhTop), 'u ' + u]);
      if (me === 0 && nx === 0) mark('black ' + tag, sy, ['RH bottom ' + Math.round(rhTop + RH)]);
      if (nx > 0) mark('next photo fading in ' + tag, sy, ['RH bottom ' + Math.round(rhTop + RH)]);
      if (nx === 1) mark('next photo in ' + tag, sy, ['next card top ' + (nextL.top - sy)]);
      if (me === 0 && nx === 0) fs++;
      // the gap between stories, from the Rabbit Hole's bottom (after its pause) to the next first card
      mark('gap between stories ' + tag, sy, [nextL.top - (ew.top + K.PAUSE + RH), 'vs between cards ' + K.GAP_TOTAL]);
    }
    if (prev !== null && st.story !== prev) mark('now reading ' + list[st.story].id, sy, ['its first card top y=' + (st.lay.stories[st.story - st.chain0].top - sy), 'swipe ' + (c.zoneOf(st) ? 'on' : 'off'), 'column ' + st.chain0 + '..' + st.chainEnd, 'edition card ' + st.idx]);
    if (zone && !prev) {}
    prev = st.story;
    if (st.story === list.length - 1 && sy > Ls.top + Ls.h + 400) break;
  }
  if (!fold) {
    for (const [k, v] of Object.entries(ev)) console.log((k + ':').padEnd(52), v.join(' | '));
    console.log('toast:', c.state.toast, '| spacers drawn:', c.renderVals().sv.chain.filter(x => !x.full).length, 'of', c.state.chainEnd - c.state.chain0 + 1);
  }
  console.log('continuous read ok, fold', fold);
}
// 3. Swipes.
{
  const c = new Comp({ fold: false, openStory: 'iditarod-names' }); c.later = (ms, fn) => fn();
  const cache = {}; const F = (k) => cache[k] || (cache[k] = fakeStory(c, c.E()[k], k === c.n() - 1));
  const el = fakeEl(c, F), list = c.E(), i0 = c.state.story;
  const swipe = (x0, x1, tag) => { const v = c.renderVals(); v.down({ clientX: x0, clientY: 500 }); c.renderVals().move({ clientX: x0 + (x1 > x0 ? 12 : -12), clientY: 502 }); c.renderVals().move({ clientX: x1, clientY: 505 });
    const mid = c.renderVals().sv; const r = { tag, sw: c.state.sw && { to: c.state.sw.to, dx: c.state.sw.dx }, inc: mid.inc.on, incLeft: mid.inc.card.match(/left: ([-\d.]+)/) && mid.inc.card.match(/left: ([-\d.]+)/)[1], scrollX: (mid.scroll.match(/translateX\(([-\d.]+)/) || [])[1] };
    check(mid, tag); rafSync = true; c.renderVals().up(); rafSync = false; r.after = { story: list[c.state.story].id, sw: c.state.sw, chain: c.state.chain0 + '..' + c.state.chainEnd, scrollTop: el.scrollTop, idx: c.state.idx }; return r; };
  el.scrollTop = 1500; c.measure(el); console.log('mid-article, zone', c.zoneOf(c.state), '->', JSON.stringify(swipe(300, 100, 'mid-article')));
  const L = c.state.lay.stories[0]; el.scrollTop = L.endwrap[0].top - 600; c.measure(el);
  console.log('at the end, zone', c.zoneOf(c.state));
  console.log('short swipe:', JSON.stringify(swipe(300, 230, 'short left')));
  console.log('swipe left:', JSON.stringify(swipe(320, 60, 'left')));
  check(c.renderVals(), 'after swipe');
  console.log('new story at top: first card y =', c.state.lay.stories[0].top - c.state.sy, '| bg layers', c.renderVals().sv.bgs.length, '| bgSnap', c.state.bgSnap);
  // on to the last story, then at its end swipe left (nothing there: it gives a little) and right
  let Ln = c.state.lay.stories[0]; el.scrollTop = Ln.endwrap[0].top - 500; c.measure(el);
  console.log('swipe left again:', JSON.stringify(swipe(320, 60, 'left 2')));
  console.log('at the top of the last story, swipe right:', JSON.stringify(swipe(60, 330, 'right at top')));
  Ln = c.state.lay.stories[0]; el.scrollTop = Ln.endwrap[0].top - 500; c.measure(el);
  console.log('end of the last story, zone', c.zoneOf(c.state));
  const vv = c.renderVals(); vv.down({ clientX: 320, clientY: 500 }); c.renderVals().move({ clientX: 300, clientY: 500 }); c.renderVals().move({ clientX: 120, clientY: 500 });
  console.log('swipe left at the last story gives:', c.state.sw.dx, 'to', c.state.sw.to, '| incoming', c.renderVals().sv.inc.on); rafSync = true; c.renderVals().up(); rafSync = false; console.log('  back to', c.state.sw);
  console.log('swipe right:', JSON.stringify(swipe(60, 330, 'right')));
  const fin = c.renderVals().sv.chain[0]; console.log('finish button on last story:', fin.last, '| after it', fin.after);
  // close: the edition is on the story being read
  c.closeStory(false); console.log('closed: story', c.state.story, 'edition card', c.state.idx, list[c.state.idx].id, 'passed', Object.keys(c.state.passed).join(','));
}
console.log('bad', bad);
