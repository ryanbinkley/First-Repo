// Usage: node ios-fixtures.js edition-logic.js > fixtures.json
// Feeds the iOS app's FramingTests (editions/EditionsCore/Tests): made-up photos only.
// Expected framings from the mockup's own frameFor, for synthetic photos on several screens (round 30 logic; the owner's framings, Dec. 6, 2026).
// The edition card is the app's since Dec. 5, 2026: 360 tall (the owner: 20% taller than the mockup's 300).
// CARD_H=300 gives the mockup's.
const fs = require('fs');
const src = fs.readFileSync(process.argv[2], 'utf8');
const grab = (name) => { const a = src.indexOf('function ' + name + '('); let d = 0, k = src.indexOf('{', a); for (let j = k; j < src.length; j++) { if (src[j] === '{') d++; else if (src[j] === '}') { d--; if (!d) return src.slice(a, j + 1); } } };
const code = 'var WIN_TOP = 84, FIT = 0.8, BAND = 0.85;\n' + grab('clamp') + '\n' + grab('frameFor') + '\nreturn frameFor;';
const photos = [
  { name: 'scene', im: { w: 1600, h: 1067, kind: 'scene', roi: [0.049, 0.282, 0.97, 0.912], fill: true } },
  { name: 'solo', im: { w: 1600, h: 1067, kind: 'subject', roi: [0.42, 0.18, 0.58, 0.52], ax: 0.5, ay: 0.3, mx: 0.5, my: 0.3, gw: 0, solo: true, fill: false } },
  { name: 'group', im: { w: 1600, h: 1067, kind: 'subject', roi: [0.1, 0.2, 0.9, 0.6], ax: 0.5, ay: 0.35, mx: 0.3, my: 0.33, gw: 0.8, solo: false, fill: false } },
  { name: 'offcenter', im: { w: 1600, h: 1067, kind: 'subject', roi: [0.7, 0.25, 0.85, 0.5], ax: 0.78, ay: 0.35, mx: 0.78, my: 0.35, gw: 0, solo: true, fill: false } },
  { name: 'portrait', im: { w: 1067, h: 1600, kind: 'subject', roi: [0.3, 0.15, 0.7, 0.45], ax: 0.5, ay: 0.28, mx: 0.5, my: 0.28, gw: 0, solo: true, fill: false } },
  { name: 'wide', im: { w: 1600, h: 600, kind: 'scene', roi: [0.2, 0.2, 0.8, 0.8], fill: false } },
];
const screens = [[390, 844], [393, 852], [430, 932], [375, 667]];
const CARD_H = Number(process.env.CARD_H || 360);
const out = [];
for (const [W, H] of screens) {
  const frameFor = new Function('W', 'H', code)(W, H);
  const ed = { cardH: CARD_H, cardTop: H - 40 - CARD_H, blurEdge: 'top' };
  const story = { cardTop: H - 296, cardH: 100, blurEdge: 'middle', winTop: 44 };
  for (const p of photos) for (const [lname, G] of [['edition', ed], ['story', story]]) {
    const f = frameFor(p.im, G);
    out.push({ photo: p.name, W, H, layout: lname, s: f.s, ox: f.ox, oy: f.oy, dw: f.dw, dh: f.dh, full: f.full, scene: f.scene, xmin: f.xmin, xmax: f.xmax, ymin: f.ymin, ymax: f.ymax });
  }
}
console.log(JSON.stringify({ photos, out }));
