import json
E=json.load(open('pipe/edition.json'))
DATA=json.dumps(E,ensure_ascii=False).replace('</','<\\/').replace("'","\\u0027")
SVG=lambda d,s=18,c='currentColor':f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" aria-hidden="true" style="display: block; flex-shrink: 0"><path d="{d}" fill="none" stroke="{c}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"></path></svg>'
BOOK='M6 3h12v18l-6-4-6 4z'; BOOKF='M6 3h12v18l-6-4-6 4z'; ARROW='M5 12h14M13 6l6 6-6 6'; CLOSE='M6 6l12 12M18 6L6 18'; LEFT='M15 5l-7 7 7 7'; RIGHT='M9 5l7 7-7 7'
TEMPLATE=r'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>__TITLE__</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&amp;family=Newsreader:ital,opsz,wght@0,6..72,400;0,6..72,500;0,6..72,600;1,6..72,400&amp;display=swap">
<style>
body{margin:0}
a{color:#1A1A1A}a:hover{color:#000000}
</style>
</helmet>
<div style="width: 390px; height: 844px; position: relative; overflow: hidden; background: #000000; font-family: Inter, system-ui, sans-serif; color: #FFFFFF; user-select: none; -webkit-user-select: none; touch-action: pan-y" onPointerDown="{{ down }}" onPointerMove="{{ move }}" onPointerUp="{{ up }}" onPointerLeave="{{ up }}" onPointerCancel="{{ up }}">

<div style="{{ curLayerStyle }}">
<sc-for list="{{ curImgs }}" as="im" hint-placeholder-count="1">
<img src="{{ im.src }}" alt="{{ im.cap }}" draggable="false" style="{{ im.style }}">
</sc-for>
</div>
<sc-if value="{{ hasIncoming }}" hint-placeholder-val="{{ false }}">
<div style="{{ inLayerStyle }}">
<sc-if value="{{ inIsStory }}" hint-placeholder-val="{{ true }}"><img src="{{ inImg.src }}" alt="" draggable="false" style="{{ inImg.style }}"></sc-if>
</div>
</sc-if>

<div style="position: absolute; left: 0; right: 0; top: 0; height: 190px; background: linear-gradient(rgba(0,0,0,0.62), rgba(0,0,0,0)); pointer-events: none"></div>
<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 220px; background: linear-gradient(rgba(0,0,0,0), rgba(0,0,0,0.5)); pointer-events: none"></div>

<div style="position: absolute; left: 20px; right: 16px; top: 22px; display: flex; align-items: flex-start; justify-content: space-between; text-shadow: 0 1px 6px rgba(0,0,0,0.5)">
<div><div style="font-family: Newsreader, Georgia, serif; font-size: 24px; font-weight: 600; letter-spacing: 0.01em">Anchorage Daily News</div><div style="font-size: 12px; color: #E9E9E9; margin-top: 3px">Thursday, Dec. 3 · Morning edition</div></div>
<div style="display: flex; flex-direction: column; align-items: flex-end; gap: 6px; padding-top: 4px"><div style="font-size: 12px; font-weight: 600">{{ counter }}</div><div style="font-size: 11px; color: #E9E9E9; display: flex; align-items: center; gap: 4px">__BOOKSM__{{ savedLabel }}</div></div>
</div>

<sc-if value="{{ showProgress }}" hint-placeholder-val="{{ false }}">
<div style="position: absolute; left: 20px; right: 20px; top: 84px; display: flex; gap: 4px" aria-label="Edition progress">
<sc-for list="{{ segs }}" as="g" hint-placeholder-count="8"><span style="{{ g.style }}"></span></sc-for>
</div>
<div style="position: absolute; left: 20px; right: 20px; top: 94px; display: flex; justify-content: space-between; font-size: 10.5px; color: #E9E9E9; text-shadow: 0 1px 4px rgba(0,0,0,0.6)"><span>{{ progressLeft }}</span><span>{{ progressRight }}</span></div>
</sc-if>

<sc-for list="{{ cards }}" as="c" hint-placeholder-count="3">
<div style="{{ c.style }}">
<sc-if value="{{ c.isStory }}" hint-placeholder-val="{{ true }}">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="font-size: 10px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">{{ c.kicker }}</span><sc-if value="{{ c.carried }}" hint-placeholder-val="{{ false }}"><span style="font-size: 9px; font-weight: 700; letter-spacing: 0.06em; text-transform: uppercase; color: #8A5A00; border: 1px solid #C9A04A; border-radius: 4px; padding: 2px 5px">Saved this morning</span></sc-if></div>
<div style="margin-top: 10px; font-family: Newsreader, Georgia, serif; font-size: 21px; font-weight: 600; line-height: 1.16; color: #141414; display: -webkit-box; -webkit-line-clamp: 4; -webkit-box-orient: vertical; overflow: hidden">{{ c.title }}</div>
<sc-if value="{{ c.showDek }}" hint-placeholder-val="{{ true }}"><div style="margin-top: 8px; font-size: 12.5px; line-height: 1.42; color: #4A4A4A; display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden">{{ c.dek }}</div></sc-if>
<div style="flex: 1"></div>
<div style="margin-top: 12px; padding-top: 10px; border-top: 1px solid #E3E3E0; font-size: 11px; color: #6B6B6B">{{ c.meta }}</div>
<div style="margin-top: 12px; display: flex; gap: 8px">
<button type="button" onClick="{{ c.save }}" aria-label="Save for later" style="flex: 1; height: 44px; border-radius: 10px; border: 1px solid #D5D5D1; background: #FFFFFF; color: #1A1A1A; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 6px">__BOOK__{{ c.saveLabel }}</button>
<button type="button" onClick="{{ c.read }}" style="flex: 1; height: 44px; border-radius: 10px; border: none; background: #141414; color: #FFFFFF; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 6px">Read__ARROW__</button>
</div>
</sc-if>
<sc-if value="{{ c.isEnd }}" hint-placeholder-val="{{ false }}">
<div style="font-size: 10px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">End of this edition</div>
<div style="margin-top: 10px; font-family: Newsreader, Georgia, serif; font-size: 23px; font-weight: 600; line-height: 1.15; color: #141414">You’re caught up.</div>
<div style="margin-top: 10px; font-size: 13px; line-height: 1.45; color: #4A4A4A">{{ endText }}</div>
<div style="flex: 1"></div><div style="margin-top: 12px; padding-top: 10px; border-top: 1px solid #E3E3E0; font-size: 11px; color: #6B6B6B">Next edition at noon</div>
<button type="button" onClick="{{ restart }}" style="margin-top: 12px; width: 100%; height: 44px; border-radius: 10px; border: none; background: #141414; color: #FFFFFF; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600">Back to the first story</button>
</sc-if>
</div>
</sc-for>

<button type="button" onClick="{{ prev }}" aria-label="Previous story" style="position: absolute; left: 6px; top: {{ arrowTop }}px; width: 44px; height: 44px; border-radius: 22px; border: none; background: rgba(0,0,0,0.28); color: #FFFFFF; display: flex; align-items: center; justify-content: center; padding: 0; opacity: {{ prevOpacity }}">__LEFT__</button>
<button type="button" onClick="{{ next }}" aria-label="Next story" style="position: absolute; right: 6px; top: {{ arrowTop }}px; width: 44px; height: 44px; border-radius: 22px; border: none; background: rgba(0,0,0,0.28); color: #FFFFFF; display: flex; align-items: center; justify-content: center; padding: 0; opacity: {{ nextOpacity }}">__RIGHT__</button>

<sc-if value="{{ toast }}" hint-placeholder-val="{{ false }}">
<div style="position: absolute; left: 50%; bottom: 40px; transform: translateX(-50%); padding: 10px 14px; border-radius: 10px; background: rgba(20,20,20,0.92); color: #FFFFFF; font-size: 12.5px; font-weight: 500; white-space: nowrap">{{ toast }}</div>
</sc-if>

<sc-if value="{{ readingOn }}" hint-placeholder-val="{{ false }}">
<div style="position: absolute; inset: 0; background: #0D0D0D; overflow-y: auto; overflow-x: hidden; user-select: text; -webkit-user-select: text" onPointerDown="{{ stop }}">
<sc-if value="{{ rd.loud }}" hint-placeholder-val="{{ true }}">
<div style="position: relative; height: 640px; overflow: hidden"><img src="{{ rd.hero.src }}" alt="{{ rd.hero.cap }}" style="{{ rd.heroStyle }}"><div style="position: absolute; left: 0; right: 0; bottom: 0; height: 360px; background: linear-gradient(rgba(13,13,13,0), #0D0D0D)"></div>
<div style="position: absolute; left: 22px; right: 22px; bottom: 26px"><div style="font-size: 10.5px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #FFD27A">{{ rd.kicker }}</div><h1 style="margin: 8px 0 0; font-family: Newsreader, Georgia, serif; font-size: 31px; font-weight: 600; line-height: 1.1">{{ rd.title }}</h1></div></div>
</sc-if>
<sc-if value="{{ rd.quiet }}" hint-placeholder-val="{{ false }}">
<div style="padding: 96px 22px 0"><div style="font-size: 10.5px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #BDBDBD">{{ rd.kicker }}</div><h1 style="margin: 8px 0 18px; font-family: Newsreader, Georgia, serif; font-size: 29px; font-weight: 600; line-height: 1.12">{{ rd.title }}</h1></div>
<div style="padding: 0 22px"><img src="{{ rd.hero.src }}" alt="{{ rd.hero.cap }}" style="{{ rd.quietHeroStyle }}"></div>
</sc-if>
<div style="padding: 10px 22px 0"><div style="font-size: 11px; line-height: 1.4; color: #9A9A9A">{{ rd.hero.cap }} <span style="text-transform: uppercase; letter-spacing: 0.05em">{{ rd.hero.credit }}</span></div>
<div style="margin-top: 16px; padding-bottom: 14px; border-bottom: 1px solid #2A2A2A; font-size: 12px; color: #BDBDBD">By {{ rd.byline }} · {{ rd.mins }} min read</div></div>
<div style="padding: 18px 0 40px">
<sc-for list="{{ rd.blocks }}" as="b" hint-placeholder-count="6">
<sc-if value="{{ b.isP }}" hint-placeholder-val="{{ true }}"><p style="margin: 0 22px 18px; font-family: Newsreader, Georgia, serif; font-size: 18px; line-height: 1.55; color: #E8E6E1">{{ b.text }}</p></sc-if>
<sc-if value="{{ b.isSticky }}" hint-placeholder-val="{{ false }}">
<div style="position: relative; margin: 26px 0">
<div style="position: sticky; top: 0; height: 844px; overflow: hidden"><img src="{{ b.img.src }}" alt="{{ b.img.cap }}" style="{{ b.imgStyle }}"></div>
<div style="position: relative; margin-top: -380px; padding: 0 18px 120px; display: flex; flex-direction: column; gap: 300px">
<sc-for list="{{ b.paras }}" as="t" hint-placeholder-count="2"><p style="margin: 0; padding: 16px 18px; border-radius: 12px; background: rgba(13,13,13,0.84); font-family: Newsreader, Georgia, serif; font-size: 18px; line-height: 1.55; color: #E8E6E1">{{ t }}</p></sc-for>
<div style="padding: 10px 12px; border-radius: 10px; background: rgba(250,250,248,0.94); font-size: 11px; line-height: 1.4; color: #2A2A2A">{{ b.img.cap }} <span style="font-size: 9.5px; font-weight: 600; letter-spacing: 0.05em; text-transform: uppercase; color: #7A7A7A">{{ b.img.credit }}</span></div>
</div></div>
</sc-if>
<sc-if value="{{ b.isInline }}" hint-placeholder-val="{{ false }}">
<div style="margin: 8px 22px 22px"><img src="{{ b.img.src }}" alt="{{ b.img.cap }}" style="display: block; width: 100%; height: auto"><div style="margin-top: 8px; font-size: 11px; line-height: 1.4; color: #9A9A9A">{{ b.img.cap }} <span style="text-transform: uppercase; letter-spacing: 0.05em">{{ b.img.credit }}</span></div></div>
</sc-if>
</sc-for>
<div style="margin: 24px 22px 0; display: flex; gap: 8px">
<button type="button" onClick="{{ rd.save }}" style="flex: 1; height: 48px; border-radius: 10px; border: 1px solid #3A3A3A; background: transparent; color: #FFFFFF; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600">{{ rd.saveLabel }}</button>
<button type="button" onClick="{{ rd.nextStory }}" style="flex: 1; height: 48px; border-radius: 10px; border: none; background: #FAFAF8; color: #141414; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600">Next story</button>
</div>
<div style="margin: 18px 22px 0; font-size: 11px; color: #7A7A7A">Laid out automatically from the story as published on adn.com.</div>
</div>
</div>
<button type="button" onClick="{{ closeStory }}" aria-label="Close story" style="position: absolute; left: 14px; top: 18px; width: 44px; height: 44px; border-radius: 22px; border: none; background: rgba(0,0,0,0.5); color: #FFFFFF; display: flex; align-items: center; justify-content: center; padding: 0">__CLOSE__</button>
</sc-if>

<div style="{{ blackStyle }}"></div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='__PROPS__'>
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

</script>
</body>
</html>
'''
def props(tr,pos,dek,prog):
    return json.dumps({"transition":{"editor":"enum","options":["fade","opposite"],"default":tr,"section":"Motion"},
      "cardPosition":{"editor":"enum","options":["center","low"],"default":pos,"section":"Layout"},
      "showDek":{"editor":"boolean","default":dek,"section":"Layout"},
      "progressBar":{"editor":"boolean","default":prog,"section":"Layout"},
      "$preview":{"width":390,"height":844}})
V=[('Edition.dc.html','Edition: crossfade','fade','center',True,False),
   ('WipeOpposite.dc.html','Edition: wipe from the opposite side','opposite','center',True,False),
   ('PhotoForward.dc.html','Edition: photo-forward, low cards','fade','low',False,False),
   ('Progress.dc.html','Edition: with an edition progress bar','opposite','center',True,True)]
for fn,title,tr,pos,dek,prog in V:
    h=TEMPLATE.replace('__TITLE__',title).replace('__DATA__',DATA).replace('__PROPS__',props(tr,pos,dek,prog))
    h=h.replace("this.opt('transition', 'fade')","this.opt('transition', '%s')"%tr).replace("this.opt('cardPosition', 'center')","this.opt('cardPosition', '%s')"%pos).replace("this.opt('showDek', true)","this.opt('showDek', %s)"%('true' if dek else 'false')).replace("this.opt('progressBar', false)","this.opt('progressBar', %s)"%('true' if prog else 'false'))
    h=h.replace('__BOOKSM__',SVG(BOOK,12,'#FFFFFF')).replace('__BOOK__',SVG(BOOK,16)).replace('__ARROW__',SVG(ARROW,16)).replace('__LEFT__',SVG(LEFT,20)).replace('__RIGHT__',SVG(RIGHT,20)).replace('__CLOSE__',SVG(CLOSE,20))
    open('canvas3/project/'+fn,'w').write(h)
print('ok', len(h))
