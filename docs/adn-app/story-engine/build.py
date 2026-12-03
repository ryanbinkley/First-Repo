# Builds the edition + story-mode screens from pipe/editions.json and edition-logic.js. Round 26: the final design
# is the plain cards (FINAL); the other boards are earlier options, built only with --all.
import json, os, re
E = json.load(open('pipe/editions.json'))
DATA = json.dumps(E, ensure_ascii=False).replace('</', '<\\/').replace("'", "\\u0027")
LOGIC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'edition-logic.js')).read()
IDS = [s['id'] for e in E[:2] for s in e]
SVG = lambda d, s=18, c='currentColor', f='none': f'<svg width="{s}" height="{s}" viewBox="0 0 24 24" aria-hidden="true" style="display: block; flex-shrink: 0"><path d="{d}" fill="{f}" stroke="{c}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"></path></svg>'
BOOK = 'M6 3h12v18l-6-4-6 4z'; ARROW = 'M5 12h14M13 6l6 6-6 6'; CLOSE = 'M6 6l12 12M18 6L6 18'; BACK = 'M19 12H5M11 6l-6 6 6 6'
# A paperclip: the Clippings Edition (round 23).
CLIPI = 'M21.4 11.1l-9.2 9.2a6 6 0 0 1-8.5-8.5l9.2-9.2a4 4 0 0 1 5.7 5.7l-9.2 9.2a2 2 0 0 1-2.8-2.8l8.5-8.5'
# The badges on a saved or clipped story's card (tap one to take the story off that list).
BADGE = 'width: 22px; height: 22px; margin: -4px 0; padding: 0; border: none; border-radius: 11px; display: flex; align-items: center; justify-content: center; color: #FFFFFF; cursor: pointer;'

def V(x):
    return '{{ ' + x + ' }}'

# Four tiles of a folded sheet; each shows its quarter of `content`.
def folded(prefix, content):
    def col(side, lst):
        return ('<div style="' + V(prefix + '.' + side) + '"><sc-for list="' + V(prefix + '.' + lst) + '" as="tl" hint-placeholder-count="2">'
                '<div style="' + V('tl.style') + '"><div style="' + V('tl.front') + '"><div style="' + V('tl.inner') + '">' + content + '</div>'
                '<div style="' + V('tl.shade') + '"></div></div><div style="' + V('tl.back') + '"><div style="' + V('tl.backShade') + '"></div></div></div></sc-for></div>')
    return '<div style="' + V(prefix + '.box') + '"><div style="' + V(prefix + '.shadow') + '"></div>' + col('left', 'lt') + col('right', 'rt') + '</div>'

# ---- Edition card (front of each tile) ----
CARD = '''<sc-if value="{{ c.isStory }}" hint-placeholder-val="{{ true }}">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="font-size: 10px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">{{ c.kicker }}</span><span style="display: flex; gap: 4px; flex-shrink: 0"><sc-if value="{{ c.isSaved }}" hint-placeholder-val="{{ false }}"><button type="button" onClick="{{ c.unsave }}" aria-label="Saved. Tap to take it out of your Saved Edition" title="Saved. Tap to take it out of your Saved Edition" style="__BADGE__ background: #C9A04A">__BMW__</button></sc-if><sc-if value="{{ c.isClipped }}" hint-placeholder-val="{{ false }}"><button type="button" onClick="{{ c.unclip }}" aria-label="Clipped. Tap to take it out of your Clippings Edition" title="Clipped. Tap to take it out of your Clippings Edition" style="__BADGE__ background: #1D5A96">__CLIPW__</button></sc-if></span></div>
<div style="margin-top: 10px; font-family: Newsreader, Georgia, serif; font-size: 21px; font-weight: 600; line-height: 1.16; color: #141414; display: -webkit-box; -webkit-line-clamp: 4; -webkit-box-orient: vertical; overflow: hidden">{{ c.title }}</div>
<sc-if value="{{ c.showDek }}" hint-placeholder-val="{{ true }}"><div style="margin-top: 8px; font-size: 12px; line-height: 1.4; color: #555555; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden">{{ c.dek }}</div></sc-if>
<div style="flex: 1"></div>
<div style="margin-top: 12px; padding-top: 10px; border-top: 1px solid #E3E3E0; font-size: 11px; color: #6B6B6B">{{ c.meta }}</div>
<div style="margin-top: 12px; display: flex; gap: 8px">
<button type="button" onClick="{{ c.save }}" aria-label="Save for later" style="{{ c.saveBtn }}"><sc-if value="{{ c.isSaved }}" hint-placeholder-val="{{ false }}">__BOOKF__</sc-if><sc-if value="{{ c.notSaved }}" hint-placeholder-val="{{ true }}">__BOOK__</sc-if>{{ c.saveLabel }}</button>
<button type="button" onClick="{{ c.clip }}" aria-label="{{ c.clipLabel }}" title="{{ c.clipLabel }}" style="{{ c.clipBtn }}">__CLIP__</button>
<button type="button" onClick="{{ c.read }}" style="flex: 1; height: 44px; border-radius: 10px; border: none; background: #141414; color: #FFFFFF; font-family: Inter, sans-serif; font-size: 13px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 6px">Read__ARROW__</button>
</div>
</sc-if>
<sc-if value="{{ c.isEnd }}" hint-placeholder-val="{{ false }}">
__ENDCARD__
</sc-if>'''

