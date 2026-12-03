var EDITION = __DATA__;
var W = 390, SPACING = 264, CARD_W = 252, DUR = 460, ROTATE_MS = 7000, MOVE_S = 11;
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
// A subtle, random camera move: zoom in or out toward a random point, or a slow drift.
function randomMove(quiet, fx, fy) {
  var pts = [[22, 22], [78, 22], [22, 78], [78, 78], [50, 30], [50, 70], [fx, fy]];
  var o = pts[Math.floor(Math.random() * pts.length)];
  var r = Math.random();
  if (quiet) return { ox: fx, oy: fy, s0: 1.0, s1: 1.035, x0: 0, y0: 0, x1: 0, y1: 0 };
  if (r < 0.4) return { ox: o[0], oy: o[1], s0: 1.0, s1: 1.08, x0: 0, y0: 0, x1: 0, y1: 0 };
  if (r < 0.7) return { ox: o[0], oy: o[1], s0: 1.08, s1: 1.0, x0: 0, y0: 0, x1: 0, y1: 0 };
  var a = Math.random() * Math.PI * 2, d = 14;
  return { ox: 50, oy: 50, s0: 1.09, s1: 1.09, x0: Math.cos(a) * d, y0: Math.sin(a) * d, x1: -Math.cos(a) * d, y1: -Math.sin(a) * d };
}
function tf(m, end) {
  var s = end ? m.s1 : m.s0, x = end ? m.x1 : m.x0, y = end ? m.y1 : m.y0;
  return 'transform-origin: ' + m.ox + '% ' + m.oy + '%; transform: translate(' + x.toFixed(1) + 'px, ' + y.toFixed(1) + 'px) scale(' + s + ');';
}
function slots(s) { return s.imgs.length > 1 ? s.imgs : [s.imgs[0], s.imgs[0]]; }
class Component extends DCLogic {
  constructor(props) {
    super(props);
    var saved = {};
    EDITION.forEach(function (s) { if (s.carried) saved[s.id] = true; });
    var first = EDITION[0];
    this.state = { idx: 0, to: null, p: 0, dx: 0, dragging: false, photo: 0, prevPhoto: -1, moves: [randomMove(first.tone === 'quiet', first.imgs[0].fx, first.imgs[0].fy)], playing: false,
      inMove: null, saved: saved, passed: {}, toast: '', reading: null, black: 0 };
    this.startX = null;
  }
  componentDidMount() {
    var self = this;
    this.kick = setTimeout(function () { self.setState({ playing: true }); }, 80);
    this.rotTimer = setInterval(function () { self.rotate(); }, ROTATE_MS);
  }
  componentWillUnmount() { clearTimeout(this.kick); clearInterval(this.rotTimer); clearTimeout(this.toastT); clearTimeout(this.commitT); }
  opt(name, def) { var v = this.props[name]; return v === undefined || v === null ? def : v; }
  n() { return EDITION.length; }
  startPhoto(storyIdx, k, move) {
    var self = this, s = EDITION[storyIdx];
    var im = slots(s)[k];
    var moves = this.state.moves.slice();
    moves[k] = move || randomMove(s.tone === 'quiet', im.fx, im.fy);
    this.setState({ photo: k, prevPhoto: this.state.photo, moves: moves, playing: false });
    setTimeout(function () { self.setState({ playing: true }); }, 60);
  }
  rotate() {
    var st = this.state, s = EDITION[st.idx];
    if (!s || st.to !== null || st.dragging || st.reading !== null) return;
    var n = slots(s).length;
    this.startPhoto(st.idx, (st.photo + 1) % n);
  }
  prepareIncoming(to) {
    var s = EDITION[to];
    return s ? randomMove(s.tone === 'quiet', s.imgs[0].fx, s.imgs[0].fy) : null;
  }
  commit(to) {
    var self = this, dir = to > this.state.idx ? 1 : -1;
    var passed = Object.assign({}, this.state.passed);
    if (dir > 0 && EDITION[this.state.idx]) passed[EDITION[this.state.idx].id] = true;
    var inMove = this.state.inMove || this.prepareIncoming(to);
    this.setState({ dragging: false, to: to, p: 1, dx: -dir * W, passed: passed, inMove: inMove });
    clearTimeout(this.commitT);
    this.commitT = setTimeout(function () {
      self.setState({ idx: to, to: null, p: 0, dx: 0, photo: 0, prevPhoto: -1, moves: [inMove], inMove: null, playing: false });
      setTimeout(function () { self.setState({ playing: true }); }, 60);
    }, DUR);
  }
  go(dir) {
    var to = this.state.idx + dir, self = this;
    if (to < 0 || to > this.n() || this.state.to !== null) return;
    this.setState({ to: to, p: 0, dx: 0, dragging: true, inMove: this.prepareIncoming(to) });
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
      if (thenNext) { st.idx = Math.min(self.state.idx + 1, self.n()); st.photo = 0; st.prevPhoto = -1; var s = EDITION[st.idx]; st.moves = [s ? randomMove(s.tone === 'quiet', s.imgs[0].fx, s.imgs[0].fy) : null]; }
      self.setState(st);
      setTimeout(function () { self.setState({ black: 0 }); }, 80);
    }, DUR);
  }
  baseImg(im) { return 'position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: ' + im.fx + '% ' + im.fy + '%; will-change: transform, opacity;'; }
  layerStyles(tr, p, dir, dragging) {
    var t = dragging ? 'none' : 'opacity ' + DUR + 'ms ease, clip-path ' + DUR + 'ms ease';
    var base = 'position: absolute; inset: 0; overflow: hidden; transition: ' + t + ';';
    var r = ((1 - p) * 100).toFixed(2) + '%';
    var inc = base;
    if (tr === 'opposite') inc += 'clip-path: ' + (dir > 0 ? 'inset(0 ' + r + ' 0 0)' : 'inset(0 0 0 ' + r + ')') + ';';
    else inc += 'opacity: ' + p.toFixed(3) + ';';
    return { cur: base, inc: inc };
  }
  renderVals() {
    var self = this, st = this.state, N = this.n();
    var tr = this.opt('transition', 'fade');
    var low = this.opt('cardPosition', 'center') === 'low';
    var showDek = this.opt('showDek', true);
    var cur = EDITION[st.idx], dir = st.to === null ? 1 : (st.to > st.idx ? 1 : -1);
    var curImgs = [];
    if (cur) slots(cur).forEach(function (im, k) {
      var m = st.moves[k];
      var isCur = k === st.photo, isPrev = k === st.prevPhoto;
      var style = self.baseImg(im);
      if (isCur && m) style += tf(m, st.playing) + ' opacity: 1; transition: opacity 1.6s ease, transform ' + (st.playing ? MOVE_S + 's' : '0s') + ' ease-out;';
      else if (isPrev && m) style += tf(m, true) + ' opacity: 0; transition: opacity 1.6s ease;';
      else style += ' opacity: 0; transition: opacity 1.6s ease;';
      curImgs.push({ src: im.src, cap: im.cap, style: style });
    });
    var L = this.layerStyles(tr, st.p, dir, st.dragging);
    var inS = st.to !== null ? EDITION[st.to] : null;
    var inImg = inS && st.inMove ? { src: inS.imgs[0].src, style: this.baseImg(inS.imgs[0]) + tf(st.inMove, false) } : { src: '', style: '' };
    var curLayer = L.cur + (cur ? '' : ' background: #0B0B0B;');
    var inLayer = L.inc + ' background: #0B0B0B;';
    var cardH = showDek ? 338 : 262;
    var cardTop = low ? (844 - 44 - cardH) : Math.round(450 - cardH / 2 + 30);
    var off = st.dx * SPACING / W, cards = [];
    for (var i = Math.max(0, st.idx - 2); i <= Math.min(N, st.idx + 2); i++) {
      var rel = (i - st.idx) + off / SPACING, t = Math.min(Math.abs(rel), 1);
      var x = W / 2 - CARD_W / 2 + (i - st.idx) * SPACING + off;
      var op = 1 - 0.45 * t;
      var anim = st.dragging ? 'none' : 'transform ' + DUR + 'ms ease, opacity ' + DUR + 'ms ease';
      var style = 'position: absolute; left: 0; top: ' + cardTop + 'px; width: ' + CARD_W + 'px; height: ' + cardH + 'px; box-sizing: border-box; padding: 18px 18px 16px; border-radius: 4px; background: #FAFAF8; color: #141414; box-shadow: 0 18px 50px rgba(0,0,0,0.35); display: flex; flex-direction: column; transform: translateX(' + x.toFixed(1) + 'px); opacity: ' + op.toFixed(3) + '; transition: ' + anim + '; pointer-events: ' + (i === st.idx && st.to === null ? 'auto' : 'none') + ';';
      if (i < N) {
        var s = EDITION[i];
        cards.push((function (s, i) { return { style: style, isStory: true, isEnd: false, kicker: s.kicker, title: s.title, dek: s.dek, carried: !!s.carried, showDek: showDek,
          meta: s.mins + ' min read · ' + s.nphotos + (s.nphotos === 1 ? ' photo' : ' photos'),
          saveLabel: st.saved[s.id] ? 'Saved' : 'Later', save: function () { self.toggleSave(s.id); }, read: function () { self.openStory(i); } }; })(s, i));
      } else {
        cards.push({ style: style, isStory: false, isEnd: true });
      }
    }
    var nSaved = Object.keys(st.saved).length;
    var endText = nSaved ? ('Your ' + nSaved + ' saved ' + (nSaved === 1 ? 'story' : 'stories') + ' will lead the noon edition, along with anything new.') : 'New stories arrive in the noon edition.';
    var segs = EDITION.map(function (s, i) {
      var c = i === st.idx ? '#FFFFFF' : st.saved[s.id] ? '#E2B65B' : (st.passed[s.id] || i < st.idx) ? 'rgba(255,255,255,0.55)' : 'rgba(255,255,255,0.22)';
      return { style: 'flex: 1; height: 3px; border-radius: 2px; background: ' + c + ';' };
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
        if (st.to !== to) ch.inMove = self.prepareIncoming(to);
        self.setState(ch);
      },
      up: function () {
        if (self.startX === null) return;
        self.startX = null;
        if (!self.moved) return;
        var s2 = self.state;
        if (s2.to !== null && s2.p > 0.2) { self.commit(s2.to); }
        else { self.setState({ dragging: false, dx: 0, p: 0 }); setTimeout(function () { if (!self.state.dragging && self.state.p === 0) self.setState({ to: null, inMove: null }); }, DUR); }
      },
      stop: function (e) { e.stopPropagation(); },
      curLayerStyle: curLayer, curImgs: curImgs,
      hasIncoming: st.to !== null, inLayerStyle: inLayer, inIsStory: !!inS, inImg: inImg,
      counter: st.idx < N ? (st.idx + 1) + ' of ' + N : 'Done', savedLabel: nSaved + ' saved',
      showProgress: this.opt('progressBar', false),
      segs: segs, progressLeft: (EDITION.filter(function (s) { return s.carried; }).length) + ' carried over from this morning', progressRight: Math.max(0, N - st.idx - 1) + ' to go',
      cards: cards, endText: endText, restart: function () { self.setState({ idx: 0, photo: 0, prevPhoto: -1, moves: [randomMove(EDITION[0].tone === 'quiet', EDITION[0].imgs[0].fx, EDITION[0].imgs[0].fy)] }); },
      prev: function () { self.go(-1); }, next: function () { self.go(1); },
      prevOpacity: st.idx > 0 ? 1 : 0.25, nextOpacity: st.idx < N ? 1 : 0.25,
      arrowTop: cardTop + cardH / 2 - 22,
      toast: st.toast,
      readingOn: st.reading !== null, rd: rd, closeStory: function () { self.closeStory(false); },
      blackStyle: 'position: absolute; inset: 0; background: #000000; pointer-events: ' + (st.black ? 'auto' : 'none') + '; opacity: ' + st.black + '; transition: opacity ' + DUR + 'ms ease;'
    };
  }
}
