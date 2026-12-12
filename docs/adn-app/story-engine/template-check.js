// Renders the template's holes against the logic's values, the way the page would: sc-for repeats with its
// variable in scope, sc-if skips false branches. Reports any hole that comes out undefined, and any
// filled value with undefined, NaN or Infinity inside it (such as a style reading 'height: undefinedpx').
const fs = require('fs');
const html = fs.readFileSync(process.argv[2], 'utf8');
const tpl = html.slice(html.indexOf('<x-dc>'), html.indexOf('</x-dc>'));
const js = html.slice(html.indexOf('data-dc-script'), html.lastIndexOf('</script>')); const code = js.slice(js.indexOf('>') + 1);
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState(o) { Object.assign(this.state, o); } };
global.requestAnimationFrame = () => 0; global.cancelAnimationFrame = () => 0; global.setTimeout = () => 0; global.clearTimeout = () => 0;
const [Comp, END_GAP, PAUSE] = new Function(code + '\nreturn [Component, END_GAP, PAUSE];')();
const smoke = fs.readFileSync(__dirname + '/smoke.js', 'utf8');
const get = (scope, path) => path.split('.').reduce((o, k) => (o == null ? undefined : o[k]), scope);
function run(vals, tag) {
  const toks = tpl.split(/(<sc-for[^>]*>|<\/sc-for>|<sc-if[^>]*>|<\/sc-if>)/);
  let missing = new Set(), bad = new Set(), count = 0;
  function walk(i, scope, live) {
    while (i < toks.length) {
      const t = toks[i];
      if (t.startsWith('<sc-for')) {
        const list = t.match(/list="\{\{ ([\w.]+) \}\}"/)[1], as = t.match(/as="(\w+)"/)[1];
        const arr = live ? get(scope, list) : [];
        if (live && !Array.isArray(arr)) missing.add(list + ' (not a list)');
        let end = null;
        for (const x of (Array.isArray(arr) && arr.length ? arr : [null])) end = walk(i + 1, Object.assign({}, scope, { [as]: x }), live && x !== null);
        i = end; continue;
      }
      if (t.startsWith('<sc-if')) { const v = t.match(/value="\{\{ ([\w.]+) \}\}"/)[1]; const val = live ? get(scope, v) : false; if (live && val === undefined) missing.add(v); i = walk(i + 1, scope, live && !!val); continue; }
      if (t === '</sc-for>' || t === '</sc-if>') return i + 1;
      if (live) for (const m of t.matchAll(/\{\{ ([\w.]+) \}\}/g)) { count++; const v = get(scope, m[1]); if (v === undefined) missing.add(m[1]); else if (typeof v === 'string' ? /undefined|NaN|Infinity/.test(v) : typeof v === 'number' && !isFinite(v)) bad.add(m[1] + ' = ' + String(v).slice(0, 60)); }
      i++;
    }
    return i;
  }
  walk(0, vals, true);
  console.log(tag.padEnd(34), count, 'holes filled', missing.size ? 'MISSING: ' + [...missing].join(', ') : 'none missing', bad.size ? '| BAD VALUES: ' + [...bad].join('; ') : '| no bad values');
}
module.exports = { run, Comp };
if (require.main === module) {
  // the edition; a story opening (the stretch), reading, scrolled back up into the lead (folding back),
  // swiping mid-article, the handoff to the edition, the edition after it; reading on to the story's end,
  // the edition at the next story from black, the end card; and the three mastheads
  const K = { H: 844, W: 390, S_TOP: 56, PAUSE, END_GAP };
  let c = new Comp({}); c.later = () => {}; c.idle = () => {};
  run(c.renderVals(), 'start (' + (c.state.story === null ? 'edition' : 'story') + ')');
  c = new Comp({ openStory: 'none' }); c.later = () => {}; c.idle = () => {};
  c.dragOpen(180); run(c.renderVals(), 'opening, op ' + c.state.op.toFixed(2));
  c.state.sph = 'opening'; c.state.op = 0.8; run(c.renderVals(), 'opening, op 0.80');
  const ctx = {}; new Function('Comp', 'c', 'ctx', 'K', smoke.slice(smoke.indexOf('const RH = 380;'), smoke.indexOf('// The page:')) + '\nctx.fakeStory = fakeStory; ctx.fakeEl = fakeEl;')(Comp, c, ctx, K);
  const cache = {}, F = (k) => { const s = c.E()[k]; return cache[s.id] || (cache[s.id] = ctx.fakeStory(c, s)); };
  const el = ctx.fakeEl(c, F), open = c.tl().open;
  c.state.sph = 'open'; c.state.op = 1; c.needTop = open; c.scrollRef(el);
  run(c.renderVals(), 'opened (scrollTop ' + el.scrollTop + ')');
  el.scrollTop = open + 900; c.measure(el); run(c.renderVals(), 'story, reading');
  el.scrollTop = Math.round(open / 2); c.measure(el); run(c.renderVals(), 'scrolled up into the lead (card ' + c.renderVals().sv.w.on + ')');
  el.scrollTop = open + 900; c.measure(el);
  const at = c.state.story;
  c.state.sw = { to: at + 1, s: c.E()[at + 1], dir: 1, dx: -150, pose: c.pose(at + 1, 0) }; run(c.renderVals(), 'swiping mid-article (' + c.renderVals().sv.ecards.length + ' card)');
  c.state.sw = { to: at - 1, s: c.E()[at - 1], dir: -1, dx: 150, pose: c.pose(at - 1, 0) }; run(c.renderVals(), 'swiping back mid-article');
  c.state.sw = { to: at + 1, s: c.E()[at + 1], dir: 1, dx: -390, pose: c.pose(at + 1, 0) };
  Object.assign(c.state, { sph: 'handoff', op: 0, idx: at + 1, poses: [c.state.sw.pose], snap: 0 }); run(c.renderVals(), 'handing over to the edition');
  Object.assign(c.state, { story: null, sph: null, sw: null, lay: null, sy: 0, snap: -1 }); c.scrollRef(null); run(c.renderVals(), 'edition after a swipe');
  c.state.idx = at; c.dragOpen(open); c.state.sph = 'open'; c.state.op = 1; c.needTop = open; c.scrollRef(el);
  const E = F(at).endwrap[0], top = K.S_TOP + open;
  el.scrollTop = top + E.top + E.h - 200; c.measure(el); run(c.renderVals(), 'The Rabbit Hole resting (' + (c.state.rest ? 'resting' : 'NOT RESTING') + ', scroller ' + (/overflow-y: hidden/.test(c.renderVals().sv.scroll) ? 'held' : 'NOT HELD') + ')'); c.endRest();
  el.scrollTop = top + E.top + E.h - 200; c.measure(el); run(c.renderVals(), 'story end, fading to black');
  el.scrollTop = top + E.top + E.h; c.measure(el); run(c.renderVals(), 'edition at the next story (story ' + c.state.story + ', card ' + c.state.idx + ', black ' + c.state.black + ')');
  c.state.idx = c.n(); c.state.black = 0; run(c.renderVals(), 'end card on the edition');
  for (const m of ['current', 'adn-editions', 'full-editions']) { const d = new Comp({ openStory: 'none', masthead: m }); d.later = () => {}; run(d.renderVals(), 'masthead ' + m); }
  // Round 23: down the rabbit hole (its edition, the story, its own Rabbit Hole, swiping out, the handoff),
  // Saved Edition and Clippings Edition (with stories, empty, their end cards), and every masthead on a shelf.
  const now = (d) => { d.later = (ms, fn) => fn(); return d; };
  for (const m of ['current', 'full-editions']) {
    let d = now(new Comp({ openStory: 'none', masthead: m })); d.idle = () => {};
    d.openShelf('saved'); run(d.renderVals(), m + ': Saved Edition');
    d.state.idx = d.n(); run(d.renderVals(), m + ': end of Saved Edition');
    d.openShelf('clips'); run(d.renderVals(), m + ': Clippings Edition');
    d.state.saved = {}; d.goBack(); d.openShelf('saved'); run(d.renderVals(), m + ': Saved Edition, empty');
    d.goBack(); run(d.renderVals(), m + ': back on the edition (' + d.state.kind + ')');
  }
  let h = new Comp({ openStory: 'iditarod-names' }); h.idle = () => {};
  const fired = []; h.later = (ms, fn) => fired.push(fn); h.enterHole('mark-nordman-named-interim');
  for (let i = 0; i < 20 && fired.length && !(h.state.kind === 'hole' && h.state.story !== null); i++) fired.shift()();
  if (h.state.kind !== 'hole' || !h.state.back.length) throw new Error('did not go down the rabbit hole: ' + h.state.kind);
  h.state.story = null; h.state.sph = null; run(h.renderVals(), 'down the rabbit hole: its edition');
  h.state.story = 0; h.state.sph = 'opening'; h.state.op = 0.5; run(h.renderVals(), 'down the rabbit hole: opening');
  const cacheH = {}, FH = (k) => { const s = h.E()[k]; return cacheH[s.id] || (cacheH[s.id] = ctx.fakeStory(h, s)); };
  const elH = ctx.fakeEl(h, FH); h.state.sph = 'open'; h.state.op = 1; h.needTop = open; h.scrollRef(elH);
  elH.scrollTop = open + 900; h.measure(elH); run(h.renderVals(), 'down the rabbit hole: reading');
  const EH = FH(0).endwrap[0]; elH.scrollTop = K.S_TOP + open + EH.top - 100; h.measure(elH); run(h.renderVals(), 'down the rabbit hole: its Rabbit Hole'); h.endRest();
  const b = h.state.back[0], sB = b.list[b.idx];
  h.state.sw = { to: -1, home: true, s: sB, dir: 1, dx: -200, pose: h.poseOf(sB, 0) }; run(h.renderVals(), 'swiping out (' + h.renderVals().sv.ecards.length + ' card: ' + h.renderVals().sv.ecards[0].title.slice(0, 20) + ')');
  Object.assign(h.state, { hs: h.storyS(), kind: 'main', list: b.list, idx: b.idx, back: [], sph: 'handoff', op: 0 }); run(h.renderVals(), 'handing back to the edition');
  // Round 26: a photo zooming out in its gap, whole, tapped open in the viewer, zoomed and panned, closing; and
  // The Rabbit Hole unfolding as it comes up.
  let z = new Comp({ openStory: 'iditarod-names' }); z.later = () => {}; z.idle = () => {};
  const cacheZ = {}, FZ = (k) => { const s = z.E()[k]; return cacheZ[s.id] || (cacheZ[s.id] = ctx.fakeStory(z, s)); };
  const elZ = ctx.fakeEl(z, FZ); z.state.sph = 'open'; z.state.op = 1; z.needTop = open; z.scrollRef(elZ); z.measure(elZ);
  const Lz = z.state.lay.stories[0].segs[1], mid = Lz.top + Lz.h - 40;
  elZ.scrollTop = mid - 230; z.measure(elZ); run(z.renderVals(), 'photo zooming out in its gap');
  elZ.scrollTop = mid; z.measure(elZ); run(z.renderVals(), 'photo whole in its gap');
  z.renderVals().sv.chain[0].cards[1].tapPhoto(); run(z.renderVals(), 'viewer opening (' + (z.state.view && z.state.view.ph) + ')');
  z.state.view = Object.assign({}, z.state.view, { ph: 'open', s: 1, x: 0, y: 0, anim: true }); run(z.renderVals(), 'viewer open');
  z.state.view = Object.assign({}, z.state.view, z.vZoom(z.state.view, 2.4, 200, 300)); run(z.renderVals(), 'viewer zoomed in (' + z.state.view.s.toFixed(1) + 'x)');
  z.closeView(); run(z.renderVals(), 'viewer closing (' + z.state.view.ph + ')');
  z.state.view = null; const EZ = FZ(z.state.story).endwrap[0];
  elZ.scrollTop = K.S_TOP + open + EZ.top - K.H + 200; z.measure(elZ); run(z.renderVals(), 'The Rabbit Hole unfolding (' + z.renderVals().sv.chain[0].end.foldOn + ')');
}