# The end-of-edition card's content: on the edition (end.*) and at the end of the story column (round 16).
ENDCARD = '''<div style="font-size: 10px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">{{ end.kicker }}</div>
<div style="margin-top: 10px; font-family: Newsreader, Georgia, serif; font-size: 23px; font-weight: 600; line-height: 1.15; color: #141414">{{ end.title }}</div>
<div style="margin-top: 10px; font-size: 13px; line-height: 1.45; color: #4A4A4A">{{ end.text }}</div>
<div style="flex: 1"></div>
<button type="button" onClick="{{ end.doPrimary }}" style="margin-top: 12px; width: 100%; min-height: 52px; padding: 7px 10px; border-radius: 10px; border: none; background: #141414; color: #FFFFFF; font-family: Inter, sans-serif; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px"><span style="font-size: 13px; font-weight: 600">{{ end.primary }}</span><sc-if value="{{ end.hasSub }}" hint-placeholder-val="{{ true }}"><span style="font-size: 11px; font-weight: 500; color: rgba(255,255,255,0.7)">{{ end.primarySub }}</span></sc-if></button>
<button type="button" onClick="{{ end.doSecondary }}" style="margin-top: 6px; width: 100%; height: 40px; border-radius: 10px; border: 1px solid #D5D5D1; background: #FFFFFF; color: #1A1A1A; font-family: Inter, sans-serif; font-size: 12.5px; font-weight: 600">{{ end.secondary }}</button>
'''
def endcard(p):
    return ENDCARD.replace('{{ end.', '{{ ' + p + '.')
CARD = CARD.replace('__ENDCARD__', endcard('end'))

def edcol(side, lst):
    return ('<div style="{{ c.F.' + side + ' }}">\n<sc-for list="{{ c.F.' + lst + ' }}" as="tl" hint-placeholder-count="2">\n<div style="{{ tl.style }}">\n'
            '<div style="{{ tl.front }}"><div style="{{ tl.inner }}">\n' + CARD + '\n</div><div style="{{ tl.shade }}"></div></div>\n'
            '<div style="{{ tl.back }}"><div style="{{ tl.backShade }}"></div></div>\n</div>\n</sc-for>\n</div>')

# ---- Story mode pieces ----
RUNS = ('<sc-for list="{{ p.runs }}" as="r" hint-placeholder-count="2"><sc-if value="{{ r.link }}" hint-placeholder-val="{{ false }}">'
        '<a href="{{ r.href }}" target="_blank" rel="noopener" draggable="false" style="{{ r.style }}">{{ r.t }}</a></sc-if>'
        '<sc-if value="{{ r.plain }}" hint-placeholder-val="{{ true }}"><span style="{{ r.style }}">{{ r.t }}</span></sc-if></sc-for>')
