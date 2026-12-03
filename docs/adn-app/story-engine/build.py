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
<sc-if value="{{ showDecision }}" hint-placeholder-val="{{ true }}">
<div style="position: absolute; left: 20px; right: 20px; top: 92px; display: flex"><div style="padding: 6px 10px; border-radius: 8px; background: rgba(0,0,0,0.55); border: 1px solid rgba(255,255,255,0.22); font-size: 10.5px; line-height: 1.35; color: #F2F2F2"><span style="font-weight: 700; letter-spacing: 0.06em; color: #FFD27A">AUTO</span> {{ decision }}</div></div>
</sc-if>

<sc-for list="{{ cards }}" as="c" hint-placeholder-count="3">
<div style="{{ c.style }}">
<sc-if value="{{ c.isStory }}" hint-placeholder-val="{{ true }}">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="font-size: 10px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">{{ c.kicker }}</span><sc-if value="{{ c.carried }}" hint-placeholder-val="{{ false }}"><span style="font-size: 9px; font-weight: 700; letter-spacing: 0.06em; text-transform: uppercase; color: #8A5A00; border: 1px solid #C9A04A; border-radius: 4px; padding: 2px 5px">Saved this morning</span></sc-if></div>
<div style="margin-top: 10px; font-family: Newsreader, Georgia, serif; font-size: 21px; font-weight: 600; line-height: 1.16; color: #141414">{{ c.title }}</div>
<div style="margin-top: 8px; font-size: 12.5px; line-height: 1.42; color: #4A4A4A; display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden">{{ c.dek }}</div>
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
<div style="margin-top: 12px; padding-top: 10px; border-top: 1px solid #E3E3E0; font-size: 11px; color: #6B6B6B">Next edition at noon</div>
<button type="button" onClick="{{ restart }}" style="margin-top: 12px; width: 100%; height: 44px; border-radius: 10px; border: none; background: #141414; color: #FFFFFF; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600">Back to the first story</button>
</sc-if>
</div>
</sc-for>

<button type="button" onClick="{{ prev }}" aria-label="Previous story" style="position: absolute; left: 6px; top: 404px; width: 44px; height: 44px; border-radius: 22px; border: none; background: rgba(0,0,0,0.28); color: #FFFFFF; display: flex; align-items: center; justify-content: center; padding: 0; opacity: {{ prevOpacity }}">__LEFT__</button>
<button type="button" onClick="{{ next }}" aria-label="Next story" style="position: absolute; right: 6px; top: 404px; width: 44px; height: 44px; border-radius: 22px; border: none; background: rgba(0,0,0,0.28); color: #FFFFFF; display: flex; align-items: center; justify-content: center; padding: 0; opacity: {{ nextOpacity }}">__RIGHT__</button>

<sc-if value="{{ showCaption }}" hint-placeholder-val="{{ true }}">
<div style="{{ capStyle }}">
<div style="font-size: 11px; line-height: 1.4; color: #2A2A2A; display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden">{{ cap.cap }}</div>
<div style="margin-top: 5px; display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="font-size: 9.5px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: #7A7A7A">{{ cap.credit }}</span><span style="display: flex; gap: 4px"><sc-for list="{{ dots }}" as="d" hint-placeholder-count="3"><span style="{{ d.style }}"></span></sc-for></span></div>
</div>
</sc-if>

