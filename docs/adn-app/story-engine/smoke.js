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
    let h = 50 + (card.head ? 230 : 0) + (card.author ? 130 * card.au.people.length : 0);
    card.paras.forEach(p => { const n = p.runs.reduce((a, r) => a + r.t.length, 0); h += Math.ceil(n / 36) * 27.9 + 16; });
    if (card.author) y += 16; else if (j > 0) y -= 260;   // OVER: cards after a photo overlap its gap
    segs.push({ top: y, h: Math.round(h) }); y += Math.round(h);
    if (card.gap) { const capH = 30 + Math.ceil((card.img.cap || '').length / 56) * 19; const gh = 480 + capH + (844 - 80 - 480 - capH + 260); gaps.push({ top: y, h: gh }); caps.push({ top: 0, h: capH }); y += gh; }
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
      // caption handoff: caption opacity against where the next card's top is on screen
      if (i === 5 && ed === 0 && !fold) {
        const g = lay.gaps[0], nx = lay.segs[1], C = lay.caps[0], rows = [];
        for (let sy = g.top - 400; sy < nx.top; sy += 20) { c.state.sy = sy; const b = c.renderVals().sv.cards[0]; const capTop = 844 - 60 - C.h;
          const natCap = g.top + 480 - sy; rows.push([sy - g.top, Math.round(Math.max(natCap, capTop)), Math.round(nx.top - sy), +b.cap.wrap.match(/opacity: ([\d.]+)/)[1]]); }
        const frozen = rows.find(r => r[1] === 844 - 60 - C.h), enters = rows.find(r => r[2] <= 844), first = rows.find(r => r[3] < 1), gone = rows.find(r => r[3] === 0);
        console.log('handoff (scroll, captionTop, nextTop, opacity): frozen', frozen, '| card enters', enters, '| fade starts', first, '| caption gone', gone, '| capTop', 844 - 60 - C.h);
        { c.state.sy = nx.top - 844; console.log('when the next card reaches the bottom edge, the card above ends at y =', lay.segs[0].top + lay.segs[0].h - c.state.sy); }
      }
      if (c.storyData(s).cards.some(b => b.author)) stats.authorCards = (stats.authorCards || 0) + 1;
      // phases of the open/close animation
      for (const [ph, op] of [['drag', 0.05], ['drag', 0.5], ['opening', 0.8], ['open', 1], ['leaving', 1], ['closing', 0.3], ['closing', 0]]) { c.state.sph = ph; c.state.op = op; check(c.renderVals(), `${fold} ${s.id} ${ph}`); }
      // caption stop positions
      c.state.sph = 'open'; c.state.op = 1; c.state.sy = 0; const caps = c.renderVals().sv.cards.filter(b => b.gap).map(b => b.cap.wrap.match(/top: (\d+)/)[1]);
      if (i === 5 && ed === 0) console.log('iditarod caption tops', caps.join(','));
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
  c.openStory(2); console.log('opened', c.state.story, c.state.sph, c.state.op);
  const w0 = c.renderVals().sv; console.log('window at op 0:', w0.win.slice(0, 90), '|', w0.winStory.match(/scale\([^)]*\)/)[0]);
  c.state.op = 1; c.state.sph = 'open'; c.closeStory(false); console.log('closing', c.state.story, c.state.sph);
  c.state.story = null; c.state.sph = null; c.state.op = 0;
  // swipe up: start, drag 200px, release
  const v = c.renderVals(); v.down({ clientX: 200, clientY: 700 });
  c.renderVals().move({ clientX: 202, clientY: 690 }); c.renderVals().move({ clientX: 203, clientY: 500 });
  console.log('drag up: story', c.state.story, c.state.sph, 'op', c.state.op.toFixed(3));
  const w1 = c.renderVals(); check(w1, 'drag'); console.log('mast at drag:', w1.mastStyle.match(/filter[^;]*; opacity[^;]*/)[0], '| cards', w1.cardsLayer.match(/opacity: [\d.]+/)[0]);
  c.renderVals().up(); console.log('released:', c.state.sph);
  c.state.story = null; c.state.sph = null; c.state.op = 0; c.dragEnd = 0;
  // sideways swipe still moves between stories
  c.renderVals().down({ clientX: 300, clientY: 700 }); c.renderVals().move({ clientX: 290, clientY: 702 }); c.renderVals().move({ clientX: 120, clientY: 705 });
  console.log('sideways: to', c.state.to, 'p', c.state.p.toFixed(2), 'story', c.state.story);
  c.renderVals().up(); c.state.to = null; c.state.dragging = false; c.state.dx = 0; c.state.p = 0;
  // swipe down does nothing
  c.renderVals().down({ clientX: 200, clientY: 300 }); c.renderVals().move({ clientX: 200, clientY: 420 }); console.log('swipe down: story', c.state.story);
  console.log('ok fold', fold);
}
console.log(stats, 'bad', bad);