# The author card: who wrote the story, with their headshot and bio (staff) or their news organization (wire).
AUTHOR = ('<div style="font-size: 10.5px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">{{ b.au.label }}</div>'
  '<sc-for list="{{ b.au.people }}" as="pp" hint-placeholder-count="1"><div style="{{ pp.row }}">'
  '<div style="display: flex; align-items: center; gap: 12px">'
  '<sc-if value="{{ pp.hasImg }}" hint-placeholder-val="{{ true }}"><img src="{{ pp.img }}" alt="" draggable="false" style="width: 52px; height: 52px; border-radius: 26px; object-fit: cover; flex-shrink: 0; background: #E3E3E0"></sc-if>'
  '<div><div style="font-family: Newsreader, Georgia, serif; font-size: 20px; font-weight: 600; line-height: 1.15; color: #141414">{{ pp.name }}</div>'
  '<sc-if value="{{ pp.hasOrg }}" hint-placeholder-val="{{ false }}"><div style="margin-top: 3px; font-size: 12px; color: #6B6B6B">{{ pp.org }}</div></sc-if></div></div>'
  '<sc-if value="{{ pp.hasBio }}" hint-placeholder-val="{{ true }}"><p style="margin: 10px 0 0; font-size: 14px; line-height: 1.5; color: #3A3A3A">{{ pp.bio }}</p></sc-if>'
  '<sc-if value="{{ pp.hasPage }}" hint-placeholder-val="{{ true }}"><a href="{{ pp.page }}" target="_blank" rel="noopener" draggable="false" style="display: inline-block; margin-top: 10px; font-size: 12.5px; font-weight: 600; color: #1D5A96; text-decoration: none">{{ pp.more }} →</a></sc-if>'
  '</div></sc-for>')
def storycard(hp, bp):
    return ('<sc-if value="{{ BP.head }}" hint-placeholder-val="{{ true }}">'
  '<div style="font-size: 10.5px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">{{ HP.kicker }}</div>'
  '<h1 style="margin: 10px 0 0; font-family: Newsreader, Georgia, serif; font-size: 30px; font-weight: 600; line-height: 1.1; color: #141414">{{ HP.title }}</h1>'
  '<sc-if value="{{ HP.hasDek }}" hint-placeholder-val="{{ true }}"><p style="margin: 12px 0 0; font-family: Newsreader, Georgia, serif; font-size: 17px; font-style: italic; line-height: 1.4; color: #4A4A4A">{{ HP.dek }}</p></sc-if>'
  '<div style="margin: 16px 0 20px; padding: 10px 0; border-top: 1px solid #E3E3E0; border-bottom: 1px solid #E3E3E0; display: flex; align-items: center; justify-content: space-between; gap: 10px">'
  '<div style="font-size: 12px; line-height: 1.4; color: #3A3A3A">{{ HP.byline }}<br><span style="color: #8A8A8A">{{ HP.meta }}</span></div>'
  '<div style="display: flex; gap: 6px; flex-shrink: 0"><button type="button" onClick="{{ HP.save }}" style="{{ HP.saveBtn }}"><sc-if value="{{ HP.isSaved }}" hint-placeholder-val="{{ false }}">__BOOKSF__</sc-if><sc-if value="{{ HP.notSaved }}" hint-placeholder-val="{{ true }}">__BOOKS__</sc-if>{{ HP.saveLabel }}</button>'
  '<button type="button" onClick="{{ HP.clip }}" aria-label="{{ HP.clipLabel }}" title="{{ HP.clipLabel }}" style="{{ HP.clipBtn }}">__CLIPS__</button></div>'
  '</div></sc-if>'
  '<sc-for list="{{ BP.paras }}" as="p" hint-placeholder-count="3"><p style="{{ p.style }}">' + RUNS + '</p></sc-for>'
  '<sc-if value="{{ BP.author }}" hint-placeholder-val="{{ false }}">' + AUTHOR + '</sc-if>').replace('{{ b.', '{{ BP.').replace('HP.', hp + '.').replace('BP.', bp + '.')
CAPTION = ('<sc-if value="{{ b.cap.hasText }}" hint-placeholder-val="{{ true }}"><div style="{{ b.cap.textStyle }}">{{ b.cap.text }}</div></sc-if>'
  '<div style="{{ b.cap.creditStyle }}">{{ b.cap.credit }}</div>')