<sc-if value="{{ toast }}" hint-placeholder-val="{{ false }}">
<div style="position: absolute; left: 50%; bottom: 128px; transform: translateX(-50%); padding: 10px 14px; border-radius: 10px; background: rgba(20,20,20,0.92); color: #FFFFFF; font-size: 12.5px; font-weight: 500; white-space: nowrap">{{ toast }}</div>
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
var W = 390, SPACING = 262, CARD_W = 252, DUR = 460;
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
class Component extends DCLogic {
  constructor(props) {
    super(props);
    var saved = {};
    EDITION.forEach(function (s) { if (s.carried) saved[s.id] = true; });
    this.state = { idx: 0, to: null, p: 0, dx: 0, dragging: false, photo: 0, phase: 0, saved: saved, passed: {}, toast: '', reading: null, black: 0 };
    this.startX = null;
  }
  componentDidMount() {
    var self = this;
    this.kick = setTimeout(function () { self.setState({ phase: 1 }); }, 60);
    this.motionTimer = setInterval(function () { self.setState({ phase: self.state.phase ? 0 : 1 }); }, this.speed() * 1000);
    this.rotTimer = setInterval(function () { self.rotate(); }, 6000);
  }
  componentWillUnmount() { clearTimeout(this.kick); clearInterval(this.motionTimer); clearInterval(this.rotTimer); clearTimeout(this.toastT); }
  opt(name, def) { var v = this.props[name]; return v === undefined || v === null ? def : v; }
  speed() { return 18; }
  rotate() {
    var st = this.state, s = EDITION[st.idx];
    if (!s || !this.opt('cyclePhotos', false) || s.tone === 'quiet' || s.imgs.length < 2 || st.to !== null || st.dragging || st.reading !== null) return;
    this.setState({ photo: (st.photo + 1) % s.imgs.length });
  }
  n() { return EDITION.length; }
  commit(to) {
    var self = this, dir = to > this.state.idx ? 1 : -1;
    var passed = Object.assign({}, this.state.passed);
    if (dir > 0 && EDITION[this.state.idx]) passed[EDITION[this.state.idx].id] = true;
    this.setState({ dragging: false, to: to, p: 1, dx: -dir * W, passed: passed });
    clearTimeout(this.commitT);
    this.commitT = setTimeout(function () { self.setState({ idx: to, to: null, p: 0, dx: 0, photo: 0 }); }, DUR);
  }
  go(dir) {
    var to = this.state.idx + dir, self = this;
    if (to < 0 || to > this.n() || this.state.to !== null) return;
    this.setState({ to: to, p: 0, dx: 0, dragging: true });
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
      if (thenNext) { st.idx = Math.min(self.state.idx + 1, self.n()); st.photo = 0; }
      self.setState(st);
      setTimeout(function () { self.setState({ black: 0 }); }, 80);
    }, DUR);
  }
  imgStyle(im, mode, quiet, phase, layer) {
    var base = 'position: absolute; top: 0; height: 100%; ';
    var dispW = 844 * im.ar;
    if (quiet || mode === 'still') return base + 'left: 0; width: 100%; object-fit: cover; object-position: ' + im.fx + '% ' + im.fy + '%;';
    var dur = this.speed();
    if (mode === 'pan' && dispW > W + 20) {
      var start = clamp(W / 2 - (im.fx / 100) * dispW, W - dispW, 0);
      var end = (start > (W - dispW) / 2) ? (W - dispW) : 0;
      var x = phase ? end : start;
      return base + 'left: 0; width: ' + dispW.toFixed(0) + 'px; max-width: none; transform: translateX(' + x.toFixed(0) + 'px); transition: transform ' + (dur * 1.6) + 's linear;';
    }
    var sc = phase ? 1.14 : 1.0;
    return base + 'left: 0; width: 100%; object-fit: cover; object-position: ' + im.fx + '% ' + im.fy + '%; transform-origin: ' + im.fx + '% ' + im.fy + '%; transform: scale(' + sc + '); transition: transform ' + dur + 's ease-in-out;';
  }
  layerStyles(tr, p, dir, dragging) {
    var t = dragging ? 'none' : 'opacity ' + DUR + 'ms ease, clip-path ' + DUR + 'ms ease, transform ' + DUR + 'ms ease';
    var base = 'position: absolute; inset: 0; overflow: hidden; transition: ' + t + ';';
    var cur = base, inc = base, r = ((1 - p) * 100).toFixed(2) + '%';
    if (tr === 'fade') { inc += 'opacity: ' + p.toFixed(3) + ';'; }
    else if (tr === 'wipe') { inc += 'clip-path: ' + (dir > 0 ? 'inset(0 0 0 ' + r + ')' : 'inset(0 ' + r + ' 0 0)') + ';'; }
    else if (tr === 'opposite') { inc += 'clip-path: ' + (dir > 0 ? 'inset(0 ' + r + ' 0 0)' : 'inset(0 0 0 ' + r + ')') + ';'; }
    else if (tr === 'top') { inc += 'clip-path: inset(0 0 ' + r + ' 0);'; }
    else if (tr === 'slide') { cur += 'transform: translateX(' + (-dir * p * W).toFixed(1) + 'px);'; inc += 'transform: translateX(' + (dir * (1 - p) * W).toFixed(1) + 'px);'; }
    return { cur: cur, inc: inc };
  }
  renderVals() {
    var self = this, st = this.state, N = this.n();
    var tr = this.opt('transition', 'fade'), mode = this.opt('motion', 'zoom');
    var cur = EDITION[st.idx], dir = st.to === null ? 1 : (st.to > st.idx ? 1 : -1);
    var quiet = cur ? cur.tone === 'quiet' : true;
    var phase = st.phase;
    var curImgs = [];
    if (cur) cur.imgs.forEach(function (im, i) {
      var vis = (quiet ? i === 0 : i === st.photo % cur.imgs.length);
      curImgs.push({ src: im.src, cap: im.cap, style: self.imgStyle(im, mode, quiet, phase) + ' opacity: ' + (vis ? 1 : 0) + '; transition-property: opacity, transform; transition-duration: 1.4s, ' + (mode === 'pan' ? (self.speed() * 1.6) : self.speed()) + 's;' });
    });
    var L = this.layerStyles(tr, st.p, dir, st.dragging);
    var inS = st.to !== null ? EDITION[st.to] : null;
    var inImg = inS ? { src: inS.imgs[0].src, style: this.imgStyle(inS.imgs[0], mode, inS.tone === 'quiet', 0) } : { src: '', style: '' };
    var curLayer = L.cur + (cur ? '' : ' background: #0B0B0B;');
    var inLayer = L.inc + ' background: #0B0B0B;';
    // cards
    var off = st.dx * SPACING / W, cards = [];
    for (var i = Math.max(0, st.idx - 2); i <= Math.min(N, st.idx + 2); i++) {
      var rel = (i - st.idx) + off / SPACING, t = Math.min(Math.abs(rel), 1.2);
      var x = W / 2 - CARD_W / 2 + (i - st.idx) * SPACING + off;
      var scale = 1 - 0.1 * Math.min(t, 1), op = 1 - 0.5 * Math.min(t, 1);
      var anim = st.dragging ? 'none' : 'transform ' + DUR + 'ms ease, opacity ' + DUR + 'ms ease';
      var style = 'position: absolute; left: 0; top: 262px; width: ' + CARD_W + 'px; box-sizing: border-box; padding: 18px 18px 16px; border-radius: 4px; background: #FAFAF8; color: #141414; box-shadow: 0 18px 50px rgba(0,0,0,0.35); transform: translateX(' + x.toFixed(1) + 'px) scale(' + scale.toFixed(3) + '); opacity: ' + op.toFixed(3) + '; transition: ' + anim + '; pointer-events: ' + (i === st.idx && st.to === null ? 'auto' : 'none') + ';';
      if (i < N) {
        var s = EDITION[i];
        cards.push((function (s, i) { return { style: style, isStory: true, isEnd: false, kicker: s.kicker, title: s.title, dek: s.dek, carried: !!s.carried,
          meta: s.mins + ' min read · ' + s.nphotos + (s.nphotos === 1 ? ' photo' : ' photos'),
          saveLabel: st.saved[s.id] ? 'Saved' : 'Later', save: function () { self.toggleSave(s.id); }, read: function () { self.openStory(i); } }; })(s, i));
      } else {
        cards.push({ style: style, isStory: false, isEnd: true });
      }
    }
    var nSaved = Object.keys(st.saved).length;
    var endText = nSaved ? ('Your ' + nSaved + ' saved ' + (nSaved === 1 ? 'story' : 'stories') + ' will lead the noon edition, along with anything new.') : 'New stories arrive in the noon edition.';
    var capIm = cur ? cur.imgs[quiet ? 0 : st.photo % cur.imgs.length] : null;
    var dots = [];
    if (cur && !quiet && cur.imgs.length > 1) cur.imgs.forEach(function (im, i) { dots.push({ style: 'width: 6px; height: 6px; border-radius: 3px; background: ' + (i === st.photo % cur.imgs.length ? '#1A1A1A' : '#C9C9C5') + ';' }); });
    var capStyle = 'position: absolute; left: 50%; bottom: 26px; width: 300px; margin-left: -150px; box-sizing: border-box; padding: 9px 12px; border-radius: 4px; background: rgba(250,250,248,0.94); box-shadow: 0 8px 24px rgba(0,0,0,0.25); transition: opacity 300ms ease; opacity: ' + (st.to === null ? 1 : 0) + ';';
    var decision = '';
    if (cur) {
      var motionWord = quiet ? '' : (mode === 'zoom' ? ' Slow zoom.' : mode === 'pan' ? ' Slow pan across the photo.' : ' Still photo.');
      var rot = (!quiet && this.opt('cyclePhotos', false) && cur.imgs.length > 1) ? ' Rotating through its ' + cur.imgs.length + ' photos.' : '';
      decision = 'Photo ' + cur.imgs[0].frame + '. ' + cur.toneNote + motionWord + rot;
    }
    // reading view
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
        self.setState({ dragging: true, dx: dx, to: to, p: clamp(Math.abs(dx) / W, 0, 1) });
      },
      up: function () {
        if (self.startX === null) return;
        self.startX = null;
        if (!self.moved) return;
        var s2 = self.state;
        if (s2.to !== null && s2.p > 0.2) { self.commit(s2.to); }
        else { self.setState({ dragging: false, dx: 0, p: 0 }); setTimeout(function () { if (!self.state.dragging && self.state.p === 0) self.setState({ to: null }); }, DUR); }
      },
      stop: function (e) { e.stopPropagation(); },
      curLayerStyle: curLayer, curImgs: curImgs,
      hasIncoming: st.to !== null, inLayerStyle: inLayer, inIsStory: !!inS, inImg: inImg,
      counter: st.idx < N ? (st.idx + 1) + ' of ' + N : 'Done', savedLabel: nSaved + ' saved',
      showDecision: this.opt('showDecisions', true) && !!cur && st.reading === null, decision: decision,
      cards: cards, endText: endText, restart: function () { self.setState({ idx: 0, photo: 0 }); },
      prev: function () { self.go(-1); }, next: function () { self.go(1); },
      prevOpacity: st.idx > 0 ? 1 : 0.25, nextOpacity: st.idx < N ? 1 : 0.25,
      showCaption: !!capIm && st.reading === null, cap: capIm || { cap: '', credit: '' }, dots: dots, capStyle: capStyle,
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
def props(tr,motion,cyc):
    return json.dumps({"transition":{"editor":"enum","options":["fade","wipe","opposite","top","slide"],"default":tr,"section":"Motion"},
      "motion":{"editor":"enum","options":["still","zoom","pan"],"default":motion,"section":"Motion"},
      "cyclePhotos":{"editor":"boolean","default":cyc,"section":"Motion"},
      "showDecisions":{"editor":"boolean","default":True,"section":"Mockup"},
      "$preview":{"width":390,"height":844}})
