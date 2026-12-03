var EDITION = __DATA__;
var W = 390, H = 844, SPACING = 264, CARD_W = 244, DUR = 460, ROTATE_MS = 8000, DRIFT_MS = 9000, A_MAX = 174, B_MAX = 177;
// Folded notes wait at the screen edges at this size; a full swipe or tap plays over SLOW_MS.
var ARC_DROP = 58, FOLD_SCALE = 0.56, PLAIN_SCALE = 0.38, EDGE = 8, SLOW_MS = 1700, FAST_MS = 1000;
var SIDE = W - EDGE - (CARD_W / 4) * FOLD_SCALE - W / 2, PLAIN_SIDE = W - EDGE - (CARD_W / 2) * PLAIN_SCALE - W / 2;
function easeOut(k) { return 1 - Math.pow(1 - k, 3); }
function ease(k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
// Automatic framing. Each photo carries a region of interest (people, or the salient part of a scene)
// found by the analysis step. The photo is scaled and placed so that region sits in the open window
// between the masthead and the story card. If filling the whole screen would crop the region, the photo
// is shown larger than the window but not full-screen, over a blurred, darkened copy of itself.
var WIN_TOP = 84;
function frameFor(im, G) {
  var cardTop = G.cardTop;
  var w = im.w || 1600, h = im.h || 1067, r = im.roi || [0.15, 0.15, 0.85, 0.85];
  var wy0 = WIN_TOP, wy1 = cardTop - 14, winH = wy1 - wy0;
  // Where the sharp photo gives way to the blur: the top of the card, or halfway down it.
  var edge = G.blurEdge === 'middle' ? cardTop + G.cardH / 2 : cardTop;
  var topReq = wy0 - 20, botReq = edge + 45;
  var rw = (r[2] - r[0]) * w, rh = (r[3] - r[1]) * h;
  var sCover = Math.max(W / w, H / h), sFit = Math.min(W * 0.94 / rw, winH * 0.94 / rh), sFloor = Math.max(W / w, (botReq - topReq) / h);
  // Judgement: textures (a city from the air, a crowd) fill the screen; so does any photo that would
  // only lose a sliver by filling. Everything else keeps its region of interest in view.
  var s = (im.fill || sFit >= sCover * 0.85) ? sCover : Math.max(sFit, sFloor);
  var dw = w * s, dh = h * s, full = dh >= H - 0.5 && dw >= W - 0.5;
  var ox = clamp(W / 2 - (r[0] + r[2]) / 2 * dw, W - dw, 0);
  var oy = (wy0 + wy1) / 2 - (r[1] + r[3]) / 2 * dh;
  oy = full ? clamp(oy, H - dh, 0) : clamp(oy, botReq - dh, topReq);
  var scene = im.kind === 'scene';
  var cx = scene ? 70 : 22, cy = full ? 16 : 8;
  return { s: s, ox: ox, oy: oy, dw: dw, dh: dh, full: full, scene: scene,
    xmin: Math.max(W - dw - ox, -cx), xmax: Math.min(-ox, cx),
    ymin: full ? Math.max(H - dh - oy, -cy) : -cy, ymax: full ? Math.min(-oy, cy) : cy };
}
// Endless drift: each photo wanders between random waypoints at a constant, slow speed, inside the
// slack its frame allows. Every leg starts where the last one ended, so the motion never resets.
// Wide scenes pan further, so over time the reader sees the whole picture.
function drift(quiet, prev, F) {
  var sMin = 1.0, sMax = quiet ? 1.025 : (F.scene ? 1.04 : 1.06);
  var xmin = Math.min(F.xmin, 0), xmax = Math.max(F.xmax, 0), ymin = Math.min(F.ymin, 0), ymax = Math.max(F.ymax, 0);
  if (quiet) { xmin *= 0.3; xmax *= 0.3; ymin *= 0.3; ymax *= 0.3; }
  if (!prev) return { s: sMin + Math.random() * (sMax - sMin) * 0.5, x: xmin + Math.random() * (xmax - xmin), y: ymin + Math.random() * (ymax - ymin), h: Math.random() * Math.PI * 2 };
  var h = prev.h + (Math.random() - 0.5) * 1.4;
  var step = quiet ? 3 : (F.scene ? 14 + Math.random() * 8 : 6 + Math.random() * 4);
  var x = prev.x + Math.cos(h) * step, y = prev.y + Math.sin(h) * step * 0.6;
  if (x < xmin || x > xmax) { x = clamp(x, xmin, xmax); h = Math.PI - h; }
  if (y < ymin || y > ymax) { y = clamp(y, ymin, ymax); h = -h; }
  var s = clamp(prev.s + (Math.random() - 0.5) * (quiet ? 0.008 : 0.02), sMin, sMax);
  return { s: s, x: x, y: y, h: h };
}
function poseCss(p) { return 'transform: translate(' + p.x.toFixed(1) + 'px, ' + p.y.toFixed(1) + 'px) scale(' + p.s.toFixed(4) + ');'; }
function isQuiet(i) { return EDITION[i] && EDITION[i].tone === 'quiet'; }
class Component extends DCLogic {
  constructor(props) {
    super(props);
    var saved = {};
    EDITION.forEach(function (s) { if (s.carried) saved[s.id] = true; });
    this.state = { idx: 0, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, poses: [this.pose(0, 0)],
      inPose: null, saved: saved, passed: {}, toast: '', reading: null, black: 0 };
    this.startX = null;
  }
  componentDidMount() {
    var self = this;
    this.kick = setTimeout(function () { self.step(); }, 60);
    this.driftTimer = setInterval(function () { self.step(); }, DRIFT_MS);
    this.rotTimer = setInterval(function () { self.rotate(); }, ROTATE_MS);
  }
  componentWillUnmount() { clearTimeout(this.kick); clearInterval(this.driftTimer); clearInterval(this.rotTimer); clearTimeout(this.toastT); cancelAnimationFrame(this.raf); }
  opt(name, def) { var v = this.props[name]; return v === undefined || v === null ? def : v; }
  n() { return EDITION.length; }
  // Advance the visible photo to its next waypoint.
  step() {
    var st = this.state, poses = st.poses.slice();
    poses[st.photo] = this.pose(st.idx, st.photo, poses[st.photo]);
    this.setState({ poses: poses });
  }
  rotate() {
    var self = this, st = this.state, s = EDITION[st.idx];
    if (!s || s.imgs.length < 2 || st.to !== null || st.dragging || st.reading !== null) return;
    var k = (st.photo + 1) % s.imgs.length, poses = st.poses.slice();
    poses[k] = this.pose(st.idx, k);
    this.setState({ photo: k, prevPhoto: st.photo, poses: poses, snap: k });
    setTimeout(function () { self.setState({ snap: -1 }); self.step(); }, 60);
  }
  // Animate the swipe in JavaScript so the fold plays in order (left-right, then top-bottom) even on arrow taps.
  tween(toDx, toP, done, fromRest) {
    var self = this, d0 = this.state.dx, p0 = this.state.p, t0 = null;
    var frac = Math.max(0.25, Math.abs(toDx - d0) / W);
    var dur = (this.opt('fold', false) ? SLOW_MS : FAST_MS) * frac, fn = fromRest ? ease : easeOut;
    cancelAnimationFrame(this.raf);
    function frame(now) {
      if (t0 === null) t0 = now;
      var k = Math.min(1, (now - t0) / dur), e = fn(k);
      self.setState({ dragging: true, dx: d0 + (toDx - d0) * e, p: p0 + (toP - p0) * e });
      if (k < 1) self.raf = requestAnimationFrame(frame); else done();
    }
    this.raf = requestAnimationFrame(frame);
  }
  commit(to, fromRest) {
    var self = this, dir = to > this.state.idx ? 1 : -1;
    var passed = Object.assign({}, this.state.passed);
    if (dir > 0 && EDITION[this.state.idx]) passed[EDITION[this.state.idx].id] = true;
    var inPose = this.state.inPose || this.pose(to, 0);
    this.setState({ to: to, passed: passed, inPose: inPose });
    this.tween(-dir * W, 1, function () {
      self.setState({ idx: to, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, poses: [inPose], inPose: null, snap: 0 });
      setTimeout(function () { self.setState({ snap: -1 }); self.step(); }, 60);
    }, fromRest);
  }
  snapBack() {
    var self = this;
    this.tween(0, 0, function () { self.setState({ dragging: false, to: null, inPose: null, dx: 0, p: 0 }); });
  }
  go(dir) {
    var to = this.state.idx + dir;
    if (to < 0 || to > this.n() || this.state.to !== null) return;
    this.setState({ to: to, inPose: this.pose(to, 0) });
    this.commit(to, true);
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
      if (thenNext) { st.idx = Math.min(self.state.idx + 1, self.n()); st.photo = 0; st.prevPhoto = -1; st.poses = [self.pose(st.idx, 0)]; }
      self.setState(st);
      setTimeout(function () { self.setState({ black: 0 }); }, 80);
    }, DUR);
  }
  geom() {
    var showDek = this.opt('showDek', true), low = this.opt('cardPosition', 'low') === 'low';
    var cardH = showDek ? 300 : 262;
    return { cardH: cardH, cardTop: low ? (H - 40 - cardH) : Math.round(450 - cardH / 2 + 30), blurEdge: this.opt('blurEdge', 'top') };
  }
  pose(i, k, prev) {
    var s = EDITION[i]; if (!s) return { s: 1, x: 0, y: 0, h: 0 };
    var im = s.imgs[k] || s.imgs[0];
    return drift(s.tone === 'quiet', prev, frameFor(im, this.geom()));
  }
  // The sharp photo at its automatic frame, plus a blurred fill when it doesn't cover the screen.
  photo(im, pose, extra) {
    var F = frameFor(im, this.geom());
    var mask = '';
    if (!F.full) {
      var top = F.oy > 0 ? 'transparent 0px, #000 46px' : '#000 0px';
      var g = 'linear-gradient(180deg, ' + top + ', #000 calc(100% - 90px), transparent 100%)';
      mask = ' -webkit-mask-image: ' + g + '; mask-image: ' + g + ';';
    }
    return { full: F.full, fill: !F.full,
      fillStyle: 'position: absolute; left: -40px; top: -40px; width: ' + (W + 80) + 'px; height: ' + (H + 80) + 'px; object-fit: cover; object-position: ' + im.fx + '% ' + im.fy + '%; filter: blur(24px) brightness(0.6) saturate(1.1);',
      style: 'position: absolute; left: ' + F.ox.toFixed(1) + 'px; top: ' + F.oy.toFixed(1) + 'px; width: ' + F.dw.toFixed(1) + 'px; height: ' + F.dh.toFixed(1) + 'px; max-width: none; transform-origin: 50% 50%; will-change: transform;' + mask + ' ' + poseCss(pose) + (extra || '') };
  }
  layerStyles(tr, p, dir, dragging) {
    var t = dragging ? 'none' : 'opacity ' + DUR + 'ms ease, clip-path ' + DUR + 'ms ease';
    var base = 'position: absolute; inset: 0; overflow: hidden; transition: ' + t + ';';
    var r = ((1 - p) * 100).toFixed(2) + '%';
    var inc = base;
    if (tr === 'opposite') inc += 'clip-path: ' + (dir > 0 ? 'inset(0 ' + r + ' 0 0)' : 'inset(0 0 0 ' + r + ')') + ';';
    else inc += 'opacity: ' + p.toFixed(3) + ';';
    return { cur: base, inc: inc };
  }
  // A card folded twice: first the bottom half up over the top, then the right half over the left.
  // t = 1 (off to the side) is fully folded into a small blank square; t = 0 (center) is flat.
  // Coming in, it opens left-to-right first, then top-to-bottom.
  fold(t, cardH, on) {
    var hw = CARD_W / 2, hh = cardH / 2;
    var ka = on ? clamp((t - 0.5) / 0.5, 0, 1) : 0, kb = on ? clamp(t / 0.5, 0, 1) : 0;
    var a = A_MAX * ease(ka), b = B_MAX * ease(kb);
    var ar = a * Math.PI / 180, br = b * Math.PI / 180;
    var extW = hw + hw * Math.max(0, Math.cos(ar)), extH = hh + hh * Math.max(0, Math.cos(br));
    var crease = on ? 0.09 : 0;
    var paper = 'background: #FAFAF8;', back = 'background: #F1F0EB; background-image: linear-gradient(90deg, rgba(0,0,0,0) 78%, rgba(0,0,0,0.07)), linear-gradient(180deg, rgba(0,0,0,0) 78%, rgba(0,0,0,0.07)), linear-gradient(135deg, rgba(255,255,255,0.55), rgba(255,255,255,0) 60%); box-shadow: inset 0 0 0 0.5px rgba(0,0,0,0.10);';
    function shade(angle, axis, row, col) {
      var sn = Math.abs(Math.sin(angle * Math.PI / 180)), layers = [];
      if (crease && row === 1) layers.push('linear-gradient(180deg, rgba(0,0,0,' + crease + ') 0px, rgba(0,0,0,0) 3px, rgba(255,255,255,0.5) 3px, rgba(255,255,255,0) 6px)');
      if (crease && row === 0) layers.push('linear-gradient(0deg, rgba(0,0,0,' + (crease * 0.7).toFixed(3) + ') 0px, rgba(0,0,0,0) 4px)');
      if (crease && col === 1) layers.push('linear-gradient(90deg, rgba(0,0,0,' + crease + ') 0px, rgba(0,0,0,0) 3px, rgba(255,255,255,0.5) 3px, rgba(255,255,255,0) 6px)');
      if (crease && col === 0) layers.push('linear-gradient(270deg, rgba(0,0,0,' + (crease * 0.7).toFixed(3) + ') 0px, rgba(0,0,0,0) 4px)');
      if (sn > 0.002) layers.push('linear-gradient(' + (axis === 'x' ? '180deg' : '90deg') + ', rgba(0,0,0,' + (0.28 * sn).toFixed(3) + '), rgba(0,0,0,' + (0.1 * sn).toFixed(3) + '))');
      return 'position: absolute; inset: 0; pointer-events: none;' + (layers.length ? ' background: ' + layers.join(', ') + ';' : '');
    }
    function tile(row, col) {
      var flap = row === 1;
      var style = 'position: absolute; left: 0; top: ' + (row * hh).toFixed(2) + 'px; width: ' + hw + 'px; height: ' + (hh + (row === 0 ? 0.5 : 0)).toFixed(2) + 'px; transform-style: preserve-3d; transform-origin: 50% 0;' + (flap ? ' transform: rotateX(' + b.toFixed(2) + 'deg);' : '');
      var face = 'position: absolute; inset: 0; overflow: hidden; backface-visibility: hidden; -webkit-backface-visibility: hidden;';
      var inner = 'position: absolute; left: ' + (-col * hw) + 'px; top: ' + (-row * hh).toFixed(2) + 'px; width: ' + CARD_W + 'px; height: ' + cardH + 'px; box-sizing: border-box; padding: 18px 18px 16px; display: flex; flex-direction: column; ' + paper;
      var backT = row === 0 && col === 1 ? 'rotateY(180deg)' : 'rotateX(180deg)';
      var ang = flap ? b : (col === 1 ? a : 0);
      return { style: style, front: face, inner: inner, back: face + ' transform: ' + backT + '; ' + back, shade: shade(ang, flap ? 'x' : 'y', row, col), backShade: shade(ang, flap ? 'x' : 'y', -1, -1) };
    }
    var left = 'position: absolute; left: 0; top: 0; width: ' + hw + 'px; height: ' + cardH + 'px; transform-style: preserve-3d;';
    var right = 'position: absolute; left: ' + hw + 'px; top: 0; width: ' + hw + 'px; height: ' + cardH + 'px; transform-style: preserve-3d; transform-origin: 0 50%; transform: translateZ(' + (12 * ka).toFixed(2) + 'px) rotateY(' + (-a).toFixed(2) + 'deg);';
    var shadow = 'position: absolute; left: 0; top: 0; width: ' + extW.toFixed(1) + 'px; height: ' + extH.toFixed(1) + 'px; border-radius: 2px; box-shadow: 0 18px 40px rgba(0,0,0,0.38); transform: translateZ(-1px); pointer-events: none;';
    return { left: left, right: right, shadow: shadow, lt: [tile(0, 0), tile(1, 0)], rt: [tile(0, 1), tile(1, 1)], extW: extW, extH: extH };
  }
  renderVals() {
    var self = this, st = this.state, N = this.n();
    var tr = this.opt('transition', 'fade');
    var low = this.opt('cardPosition', 'low') === 'low';
    var showDek = this.opt('showDek', true);
    var fold = this.opt('fold', false);
    var cur = EDITION[st.idx], dir = st.to === null ? 1 : (st.to > st.idx ? 1 : -1);
    var curImgs = [];
    if (cur) cur.imgs.forEach(function (im, k) {
      var pose = st.poses[k] || self.pose(st.idx, k);
      var vis = k === st.photo;
      var tt = st.snap === k ? 'none' : 'transform ' + DRIFT_MS + 'ms linear';
      var P = self.photo(im, pose, ' transition: ' + tt + ';');
      P.src = im.src; P.cap = im.cap;
      P.wrap = 'position: absolute; inset: 0; overflow: hidden; opacity: ' + (vis ? 1 : 0) + '; transition: opacity 1.6s ease;';
      curImgs.push(P);
    });
    var L = this.layerStyles(tr, st.p, dir, st.dragging);
    var inS = st.to !== null ? EDITION[st.to] : null;
    var inImg = inS && st.inPose ? Object.assign(this.photo(inS.imgs[0], st.inPose), { src: inS.imgs[0].src }) : { src: '', style: '', fill: false, fillStyle: '' };
    var curLayer = L.cur + (cur ? '' : ' background: #0B0B0B;');
    var inLayer = L.inc + ' background: #0B0B0B;';
    var G = this.geom(), cardH = G.cardH, cardTop = G.cardTop;
    var off = st.dx * SPACING / W, cards = [], idle = st.to === null && !st.dragging;
    for (var i = Math.max(0, st.idx - 2); i <= Math.min(N, st.idx + 2); i++) {
      var rel = (i - st.idx) + st.dx / W, ar = Math.abs(rel), t = Math.min(ar, 1), sg = rel < 0 ? -1 : 1;
      var F = this.fold(t, cardH, fold), sc = 1, cx;
      // Side cards wait lower and smaller at the screen edges (folded squares, or small plain cards),
      // and arc up into place as they come in. Past one step away they slide off.
      var side = fold ? SIDE : PLAIN_SIDE;
      cx = W / 2 + sg * (ar <= 1 ? side * ar : side + (ar - 1) * 260);
      sc = 1 - (1 - (fold ? FOLD_SCALE : PLAIN_SCALE)) * t;
      var cy = cardTop + cardH / 2 + ARC_DROP * Math.min(ar, 1.4) * Math.min(ar, 1.4);
      var tx = cx - sc * F.extW / 2, ty = cy - sc * F.extH / 2;
      var op = fold ? 1 : 1 - 0.2 * t;
      var tappable = idle && (i === st.idx || ar === 1);
      var style = 'position: absolute; left: 0; top: 0; width: ' + CARD_W + 'px; height: ' + cardH + 'px; color: #141414; perspective: 1100px; transform-style: preserve-3d; transform-origin: 0 0; transform: translate(' + tx.toFixed(1) + 'px, ' + ty.toFixed(1) + 'px) scale(' + sc.toFixed(4) + '); opacity: ' + op.toFixed(3) + '; z-index: ' + (50 - Math.round(ar * 10)) + '; cursor: ' + (i !== st.idx && tappable ? 'pointer' : 'auto') + '; pointer-events: ' + (tappable ? 'auto' : 'none') + ';';
      var tap = (function (i) { return function () { if (i > self.state.idx) self.go(1); else if (i < self.state.idx) self.go(-1); }; })(i);
      var base = { style: style, F: F, showDek: showDek, tap: tap };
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
        if (to < 0 || to > N) { self.setState({ dragging: true, dx: dx * 0.25, p: 0 }); return; }
        var ch = { dragging: true, dx: dx, to: to, p: clamp(Math.abs(dx) / W, 0, 1) };
        if (st.to !== to) ch.inPose = self.pose(to, 0);
        self.setState(ch);
      },
      up: function () {
        if (self.startX === null) return;
        self.startX = null;
        if (!self.moved) return;
        var s2 = self.state;
        if (s2.to !== null && s2.p > 0.3) { self.commit(s2.to, false); }
        else if (s2.to !== null || s2.dx !== 0) { self.snapBack(); }
      },
      stop: function (e) { e.stopPropagation(); },
      curLayerStyle: curLayer, curImgs: curImgs,
      hasIncoming: st.to !== null, inLayerStyle: inLayer, inIsStory: !!inS, inImg: inImg,
      counter: st.idx < N ? (st.idx + 1) + ' of ' + N : 'Done', savedLabel: nSaved + ' saved',
      showProgress: this.opt('progressBar', true), segs: segs,
      cards: cards, endText: endText, restart: function () { self.setState({ idx: 0, photo: 0, prevPhoto: -1, poses: [self.pose(0, 0)] }); },
      prev: function () { self.go(-1); }, next: function () { self.go(1); },
      prevOpacity: st.idx > 0 ? 1 : 0.25, nextOpacity: st.idx < N ? 1 : 0.25,
      arrowTop: cardTop + cardH / 2 - 22, showArrows: false,
      toast: st.toast,
      readingOn: st.reading !== null, rd: rd, closeStory: function () { self.closeStory(false); },
      blackStyle: 'position: absolute; inset: 0; background: #000000; pointer-events: ' + (st.black ? 'auto' : 'none') + '; opacity: ' + st.black + '; transition: opacity ' + DUR + 'ms ease;'
    };
  }
}