RELATED = ('<div style="font-family: Newsreader, Georgia, serif; font-size: 25px; font-weight: 600; font-style: italic; line-height: 1.15; color: #141414">{{ cs.rel.head }}</div>'
  '<div style="margin: 5px 0 10px; font-size: 12px; line-height: 1.4; color: #8A8A8A">{{ cs.rel.sub }}</div>'
  '<sc-for list="{{ cs.rel.items }}" as="it" hint-placeholder-count="3"><div role="link" tabindex="0" onClick="{{ it.go }}" style="display: block; padding: 12px 0 14px; border-top: 1px solid #E3E3E0; color: #141414; cursor: pointer">'
  '<div style="font-family: Newsreader, Georgia, serif; font-size: 17px; font-weight: 600; line-height: 1.22">{{ it.title }}</div><div style="margin-top: 5px; font-size: 11px; color: #6B6B6B">{{ it.meta }}</div></div></sc-for>'
  '<div style="height: 6px"></div>')

STORY = '''<sc-if value="{{ sv.on }}" hint-placeholder-val="{{ false }}">
<div style="{{ sv.layer }}">
<div style="{{ sv.bg }}">
<sc-for list="{{ sv.bgs }}" as="bl" hint-placeholder-count="1">
<div style="{{ bl.wrap }}">
<sc-for list="{{ bl.photos }}" as="ph" hint-placeholder-count="1">
<div style="{{ ph.wrap }}">
<sc-if value="{{ ph.fill }}" hint-placeholder-val="{{ true }}"><img src="{{ ph.src }}" alt="" draggable="false" style="{{ ph.fillStyle }}"></sc-if>
<img src="{{ ph.src }}" alt="{{ ph.cap }}" draggable="false" style="{{ ph.style }}">
</div>
</sc-for>
</div>
</sc-for>
</div>
<sc-if value="{{ sv.inc.on }}" hint-placeholder-val="{{ false }}">
<div style="{{ sv.inc.photoWrap }}"><sc-if value="{{ sv.inc.fill }}" hint-placeholder-val="{{ true }}"><img src="{{ sv.inc.src }}" alt="" draggable="false" style="{{ sv.inc.fillStyle }}"></sc-if><img src="{{ sv.inc.src }}" alt="" draggable="false" style="{{ sv.inc.style }}"></div>
</sc-if>
<sc-if value="{{ sv.w.on }}" hint-placeholder-val="{{ false }}"><div style="{{ sv.w.win }}"><div style="{{ sv.w.winEd }}">__EDCOPY__</div><div style="{{ sv.w.winStory }}">__FIRSTCARD__</div></div></sc-if>
<div class="adn-scroll" ref="{{ sv.scrollRef }}" style="{{ sv.scroll }}" onScroll="{{ sv.onScroll }}">
<div style="{{ sv.content }}">
<sc-for list="{{ sv.chain }}" as="cs" hint-placeholder-count="1">
<div data-role="story" style="{{ cs.box }}">
<sc-if value="{{ cs.full }}" hint-placeholder-val="{{ true }}">
<sc-for list="{{ cs.cards }}" as="b" hint-placeholder-count="2">
<div data-role="seg" style="{{ b.wrap }}">
<div style="{{ b.flat }}">__STORYCARD__</div>
<sc-if value="{{ b.foldOn }}" hint-placeholder-val="{{ false }}">__FOLDCARD__</sc-if>
</div>
<sc-if value="{{ b.gap }}" hint-placeholder-val="{{ true }}">
<div data-role="gap" style="{{ b.gapStyle }}" onClick="{{ b.tapPhoto }}">
<div style="{{ b.gapA }}"></div>
<div style="{{ b.cap.wrap }}">
<div data-role="capbox" style="{{ b.cap.box }}">__CAPTION__</div>
<sc-if value="{{ b.cap.foldOn }}" hint-placeholder-val="{{ false }}">__FOLDCAP__</sc-if>
</div>
<div style="{{ b.gapB }}"></div>
</div>
</sc-if>
</sc-for>
<div style="{{ cs.endGap }}"></div>
<div data-role="endwrap" style="{{ cs.endwrap }}">
<div data-role="end" style="{{ cs.end.wrap }}">
<div style="{{ cs.end.flat }}">__RELATED__</div>
<sc-if value="{{ cs.end.foldOn }}" hint-placeholder-val="{{ false }}">__FOLDREL__</sc-if>
</div>
<div style="{{ cs.pause }}"></div>
</div>
<div style="{{ cs.after }}"></div>
</sc-if>
</div>
</sc-for>
</div>
</div>
<sc-for list="{{ sv.ecards }}" as="c" hint-placeholder-count="1">
<div style="{{ c.style }}">
<div style="{{ c.F.shadow }}"></div>
__SWLEFT__
__SWRIGHT__
</div>
</sc-for>
</div>
</sc-if>'''
# The edition card as it looks before the stretch: a still copy whose text fades as the story's fades in.
EDCOPY = ('<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="font-size: 10px; font-weight: 700; letter-spacing: 0.14em; text-transform: uppercase; color: #6B6B6B">{{ sv.ed.kicker }}</span><span style="display: flex; gap: 4px; flex-shrink: 0"><sc-if value="{{ sv.ed.isSaved }}" hint-placeholder-val="{{ false }}"><span style="__BADGE__ background: #C9A04A">__BMW__</span></sc-if><sc-if value="{{ sv.ed.isClipped }}" hint-placeholder-val="{{ false }}"><span style="__BADGE__ background: #1D5A96">__CLIPW__</span></sc-if></span></div>'
  '<div style="margin-top: 10px; font-family: Newsreader, Georgia, serif; font-size: 21px; font-weight: 600; line-height: 1.16; color: #141414; display: -webkit-box; -webkit-line-clamp: 4; -webkit-box-orient: vertical; overflow: hidden">{{ sv.ed.title }}</div>'
  '<sc-if value="{{ sv.ed.showDek }}" hint-placeholder-val="{{ true }}"><div style="margin-top: 8px; font-size: 12px; line-height: 1.4; color: #555555; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden">{{ sv.ed.dek }}</div></sc-if>'
  '<div style="flex: 1"></div><div style="margin-top: 12px; padding-top: 10px; border-top: 1px solid #E3E3E0; font-size: 11px; color: #6B6B6B">{{ sv.ed.meta }}</div>'
  '<div aria-hidden="true" style="margin-top: 12px; display: flex; gap: 8px"><div style="box-sizing: border-box; {{ sv.ed.saveBtn }}"><sc-if value="{{ sv.ed.isSaved }}" hint-placeholder-val="{{ false }}">__BOOKF__</sc-if><sc-if value="{{ sv.ed.notSaved }}" hint-placeholder-val="{{ true }}">__BOOK__</sc-if>{{ sv.ed.saveLabel }}</div>'
  '<div style="box-sizing: border-box; {{ sv.ed.clipBtn }}">__CLIP__</div>'
  '<div style="flex: 1; height: 44px; border-radius: 10px; background: #141414; color: #FFFFFF; font-size: 13px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 6px">Read__ARROW__</div></div>')
