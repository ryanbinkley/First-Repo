// Renders the template's holes against the logic's values, the way the page would: sc-for repeats with its
// variable in scope, sc-if skips false branches. Reports any hole that comes out undefined, and any
// filled value with undefined, NaN or Infinity inside it (such as a style reading 'height: undefinedpx').
const fs = require('fs');
const html = fs.readFileSync(process.argv[2], 'utf8');
const tpl = html.slice(html.indexOf('<x-dc>'), html.indexOf('</x-dc>'));
const js = html.slice(html.indexOf('data-dc-script'), html.lastIndexOf('</script>')); const code = js.slice(js.indexOf('>') + 1);
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState(o) { Object.assign(this.state, o); } };
global.requestAnimationFrame = () => 0; global.cancelAnimationFrame = () => 0;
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
  // the edition, then a story read on past its end into the next, the end card, swipes (mid-article, at the
  // end, from the end card and from the start of a story), a story starting after a swipe, and the stretch
  const c = new Comp({}); c.later = (ms, fn) => fn();
  run(c.renderVals(), 'start');
  if (c.state.story === null) { c.openStory(5); c.state.sph = 'open'; c.state.op = 1; }
  const ctx = {}; new Function('Comp', 'c', 'ctx', 'K', smoke.slice(smoke.indexOf('const RH = 380;'), smoke.indexOf('function setup(')) + '\nctx.fakeStory = fakeStory; ctx.fakeEl = fakeEl;')(Comp, c, ctx, { H: 844, S_TOP: 56, PAUSE: 240, END_GAP: 28 });
  const cache = {}; const F = (k) => cache[k] || (cache[k] = ctx.fakeStory(c, c.E()[k], k === c.n() - 1));
  const el = ctx.fakeEl(c, F), first = c.state.story;
  el.scrollTop = 900; c.measure(el); run(c.renderVals(), 'story, reading');
  c.state.sw = { to: first + 1, dir: 1, dx: -150 }; run(c.renderVals(), 'swiping mid-article (' + c.renderVals().sv.ecards.length + ' card)'); c.state.sw = null;
  const E5 = F(first).endwrap[0]; el.scrollTop = E5.top - 400; c.measure(el);
  c.state.sw = { to: first + 1, dir: 1, dx: -120 }; run(c.renderVals(), 'story end, swiping'); c.state.sw = null;
  el.scrollTop = 56 + E5.top + E5.h + c.tl().gap - 56 - c.tl().open + 100 - 56; c.measure(el); run(c.renderVals(), 'next story opening (window ' + c.renderVals().sv.w.on + ')');
  let y = 0; for (let i = c.state.chain0; i < c.n(); i++) y += F(i).h;
  for (let sy = 0; sy <= y; sy += 400) { el.scrollTop = sy; c.measure(el); }
  el.scrollTop = el.maxScroll; c.measure(el); run(c.renderVals(), 'end card (' + c.renderVals().sv.endc.on + ')');
  c.state.sw = { to: c.state.story - 1, dir: -1, dx: 150 }; run(c.renderVals(), 'end card, swiping'); c.state.sw = null;
  Object.assign(c.state, { lead: c.tl().open, chain0: c.state.story, chainEnd: c.state.story, lay: null }); el.scrollTop = 0; c.measure(el);
  run(c.renderVals(), 'story start after a swipe (card ' + c.renderVals().sv.w.on + ')');
  c.state.sw = { to: c.state.story - 1, dir: -1, dx: 150 }; run(c.renderVals(), 'swiping from a story start (' + c.renderVals().sv.ecards.length + ' cards)'); c.state.sw = null;
  c.state.sph = 'closing'; c.state.op = 0.4; run(c.renderVals(), 'closing (stretch card)');
}
