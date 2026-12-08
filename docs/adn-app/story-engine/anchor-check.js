// Checks where frameFor puts each photo's anchor on screen (story framing): x should be ~195.
const fs = require('fs');
const js = fs.readFileSync(process.argv[2], 'utf8');
global.DCLogic = class { constructor(p) { this.props = p; this.state = {}; } setState() {} };
global.requestAnimationFrame = () => 0; global.cancelAnimationFrame = () => 0;
const [frameFor, G, EDS] = new Function(js + '\nreturn [frameFor, STORY_G, EDITIONS];')();
for (const ed of EDS) for (const s of ed) s.imgs.forEach((im, i) => {
  if (im.kind !== 'subject') return;
  const F = frameFor(im, G), useMain = im.solo || im.gw * F.dw > 390 * 0.86;
  const x = F.ox + (useMain ? im.mx : im.ax) * F.dw;
  console.log((s.id + '-' + i).slice(0, 34).padEnd(35), useMain ? 'main ' : 'group', 'anchor at x =', x.toFixed(0), F.ox <= 390 - F.dw + 0.5 || F.ox >= -0.5 ? '(at image edge)' : '');
});