STORY = (STORY.replace('__EDCOPY__', EDCOPY.replace('{{ sv.ed.', '{{ sv.w.ed.')).replace('__FIRSTCARD__', storycard('sv.w', 'sv.w.first'))
         .replace('__STORYCARD__', storycard('cs', 'b')).replace('__FOLDCARD__', folded('b.F', storycard('cs', 'b')))
         .replace('__CAPTION__', CAPTION).replace('__FOLDCAP__', folded('b.cap.F', CAPTION))
         .replace('__RELATED__', RELATED).replace('__FOLDREL__', folded('cs.end.F', RELATED)))

TEMPLATE = '''<!doctype html>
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
.adn-scroll::-webkit-scrollbar{display:none}
</style>
</helmet>
<div style="{{ rootStyle }}" onPointerDown="{{ down }}" onWheel="{{ wheel }}" onPointerMove="{{ move }}" onPointerUp="{{ up }}" onPointerLeave="{{ up }}" onPointerCancel="{{ up }}">

<div style="{{ curLayerStyle }}">
<sc-for list="{{ curImgs }}" as="im" hint-placeholder-count="1">
<div style="{{ im.wrap }}">
<sc-if value="{{ im.fill }}" hint-placeholder-val="{{ true }}"><img src="{{ im.src }}" alt="" draggable="false" style="{{ im.fillStyle }}"></sc-if>
<img src="{{ im.src }}" alt="{{ im.cap }}" draggable="false" style="{{ im.style }}">
</div>
</sc-for>
</div>
<sc-if value="{{ hasIncoming }}" hint-placeholder-val="{{ false }}">
<div style="{{ inLayerStyle }}">
<sc-if value="{{ inIsStory }}" hint-placeholder-val="{{ true }}"><sc-if value="{{ inImg.fill }}" hint-placeholder-val="{{ true }}"><img src="{{ inImg.src }}" alt="" draggable="false" style="{{ inImg.fillStyle }}"></sc-if><img src="{{ inImg.src }}" alt="" draggable="false" style="{{ inImg.style }}"></sc-if>
</div>
</sc-if>

<div style="position: absolute; left: 0; right: 0; top: 0; height: 190px; background: linear-gradient(rgba(0,0,0,0.62), rgba(0,0,0,0)); pointer-events: none"></div>
<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 220px; background: linear-gradient(rgba(0,0,0,0), rgba(0,0,0,0.5)); pointer-events: none"></div>

<div style="{{ mastStyle }}">
<sc-if value="{{ mast.twoCol }}" hint-placeholder-val="{{ true }}">
<div>
<sc-if value="{{ mast.adn }}" hint-placeholder-val="{{ true }}"><div style="font-family: Newsreader, Georgia, serif; font-size: 24px; font-weight: 600; letter-spacing: 0.01em">Anchorage Daily News</div></sc-if>
<sc-if value="{{ mast.short }}" hint-placeholder-val="{{ false }}"><div style="display: flex; align-items: baseline; gap: 8px; white-space: nowrap; line-height: 1.12"><span style="font-family: Newsreader, Georgia, serif; font-size: 27px; font-weight: 600; letter-spacing: 0.03em">ADN</span><span style="font-family: Inter, sans-serif; font-size: 23px; font-weight: 400; letter-spacing: -0.01em">Editions</span></div></sc-if>
<div style="font-size: 12px; color: #E9E9E9; margin-top: 3px">{{ edLabel }}</div>
</div>
<div style="display: flex; flex-direction: column; align-items: flex-end; gap: 4px; padding-top: 4px"><div style="font-size: 12px; font-weight: 600">{{ counter }}</div><sc-for list="{{ links }}" as="lk" hint-placeholder-count="2"><button type="button" onClick="{{ lk.go }}" style="padding: 2px 0; border: none; background: none; color: #FFFFFF; font-family: Inter, sans-serif; font-size: 11.5px; font-weight: 600; display: flex; align-items: center; gap: 4px; cursor: pointer; text-shadow: 0 1px 6px rgba(0,0,0,0.5)"><sc-if value="{{ lk.back }}" hint-placeholder-val="{{ false }}">__BACKSM__</sc-if><sc-if value="{{ lk.bm }}" hint-placeholder-val="{{ true }}">__BOOKSM__</sc-if><sc-if value="{{ lk.clip }}" hint-placeholder-val="{{ false }}">__CLIPSM__</sc-if>{{ lk.label }}</button></sc-for></div>
</sc-if>
<sc-if value="{{ mast.long }}" hint-placeholder-val="{{ false }}">
<div style="flex: 1; min-width: 0">
<div style="display: flex; align-items: baseline; gap: 8px; white-space: nowrap"><span style="font-family: Newsreader, Georgia, serif; font-size: 23px; font-weight: 600; letter-spacing: 0.01em">Anchorage Daily News</span><span style="font-family: Inter, sans-serif; font-size: 19px; font-weight: 400; letter-spacing: -0.01em">Editions</span></div>
<div style="margin-top: 3px; display: flex; align-items: center; justify-content: space-between; gap: 8px; font-size: 12px; color: #E9E9E9"><span>{{ edLabel }}</span><span style="font-weight: 600; color: #FFFFFF">{{ counter }}</span></div>
<div style="margin-top: 4px; display: flex; justify-content: flex-end; gap: 12px"><sc-for list="{{ links }}" as="lk" hint-placeholder-count="2"><button type="button" onClick="{{ lk.go }}" style="padding: 2px 0; border: none; background: none; color: #FFFFFF; font-family: Inter, sans-serif; font-size: 11.5px; font-weight: 600; display: flex; align-items: center; gap: 4px; cursor: pointer; text-shadow: 0 1px 6px rgba(0,0,0,0.5)"><sc-if value="{{ lk.back }}" hint-placeholder-val="{{ false }}">__BACKSM__</sc-if><sc-if value="{{ lk.bm }}" hint-placeholder-val="{{ true }}">__BOOKSM__</sc-if><sc-if value="{{ lk.clip }}" hint-placeholder-val="{{ false }}">__CLIPSM__</sc-if>{{ lk.label }}</button></sc-for></div>
</div>
</sc-if>
</div>

<sc-if value="{{ showProgress }}" hint-placeholder-val="{{ true }}">
<div style="{{ progStyle }}" aria-hidden="true">
<sc-for list="{{ segs }}" as="g" hint-placeholder-count="8"><span style="{{ g.style }}"></span></sc-for>
</div>
</sc-if>

<div style="{{ cardsLayer }}">
<sc-for list="{{ cards }}" as="c" hint-placeholder-count="3">
<div style="{{ c.style }}" onClick="{{ c.tap }}">
<div style="{{ c.F.shadow }}"></div>
__EDLEFT__
__EDRIGHT__
</div>
</sc-for>
</div>

__STORY__

<sc-if value="{{ vw.on }}" hint-placeholder-val="{{ false }}">
<div data-role="viewer" style="{{ vw.layer }}" onPointerDown="{{ vw.down }}" onPointerMove="{{ vw.move }}" onPointerUp="{{ vw.up }}" onPointerCancel="{{ vw.up }}" onPointerLeave="{{ vw.up }}" onWheel="{{ vw.wheel }}">
<div style="{{ vw.bg }}"></div>
<img src="{{ vw.src }}" alt="{{ vw.alt }}" draggable="false" style="{{ vw.img }}">
<div style="{{ vw.band }}">
<sc-if value="{{ vw.hasCap }}" hint-placeholder-val="{{ true }}"><div style="font-family: Newsreader, Georgia, serif; font-style: italic; font-size: 15.5px; line-height: 22px; color: #FFFFFF">{{ vw.cap }}</div></sc-if>
<sc-if value="{{ vw.hasCredit }}" hint-placeholder-val="{{ true }}"><div style="margin-top: 6px; font-family: Inter, sans-serif; font-size: 11px; line-height: 14px; letter-spacing: 0.02em; color: rgba(255,255,255,0.6)">{{ vw.credit }}</div></sc-if>
</div>
<button type="button" onClick="{{ vw.close }}" aria-label="Close the photo" style="{{ vw.x }}">__CLOSEW__</button>
</div>
</sc-if>

<sc-if value="{{ toast }}" hint-placeholder-val="{{ false }}">
<div style="position: absolute; left: 50%; top: 104px; z-index: 8; transform: translateX(-50%); padding: 10px 14px; border-radius: 10px; background: rgba(20,20,20,0.92); color: #FFFFFF; font-size: 12.5px; font-weight: 500; white-space: nowrap">{{ toast }}</div>
</sc-if>

<div style="{{ blackStyle }}"></div>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='__PROPS__'>
__LOGIC__
</script>
</body>
</html>
'''
STORY = STORY.replace('__SWLEFT__', edcol('left', 'lt')).replace('__SWRIGHT__', edcol('right', 'rt'))
TEMPLATE = TEMPLATE.replace('__EDLEFT__', edcol('left', 'lt')).replace('__EDRIGHT__', edcol('right', 'rt')).replace('__STORY__', STORY)

