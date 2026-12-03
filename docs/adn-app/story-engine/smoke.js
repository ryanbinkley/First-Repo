// Headless check of the edition + story logic: no NaN/undefined/Infinity in anything rendered,
// across every story, both editions, folded and plain, scrolled top to bottom.
const fs = require('fs');
const js = fs.readFileSync(process.argv[2], 'utf8');
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState(o) { Object.assign(this.state, typeof o === 'function' ? o(this.state) : o); } };
global.requestAnimationFrame = () => 0; global.cancelAnimationFrame = () => 0;
const C = new Function(js + '\nreturn [Component, EDITIONS];')();
const [Comp, EDS] = C;
let bad = 0;
function check(v, tag) {
  const str = JSON.stringify(v, (k, x) => typeof x === 'function' ? undefined : x);
  const k = str.search(/NaN|undefined|Infinity/);
  if (k >= 0) { bad++; if (bad < 6) console.log('BAD', tag, str.slice(Math.max(0, k - 90), k + 40)); }
  return str;
}
// Fake layout from text length (about 36 characters per line at 27.9px).
function fakeLay(c, s) {
  const D = c.storyData(s); let y = 56; const segs = [], gaps = [], caps = [];
  D.cards.forEach((card, j) => {
    let h = 50 + (card.head ? 230 : 0);
    card.paras.forEach(p => { const n = p.runs.reduce((a, r) => a + r.t.length, 0); h += Math.ceil(n / 36) * 27.9 + 16; });
    segs.push({ top: y, h: Math.round(h) }); y += Math.round(h);
    if (card.gap) { const capH = 30 + Math.ceil((card.img.cap || '').length / 45) * 18; gaps.push({ top: y, h: 600 + capH + 520 }); caps.push({ top: 0, h: capH }); y += 600 + capH + 520; }
  });
  y += 300; const end = [{ top: y, h: 280 }];
  return { lay: { segs, gaps, caps, end }, total: y + 280 + 200 };
}
const stats = { folds: 0, unfolds: 0, capFolds: 0, endFolds: 0, bgSwitch: 0 };
for (const fold of [false, true]) {
  for (const ed of [0, 1]) {
    EDS[ed].forEach((s, i) => {
      const c = new Comp({ fold, openStory: s.id, blurEdge: fold ? 'middle' : 'top' });
      if (c.state.story !== i || c.state.ed !== ed) { bad++; console.log('BAD open', s.id, c.state.story, c.state.ed); }
      const { lay, total } = fakeLay(c, s);
      c.state.lay = lay;
      let lastBg = -1;
      for (let sy = 0; sy < total; sy += 23) {
        c.state.sy = sy;
        const v = c.renderVals();
        check(v, `${fold} ${s.id} sy=${sy}`);
        v.sv.cards.forEach(b => { if (b.foldOn) { if (b.F.lt[0].style.includes('100%')) stats.folds++; else stats.unfolds++; } if (b.cap.foldOn) stats.capFolds++; });
        if (v.sv.end.foldOn) stats.endFolds++;
        const bg = v.sv.photos.findIndex(p => p.wrap.includes('opacity: 1;'));
        if (bg !== lastBg) { stats.bgSwitch++; lastBg = bg; }
      }
      // phases of the open/close animation
      for (const ph of ['in1', 'in2', 'in3', 'in4', 'open', 'out1', 'out2', 'out3']) { c.state.sph = ph; check(c.renderVals(), `${fold} ${s.id} ${ph}`); }
    });
  }
  // Edition: swipe through, end card, load the next edition, end card there.
  const c = new Comp({ fold });
  c.later = (ms, fn) => fn();
  for (let i = 0; i <= c.n(); i++) { c.state.idx = i; c.state.poses = [c.pose(i, 0)]; c.state.dx = -120; c.state.to = i + 1 <= c.n() ? i + 1 : null; c.state.inPose = c.pose(i + 1, 0); c.state.dragging = true; check(c.renderVals(), `ed0 card ${i}`); }
  c.state.dx = 0; c.state.to = null; c.state.dragging = false;
  c.state.saved['pebble'] = true; c.state.opened['housing-density'] = true;
  const v0 = c.renderVals();
  console.log('end card ed0:', v0.end.text, '|', v0.end.primarySub);
  c.loadNext();
  console.log('after load: ed', c.state.ed, 'n', c.n(), 'first', c.E()[0].id, c.E()[0].badge, 'toast:', c.state.toast);
  const v1 = c.renderVals(); check(v1, 'ed1 start'); console.log('label', v1.edLabel, v1.counter);
  c.state.idx = c.n(); const v2 = c.renderVals(); check(v2, 'ed1 end'); console.log('end card ed1:', v2.end.title, '|', v2.end.secondary);
  c.backToMorning(); console.log('back: ed', c.state.ed, c.n());
  // open + close via methods
  c.openStory(2); console.log('opened', c.state.story, c.state.sph); c.closeStory(false); console.log('closed', c.state.story, c.state.sph);
  console.log('ok fold', fold);
}
console.log(stats, 'bad', bad);
