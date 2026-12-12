# Static comparison board: the four caption treatments over the same photo and caption.
import json, re, html
E = json.load(open('pipe/editions.json'))
s = [x for x in E[0] if x['id'] == 'iditarod-names'][0]; im = s['imgs'][2]
nxt = ''.join(r['t'] for r in s['paras'][s['breaks'][2]])
import os
LOGIC = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'edition-logic.js')).read()
skins = {}
for k in ('shaded', 'mat', 'italic', 'glass'):
    m = re.search(k + r": \{ box: '([^']*)', fold: '[^']*',\s*text: '([^']*)', credit: '([^']*)' \}", LOGIC)
    skins[k] = m.groups()
# Story framing of this photo (frameFor with STORY_G), computed by the app's own numbers.
W, H = 390, 844; w, h = im['w'], im['h']; r = im['roi']
wy0, wy1 = 44, 548 - 14; edge = 548 + 50; topReq, botReq = wy0 - 20, edge + 45
rw, rh = (r[2] - r[0]) * w, (r[3] - r[1]) * h
sC = max(W / w, H / h); sF = min(W * .94 / rw, (wy1 - wy0) * .94 / rh); sFl = max(W / w, (botReq - topReq) / h)
sc = sC if (im['fill'] or sF >= sC * .85) else max(sF, sFl); dw, dh = w * sc, h * sc
cx = im['mx'] if (im['solo'] or im['gw'] * dw > W * .86) else im['ax']
ox = min(0, max(W - dw, W / 2 - cx * dw)); oy = (wy0 + wy1) / 2 - (r[1] + r[3]) / 2 * dh
oy = min(topReq, max(botReq - dh, oy)) if dh < H else min(0, max(H - dh, oy))
TOP = 280; PH = 560
full = dh >= H - .5 and dw >= W - .5
g = 'linear-gradient(180deg, ' + ('transparent 0px, #000 46px' if oy > 0 else '#000 0px') + ', #000 calc(100% - 90px), transparent 100%)'
MASK = '' if full else '-webkit-mask-image: ' + g + '; mask-image: ' + g + ';'    # the panel shows the screen from y 280 to 840
e = html.escape
opts = [('A', 'shaded', 'Shaded', 'A warm gray card: still paper, but a different stock from the white story cards.'),
        ('B', 'mat', 'Mat', 'White, with a thin inner frame, like the mat around a printed photo.'),
        ('C', 'italic', 'Italic', 'White, with the caption set in italic serif, the way print captions often are.'),
        ('D', 'glass', 'Dark glass, italic (chosen)', 'Frosted dark glass in italic serif, justified to the full width. Now on every story screen.')]
panels = []
for letter, key, name, desc in opts:
    box, text, credit = skins[key]
    panels.append(f'''<div style="width: 390px; flex-shrink: 0">
<div style="height: 72px"><div style="font-size: 15px; font-weight: 700; color: #141414">{letter} · {name}</div><div style="margin-top: 5px; font-size: 12.5px; line-height: 1.4; color: #5A5A5A">{e(desc)}</div></div>
<div style="position: relative; width: 390px; height: {PH}px; overflow: hidden; border-radius: 24px; background: #000000">
<img src="{im['src']}" alt="" style="position: absolute; left: -40px; top: {-40 - TOP}px; width: {W + 80}px; height: {H + 80}px; object-fit: cover; object-position: {im['fx']}% {im['fy']}%; filter: blur(24px) brightness(0.6) saturate(1.1)">
<img src="{im['src']}" alt="" style="position: absolute; left: {ox:.1f}px; top: {oy - TOP:.1f}px; width: {dw:.1f}px; height: {dh:.1f}px; max-width: none; {MASK}">
<div style="position: absolute; left: 14px; bottom: {60 - (844 - TOP - PH)}px; width: 362px; box-sizing: border-box; padding: 14px 17px 15px; border-radius: 8px; {box}">
<div style="{text}">{e(im['cap'])}</div><div style="{credit}">{e(im['credit'])}</div></div>
<div style="position: absolute; left: 14px; top: {PH - 34}px; width: 362px; height: 80px; box-sizing: border-box; padding: 18px 22px; border-radius: 10px; background: #FAFAF8; box-shadow: 0 18px 40px rgba(0,0,0,0.3); font-family: Newsreader, Georgia, serif; font-size: 18px; line-height: 1.55; color: #1E1E1E; overflow: hidden; white-space: nowrap">{e(nxt[:60])}</div>
</div></div>''')
page = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Caption options</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&amp;family=Newsreader:ital,opsz,wght@0,6..72,400;0,6..72,500;0,6..72,600;1,6..72,400&amp;display=swap">
<style>body{{margin:0}}</style>
</helmet>
<div style="width: 1632px; height: 640px; box-sizing: border-box; background: #F4F3EF; font-family: Inter, system-ui, sans-serif; display: flex; gap: 24px; align-items: flex-start">
{''.join(panels)}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview": {{"width": 1632, "height": 640}}}}'>
class Component extends DCLogic {{
  renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''
open('canvas3/project/CaptionOptions.dc.html', 'w').write(page)
print(len(page), 'frame', round(ox), round(oy), round(dw), round(dh), '| next line:', nxt[:60])