def props(tr, fold, edge, story, refold, mast):
    return json.dumps({"transition": {"editor": "enum", "options": ["fade", "opposite"], "default": tr, "section": "Motion"},
      "fold": {"editor": "boolean", "default": fold, "section": "Cards"},
      "refold": {"editor": "boolean", "default": refold, "section": "Cards"},
      "blurEdge": {"editor": "enum", "options": ["top", "middle"], "default": edge, "section": "Photos"},
      "cardPosition": {"editor": "enum", "options": ["low", "center"], "default": "low", "section": "Layout"},
      "showDek": {"editor": "boolean", "default": True, "section": "Layout"},
      "progressBar": {"editor": "boolean", "default": True, "section": "Layout"},
      "openStory": {"editor": "enum", "options": ["none"] + IDS, "default": story, "section": "Start"},
      "startAt": {"editor": "enum", "options": ["first", "end"], "default": "first", "section": "Start"},
      "captionStyle": {"editor": "enum", "options": ["glass", "shaded", "mat", "italic"], "default": "glass", "section": "Story"},
      "masthead": {"editor": "enum", "options": ["current", "adn-editions", "full-editions"], "default": mast, "section": "Masthead"},
      "$preview": {"width": 390, "height": 844}})

# The final design (the owner, round 26): plain cards, on the edition and in a story.
FINAL = {'Edition.dc.html', 'StoryPlain.dc.html'}
VARIANTS = [('Edition.dc.html', 'Edition: plain cards', 'fade', False, 'top', 'none', True, 'current'),
            ('FoldedMid.dc.html', 'Edition: folded notes', 'fade', True, 'middle', 'none', True, 'current'),
            ('UnfoldEdition.dc.html', 'Edition: folded notes that stay open', 'fade', True, 'middle', 'none', False, 'current'),
            ('StoryPlain.dc.html', 'Story mode: plain cards', 'fade', False, 'top', 'iditarod-names', True, 'current'),
            ('StoryFolded.dc.html', 'Story mode: folded notes', 'fade', True, 'middle', 'iditarod-names', True, 'current'),
            ('UnfoldStory.dc.html', 'Story mode: folded notes that stay open', 'fade', True, 'middle', 'iditarod-names', False, 'current'),
            ('MastShort.dc.html', 'Masthead: ADN Editions', 'fade', False, 'top', 'none', True, 'adn-editions'),
            ('MastLong.dc.html', 'Masthead: Anchorage Daily News + Editions', 'fade', False, 'top', 'none', True, 'full-editions')]
