// Renders the template's holes against the logic's values, the way the page would: sc-for repeats with its
// variable in scope, sc-if skips false branches. Reports any hole that comes out undefined, and any
// filled value with undefined, NaN or Infinity inside it (such as a style reading 'height: undefinedpx').
const fs = require('fs');
const html = fs.readFileSync(process.argv[2], 'utf8');
const tpl = html.slice(html.indexOf('<x-dc>'), html.indexOf('</x-dc>'));
const js = html.slice(html.indexOf('data-dc-script'), html.lastIndexOf('</script>')); const code = js.slice(js.indexOf('>') + 1);
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState(o) { Object.assign(this.state, o); } };
global.requestAnimationFrame = () => 0; global.cancelAnimationFrame = () => 0; global.setTimeout = () => 0; global.clearTimeout = () => 0;
const Comp = new Function(code + '\nreturn Component;')();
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
  const K = { H: 844, W: 390, S_TOP: 56, PAUSE: 240, END_GAP: 28 };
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
  c.state.sw = { to: at + 1, dir: 1, dx: -150, pose: c.pose(at + 1, 0) }; run(c.renderVals(), 'swiping mid-article (' + c.renderVals().sv.ecards.length + ' card)');
  c.state.sw = { to: at - 1, dir: -1, dx: 150, pose: c.pose(at - 1, 0) }; run(c.renderVals(), 'swiping back mid-article');
  c.state.sw = { to: at + 1, dir: 1, dx: -390, pose: c.pose(at + 1, 0) };
  Object.assign(c.state, { sph: 'handoff', op: 0, idx: at + 1, poses: [c.state.sw.pose], snap: 0 }); run(c.renderVals(), 'handing over to the edition');
  Object.assign(c.state, { story: null, sph: null, sw: null, lay: null, sy: 0, snap: -1 }); c.scrollRef(null); run(c.renderVals(), 'edition after a swipe');
  c.state.idx = at; c.dragOpen(open); c.state.sph = 'open'; c.state.op = 1; c.needTop = open; c.scrollRef(el);
  const E = F(at).endwrap[0], top = K.S_TOP + open;
  el.scrollTop = top + E.top + E.h - 200; c.measure(el); run(c.renderVals(), 'story end, fading to black');
  el.scrollTop = top + E.top + E.h; c.measure(el); run(c.renderVals(), 'edition at the next story (story ' + c.state.story + ', card ' + c.state.idx + ', black ' + c.state.black + ')');
  c.state.idx = c.n(); c.state.black = 0; run(c.renderVals(), 'end card on the edition');
  for (const m of ['current', 'adn-editions', 'full-editions']) { const d = new Comp({ openStory: 'none', masthead: m }); d.later = () => {}; run(d.renderVals(), 'masthead ' + m); }
}
