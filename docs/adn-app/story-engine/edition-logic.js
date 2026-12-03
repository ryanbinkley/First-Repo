var EDITION = __DATA__;
var W = 390, H = 844, SPACING = 264, CARD_W = 252, DUR = 460, ROTATE_MS = 8000, DRIFT_MS = 9000, PANELS = 3, MAX_FOLD = 74;
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
// Endless drift: each photo wanders between random waypoints at a constant, slow speed.
// Every leg starts exactly where the last one ended, so the motion never resets.
function drift(quiet, prev) {
  var sMin = quiet ? 1.02 : 1.07, sMax = quiet ? 1.045 : 1.13;
  var bx = (sMin - 1) * W / 2 - 1, by = (sMin - 1) * H / 2 - 2;
  if (!prev) return { s: sMin + Math.random() * (sMax - sMin), x: (Math.random() * 2 - 1) * bx, y: (Math.random() * 2 - 1) * by, h: Math.random() * Math.PI * 2 };
  var h = prev.h + (Math.random() - 0.5) * 1.6, step = quiet ? 4 : 9 + Math.random() * 7;
  var x = prev.x + Math.cos(h) * step, y = prev.y + Math.sin(h) * step;
  if (Math.abs(x) > bx) { x = clamp(x, -bx, bx); h = Math.PI - h; }
  if (Math.abs(y) > by) { y = clamp(y, -by, by); h = -h; }
  var s = clamp(prev.s + (Math.random() - 0.5) * (quiet ? 0.01 : 0.035), sMin, sMax);
  return { s: s, x: x, y: y, h: h };
}
function poseCss(p) { return 'transform: translate(' + p.x.toFixed(1) + 'px, ' + p.y.toFixed(1) + 'px) scale(' + p.s.toFixed(4) + ');'; }
function isQuiet(i) { return EDITION[i] && EDITION[i].tone === 'quiet'; }
class Component extends DCLogic {
  constructor(props) {
    super(props);
    var saved = {};
    EDITION.forEach(function (s) { if (s.carried) saved[s.id] = true; });
    this.state = { idx: 0, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, poses: [drift(isQuiet(0))],
      inPose: null, saved: saved, passed: {}, toast: '', reading: null, black: 0 };
    this.startX = null;
  }
  componentDidMount() {
    var self = this;
    this.kick = setTimeout(function () { self.step(); }, 60);
    this.driftTimer = setInterval(function () { self.step(); }, DRIFT_MS);
    this.rotTimer = setInterval(function () { self.rotate(); }, ROTATE_MS);
  }
  componentWillUnmount() { clearTimeout(this.kick); clearInterval(this.driftTimer); clearInterval(this.rotTimer); clearTimeout(this.toastT); clearTimeout(this.commitT); }
  opt(name, def) { var v = this.props[name]; return v === undefined || v === null ? def : v; }
  n() { return EDITION.length; }
  // Advance the visible photo to its next waypoint.
  step() {
    var st = this.state, poses = st.poses.slice();
    poses[st.photo] = drift(isQuiet(st.idx), poses[st.photo]);
    this.setState({ poses: poses });
  }
  rotate() {
    var self = this, st = this.state, s = EDITION[st.idx];
    if (!s || s.imgs.length < 2 || st.to !== null || st.dragging || st.reading !== null) return;
    var k = (st.photo + 1) % s.imgs.length, poses = st.poses.slice();
    poses[k] = drift(isQuiet(st.idx));
    this.setState({ photo: k, prevPhoto: st.photo, poses: poses, snap: k });
    setTimeout(function () { self.setState({ snap: -1 }); self.step(); }, 60);
  }
  commit(to) {
    var self = this, dir = to > this.state.idx ? 1 : -1;
    var passed = Object.assign({}, this.state.passed);
    if (dir > 0 && EDITION[this.state.idx]) passed[EDITION[this.state.idx].id] = true;
    var inPose = this.state.inPose || drift(isQuiet(to));
    this.setState({ dragging: false, to: to, p: 1, dx: -dir * W, passed: passed, inPose: inPose });
    clearTimeout(this.commitT);
    this.commitT = setTimeout(function () {
      self.setState({ idx: to, to: null, p: 0, dx: 0, photo: 0, prevPhoto: -1, poses: [inPose], inPose: null, snap: 0 });
      setTimeout(function () { self.setState({ snap: -1 }); self.step(); }, 60);
    }, DUR);
  }
  go(dir) {
    var to = this.state.idx + dir, self = this;
    if (to < 0 || to > this.n() || this.state.to !== null) return;
    this.setState({ to: to, p: 0, dx: 0, dragging: true, inPose: drift(isQuiet(to)) });
    setTimeout(function () { self.commit(to); }, 30);
  }
  showToast(t) { var self = this; clearTimeout(this.toastT); this.setState({ toast: t }); this.toastT = setTimeout(function () { self.setState({ toast: '' }); }, 2200); }
  toggleSave(id) {
    var saved = Object.assign({}, this.state.saved);
    if (saved[id]) { delete saved[id]; this.showToast('Removed from saved'); }
    else { saved[id] = true; this.showToast('Saved. It will lead your next edition.'); }
    this.setState({ saved: saved });
  }
  openStory(i) {
    var self = this;
    this.setState({ black: 1 });
    setTimeout(function () { self.setState({ reading: i }); setTimeout(function () { self.setState({ black: 0 }); }, 80); }, DUR);
  }
  closeStory(thenNext) {
    var self = this;
    this.setState({ black: 1 });
    setTimeout(function () {
      var st = { reading: null };
      if (thenNext) { st.idx = Math.min(self.state.idx + 1, self.n()); st.photo = 0; st.prevPhoto = -1; st.poses = [drift(isQuiet(st.idx))]; }
      self.setState(st);
      setTimeout(function () { self.setState({ black: 0 }); }, 80);
    }, DUR);
  }
  baseImg(im) { return 'position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: ' + im.fx + '% ' + im.fy + '%; transform-origin: 50% 50%; will-change: transform, opacity;'; }
  layerStyles(tr, p, dir, dragging) {
    var t = dragging ? 'none' : 'opacity ' + DUR + 'ms ease, clip-path ' + DUR + 'ms ease';
    var base = 'position: absolute; inset: 0; overflow: hidden; transition: ' + t + ';';
    var r = ((1 - p) * 100).toFixed(2) + '%';
    var inc = base;
    if (tr === 'opposite') inc += 'clip-path: ' + (dir > 0 ? 'inset(0 ' + r + ' 0 0)' : 'inset(0 0 0 ' + r + ')') + ';';
    else inc += 'opacity: ' + p.toFixed(3) + ';';
    return { cur: base, inc: inc };
  }
  // One card as PANELS strips of paper. t = 0 is flat and open; t = 1 is folded like an accordion.
  panels(t, cardH, paper, fold) {
    var ph = cardH / PANELS, th = (fold ? MAX_FOLD * t : 0) * Math.PI / 180;
    var c = Math.cos(th), sn = Math.sin(th), lift = PANELS * ph * (1 - c), out = [];
    var typed = paper === 'typed';
    var bg = typed ? 'background: #F4EFE3; background-image: radial-gradient(rgba(120,100,60,0.05) 1px, transparent 1px), linear-gradient(180deg, #F7F3E9, #EFE8D8); background-size: 5px 5px, 100% 100%;' : 'background: #FAFAF8;';
    var creaseA = fold ? (typed ? 0.16 : 0.07) : 0;
    for (var i = 0; i < PANELS; i++) {
      var up = i % 2 === 0, ang = (up ? 1 : -1) * th * 180 / Math.PI;
      var ty = i * ph * c + lift - i * ph, tz = up ? 0 : ph * sn;
      var shadow = i === PANELS - 1 ? 'box-shadow: 0 22px 34px -14px rgba(0,0,0,0.55);' : '';
      var style = 'position: absolute; left: 0; top: ' + (i * ph).toFixed(2) + 'px; width: ' + CARD_W + 'px; height: ' + (ph + 0.6).toFixed(2) + 'px; overflow: hidden; transform-origin: 50% 0; backface-visibility: hidden; ' + shadow +
        'transform: translateY(' + ty.toFixed(2) + 'px) translateZ(' + tz.toFixed(2) + 'px) rotateX(' + ang.toFixed(2) + 'deg);' +
        (i === 0 ? ' border-radius: 3px 3px 0 0;' : '') + (i === PANELS - 1 ? ' border-radius: 0 0 3px 3px;' : '');
      var inner = 'position: absolute; left: 0; top: ' + (-i * ph).toFixed(2) + 'px; width: ' + CARD_W + 'px; height: ' + cardH + 'px; box-sizing: border-box; padding: ' + (typed ? '20px 20px 16px' : '18px 18px 16px') + '; display: flex; flex-direction: column; ' + bg;
      // Light from above: strips that tip down go darker, strips that tip up catch light. Creases stay faintly visible when open.
      var dark = up ? 0.34 * sn : 0.06 * sn, glow = up ? 0 : 0.18 * sn;
      var layers = [];
      if (i > 0 && creaseA) layers.push('linear-gradient(180deg, rgba(60,45,20,' + creaseA + ') 0px, rgba(60,45,20,0) 3px, rgba(255,255,255,' + (creaseA * 1.6).toFixed(3) + ') 3px, rgba(255,255,255,0) 7px)');
      if (i < PANELS - 1 && creaseA) layers.push('linear-gradient(0deg, rgba(60,45,20,' + (creaseA * 0.7).toFixed(3) + ') 0px, rgba(60,45,20,0) 4px)');
      if (sn > 0.001) layers.push('linear-gradient(180deg, rgba(0,0,0,' + (dark * 0.6).toFixed(3) + '), rgba(0,0,0,' + dark.toFixed(3) + '))');
      if (glow > 0.001) layers.push('linear-gradient(180deg, rgba(255,255,255,' + glow.toFixed(3) + '), rgba(255,255,255,0))');
      var shade = 'position: absolute; inset: 0; pointer-events: none;' + (layers.length ? ' background: ' + layers.join(', ') + ';' : '');
      out.push({ style: style, inner: inner, shade: shade });
    }
    return out;
  }
  renderVals() {
    var self = this, st = this.state, N = this.n();
    var tr = this.opt('transition', 'fade');
    var low = this.opt('cardPosition', 'low') === 'low';
    var showDek = this.opt('showDek', false);
    var fold = this.opt('fold', false), paper = this.opt('paper', 'clean');
    var typed = paper === 'typed';
    var cur = EDITION[st.idx], dir = st.to === null ? 1 : (st.to > st.idx ? 1 : -1);
    var curImgs = [];
    if (cur) cur.imgs.forEach(function (im, k) {
      var pose = st.poses[k] || drift(cur.tone === 'quiet');
      var vis = k === st.photo;
      var tt = st.snap === k ? 'opacity 1.6s ease' : 'opacity 1.6s ease, transform ' + DRIFT_MS + 'ms linear';
      curImgs.push({ src: im.src, cap: im.cap, style: self.baseImg(im) + poseCss(pose) + ' opacity: ' + (vis ? 1 : 0) + '; transition: ' + tt + ';' });
    });
    var L = this.layerStyles(tr, st.p, dir, st.dragging);
    var inS = st.to !== null ? EDITION[st.to] : null;
    var inImg = inS && st.inPose ? { src: inS.imgs[0].src, style: this.baseImg(inS.imgs[0]) + poseCss(st.inPose) } : { src: '', style: '' };
    var curLayer = L.cur + (cur ? '' : ' background: #0B0B0B;');
    var inLayer = L.inc + ' background: #0B0B0B;';
    var cardH = (showDek ? 338 : 262) + (typed ? 14 : 0);
    var cardTop = low ? (H - 40 - cardH) : Math.round(450 - cardH / 2 + 30);
    var off = st.dx * SPACING / W, cards = [];
    for (var i = Math.max(0, st.idx - 2); i <= Math.min(N, st.idx + 2); i++) {
      var rel = (i - st.idx) + off / SPACING, t = Math.min(Math.abs(rel), 1);
      var x = W / 2 - CARD_W / 2 + (i - st.idx) * SPACING + off;
      var op = fold ? 1 - 0.12 * t : 1 - 0.45 * t;
      var anim = st.dragging ? 'none' : 'transform ' + DUR + 'ms ease, opacity ' + DUR + 'ms ease';
      var style = 'position: absolute; left: 0; top: ' + cardTop + 'px; width: ' + CARD_W + 'px; height: ' + cardH + 'px; color: #141414; perspective: 900px; transform-style: preserve-3d; transform: translateX(' + x.toFixed(1) + 'px); opacity: ' + op.toFixed(3) + '; transition: ' + anim + '; pointer-events: ' + (i === st.idx && st.to === null ? 'auto' : 'none') + ';';
      var pn = this.panels(t, cardH, paper, fold);
      if (st.dragging) pn.forEach(function (q) { q.style += ' transition: none;'; });
      else pn.forEach(function (q) { q.style += ' transition: transform ' + DUR + 'ms ease;'; q.shade += ' transition: background ' + DUR + 'ms ease;'; });
      var base = { style: style, panels: pn, typed: typed, clean: !typed, showDek: showDek };
      if (i < N) {
        var s = EDITION[i];
        cards.push((function (s, i) { return Object.assign(base, { isStory: true, isEnd: false, kicker: s.kicker, title: s.title, dek: s.dek, carried: !!s.carried,
          meta: s.mins + ' min read · ' + s.nphotos + (s.nphotos === 1 ? ' photo' : ' photos'),
          saveLabel: st.saved[s.id] ? 'Saved' : 'Later', save: function () { self.toggleSave(s.id); }, read: function () { self.openStory(i); } }); })(s, i));
      } else {
        cards.push(Object.assign(base, { isStory: false, isEnd: true }));
      }
    }
    var nSaved = Object.keys(st.saved).length;
    var endText = nSaved ? ('Your ' + nSaved + ' saved ' + (nSaved === 1 ? 'story' : 'stories') + ' will lead the noon edition, along with anything new.') : 'New stories arrive in the noon edition.';
    var segs = EDITION.map(function (s, i) {
      var c = i === st.idx ? 'rgba(255,255,255,0.85)' : st.saved[s.id] ? 'rgba(226,182,91,0.75)' : (st.passed[s.id] || i < st.idx) ? 'rgba(255,255,255,0.4)' : 'rgba(255,255,255,0.16)';
      return { style: 'flex: 1; height: 2px; border-radius: 1px; background: ' + c + '; transition: background 600ms ease;' };
    });
    var rd = null;
    if (st.reading !== null) {
      var r = EDITION[st.reading], rq = r.tone === 'quiet';
      rd = { loud: !rq, quiet: rq, kicker: r.kicker, title: r.title, byline: r.byline, mins: r.mins, hero: r.imgs[0],
        heroStyle: 'position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: ' + r.imgs[0].fx + '% ' + r.imgs[0].fy + '%;',
        quietHeroStyle: 'display: block; width: 100%; height: auto;',
        saveLabel: st.saved[r.id] ? 'Saved for later' : 'Save for later', save: function () { self.toggleSave(r.id); },
        nextStory: function () { self.closeStory(true); },
        blocks: r.blocks.map(function (b) {
          return { isP: b.kind === 'p', isSticky: b.kind === 'sticky', isInline: b.kind === 'inline', text: b.text || '', paras: b.paras || [], img: b.img || { src: '', cap: '', credit: '' },
            imgStyle: b.img ? 'position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: ' + b.img.fx + '% ' + b.img.fy + '%;' : '' };
        }) };
    } else {
      rd = { loud: false, quiet: false, hero: { src: '', cap: '', credit: '' }, blocks: [] };
    }
    return {
      down: function (e) { if (st.reading !== null || st.to !== null) return; self.startX = e.clientX; self.moved = false; },
      move: function (e) {
        if (self.startX === null || st.reading !== null) return;
        var dx = e.clientX - self.startX;
        if (!self.moved && Math.abs(dx) < 6) return;
        self.moved = true;
        var to = dx < 0 ? st.idx + 1 : st.idx - 1;
        if (to < 0 || to > N) { self.setState({ dragging: true, dx: dx * 0.25, to: null, p: 0 }); return; }
        var ch = { dragging: true, dx: dx, to: to, p: clamp(Math.abs(dx) / W, 0, 1) };
        if (st.to !== to) ch.inPose = drift(isQuiet(to));
        self.setState(ch);
      },
      up: function () {
        if (self.startX === null) return;
        self.startX = null;
        if (!self.moved) return;
        var s2 = self.state;
        if (s2.to !== null && s2.p > 0.2) { self.commit(s2.to); }
        else { self.setState({ dragging: false, dx: 0, p: 0 }); setTimeout(function () { if (!self.state.dragging && self.state.p === 0) self.setState({ to: null, inPose: null }); }, DUR); }
      },
      stop: function (e) { e.stopPropagation(); },
      curLayerStyle: curLayer, curImgs: curImgs,
      hasIncoming: st.to !== null, inLayerStyle: inLayer, inIsStory: !!inS, inImg: inImg,
      counter: st.idx < N ? (st.idx + 1) + ' of ' + N : 'Done', savedLabel: nSaved + ' saved',
      showProgress: this.opt('progressBar', true), segs: segs,
      cards: cards, endText: endText, restart: function () { self.setState({ idx: 0, photo: 0, prevPhoto: -1, poses: [drift(isQuiet(0))] }); },
      prev: function () { self.go(-1); }, next: function () { self.go(1); },
      prevOpacity: st.idx > 0 ? 1 : 0.25, nextOpacity: st.idx < N ? 1 : 0.25,
      arrowTop: cardTop + cardH / 2 - 22,
      toast: st.toast,
      readingOn: st.reading !== null, rd: rd, closeStory: function () { self.closeStory(false); },
      blackStyle: 'position: absolute; inset: 0; background: #000000; pointer-events: ' + (st.black ? 'auto' : 'none') + '; opacity: ' + st.black + '; transition: opacity ' + DUR + 'ms ease;'
    };
  }
}