V=[('Edition.dc.html','Edition: crossfade, slow zoom','fade','zoom',False),
   ('WipeFinger.dc.html','Edition: wipe with your finger','wipe','zoom',True),
   ('WipeTop.dc.html','Edition: wipe from the top','top','still',False),
   ('WipeOpposite.dc.html','Edition: wipe from the opposite side','opposite','pan',False),
   ('Slide.dc.html','Edition: slide, rotating photos','slide','pan',True)]
for fn,title,tr,mo,cy in V:
    h=TEMPLATE.replace('__TITLE__',title).replace('__DATA__',DATA).replace('__PROPS__',props(tr,mo,cy))
    # bake defaults into opt() fallbacks so the file behaves right even without props
    h=h.replace("this.opt('transition', 'fade')","this.opt('transition', '%s')"%tr).replace("this.opt('motion', 'zoom')","this.opt('motion', '%s')"%mo).replace("this.opt('cyclePhotos', false)","this.opt('cyclePhotos', %s)"%('true' if cy else 'false'))
    h=h.replace('__BOOKSM__',SVG(BOOK,12,'#FFFFFF')).replace('__BOOK__',SVG(BOOK,16)).replace('__ARROW__',SVG(ARROW,16)).replace('__LEFT__',SVG(LEFT,20)).replace('__RIGHT__',SVG(RIGHT,20)).replace('__CLOSE__',SVG(CLOSE,20))
    open('canvas3/project/'+fn,'w').write(h)
print('ok', len(h))