if __name__ == '__main__':
    import sys
    args = [a for a in sys.argv[1:] if a != '--all']
    out = args[0] if args else 'canvas10/project/'
    for fn, title, tr, fold, edge, story, refold, mast in VARIANTS:
        if fn not in FINAL and '--all' not in sys.argv: continue
        js = LOGIC.replace('__DATA__', DATA)
        js = (js.replace("this.opt('transition', 'fade')", "this.opt('transition', '%s')" % tr)
                .replace("this.opt('fold', false)", "this.opt('fold', %s)" % ('true' if fold else 'false'))
                .replace("this.opt('blurEdge', 'top')", "this.opt('blurEdge', '%s')" % edge)
                .replace("this.opt('openStory', 'none')", "this.opt('openStory', '%s')" % story)
                .replace("this.opt('refold', true)", "this.opt('refold', %s)" % ('true' if refold else 'false'))
                .replace("this.opt('masthead', 'current')", "this.opt('masthead', '%s')" % mast))
        h = TEMPLATE.replace('__TITLE__', title).replace('__PROPS__', props(tr, fold, edge, story, refold, mast)).replace('__LOGIC__', js)
        h = (h.replace('__BADGE__', BADGE).replace('__BMW__', SVG(BOOK, 12, '#FFFFFF', '#FFFFFF')).replace('__CLIPW__', SVG(CLIPI, 13, '#FFFFFF'))
              .replace('__BOOKSM__', SVG(BOOK, 12, '#FFFFFF')).replace('__CLIPSM__', SVG(CLIPI, 12, '#FFFFFF')).replace('__BACKSM__', SVG(BACK, 12, '#FFFFFF'))
              .replace('__BOOKSF__', SVG(BOOK, 14, 'currentColor', 'currentColor')).replace('__BOOKS__', SVG(BOOK, 14)).replace('__CLIPS__', SVG(CLIPI, 16))
              .replace('__BOOKF__', SVG(BOOK, 16, 'currentColor', 'currentColor')).replace('__BOOK__', SVG(BOOK, 16)).replace('__CLIP__', SVG(CLIPI, 17))
              .replace('__ARROW__', SVG(ARROW, 16)).replace('__CLOSEW__', SVG(CLOSE, 18, '#FFFFFF')))
        left = set(re.findall(r'__[A-Z]+__', h))
        assert not left, left
        open(out + fn, 'w').write(h)
        print(fn, len(h))
