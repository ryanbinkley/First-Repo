// Renders the template's holes against the logic's values, the way the page would: sc-for repeats with its
// variable in scope, sc-if skips false branches. Reports any hole that comes out undefined.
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
  let missing = new Set(), count = 0;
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
      if (live) for (const m of t.matchAll(/\{\{ ([\w.]+) \}\}/g)) { count++; if (get(scope, m[1]) === undefined) missing.add(m[1]); }
      i++;
    }
    return i;
  }
  walk(0, vals, true);
  console.log(tag.padEnd(34), count, 'holes filled', missing.size ? 'MISSING: ' + [...missing].join(', ') : 'none missing');
}
module.exports = { run, Comp };
if (require.main === module) {
  const E = new Function(code + '\nreturn EDITIONS;')();
  const fold = /Folded/.test(process.argv[2]);
  // the edition, then a story read to its end with a swipe under way, then the stretch
  const c = new Comp({}); c.later = (ms, fn) => fn();
  run(c.renderVals(), 'edition');
  c.openStory(5); c.state.sph = 'open'; c.state.op = 1;
  // fake page, from the smoke test
  const ctx = {}; new Function('Comp', 'c', 'ctx', 'K', smoke.slice(smoke.indexOf('const RH = 380;'), smoke.indexOf('// 1. Everything renders')) + '\nctx.fakeStory = fakeStory; ctx.fakeEl = fakeEl;')(Comp, c, ctx, { H: 844, PAUSE: 240, STORY_GAP: 1020, END_GAP: 300 });
  const cache = {}; const F = (k) => cache[k] || (cache[k] = ctx.fakeStory(c, c.E()[k], k === c.n() - 1));
  const el = ctx.fakeEl(c, F);
  el.scrollTop = 900; c.measure(el); run(c.renderVals(), 'story, reading');
  el.scrollTop = F(5).endwrap[0].top - 400; c.measure(el);
  c.state.sw = { to: 6, dir: 1, dx: -120 }; run(c.renderVals(), 'story end, swiping');
  c.state.sw = null; el.scrollTop = F(5).h + 300; c.measure(el); run(c.renderVals(), 'next story, column of 3');
  c.state.sph = 'closing'; c.state.op = 0.4; run(c.renderVals(), 'closing (stretch card)');
}
