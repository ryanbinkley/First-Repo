# Photos for the Rabbit Hole stories (round 23): only the ones a story's layout will use (at most 3, one per
# photo gap), fetched once, scaled to 1600 px wide as JPEG (quality 80, progressive), as the edition's were.
# New staff headshots are cropped square around the face and scaled to 240 px.
import json, os, sys, re, subprocess, cv2, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
D = json.load(open('pipe/deep.json')); A = json.load(open('pipe/authors_deep.json')); H = json.load(open('pipe/headblobs.json'))
RAW, OUT, HEADS = 'img_raw_deep', 'img_deep', 'img_deep_heads'
for d in (RAW, OUT, HEADS): os.makedirs(d, exist_ok=True)

def short(slug): return '-'.join(slug.split('-')[:4])

def breaks(at, n):   # the same rule as editions.py
    pos = []
    for k, a in enumerate(at):
        if k == 0 and a == 0: a = 4 if len(at) < 2 else min(4, max(2, at[1] - 2))
        if pos: a = max(a, pos[-1] + 2)
        a = min(max(a, 1), max(1, n - 1))
        if pos and a <= pos[-1]: break
        pos.append(a)
    return pos

def get(url, path):
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        subprocess.run(['curl', '-s', '-L', '-A', 'Mozilla/5.0', '-o', path, url], check=True)

def scale(src, dst, width):
    a = cv2.imread(src, cv2.IMREAD_COLOR)
    if a is None: raise SystemExit('unreadable ' + src)
    h, w = a.shape[:2]
    if w > width: a = cv2.resize(a, (width, round(h * width / w)), interpolation=cv2.INTER_AREA)
    cv2.imwrite(dst, a, [cv2.IMWRITE_JPEG_QUALITY, 80, cv2.IMWRITE_JPEG_PROGRESSIVE, 1])
    return a.shape[1], a.shape[0]

for s in D:
    key = short(s['key']); ims = s['images'][:3]
    keep = ims[:len(breaks([i['at'] for i in ims], len(s['paras'])))]
    for i, im in enumerate(keep):
        raw = os.path.join(RAW, f'{key}-{i}.img'); get(im['get'] or im['src'], raw)
        w, h = scale(raw, os.path.join(OUT, f'{key}-{i}.jpg'), 1600)
        print(f'{key}-{i}', w, h)

# Headshots: adn.com's resizer crops them square around the face ("smart" crop), as on the author's page.
for k, v in A.items():
    for p in v['people']:
        if not p['bio'] or p['name'] in H or not p['image'] or not p['page']: continue
        name = re.sub(r'[^a-z]+', '-', p['name'].lower()).strip('-')
        page = os.path.join('adn/heads', name + '.html'); get(p['page'], page)
        h = open(page, encoding='utf-8', errors='replace').read().replace('&amp;', '&')
        enc = re.escape(p['image'].replace(':', '%3A').replace('/', '%2F'))
        m = re.search(r'https://www\.adn\.com/resizer/v2/' + enc + r'\?[^"\s]*width=360&height=360', h)
        if not m: print('no resizer link for', p['name']); continue
        raw = os.path.join(RAW, name + '.head'); get(m.group(0), raw)
        a = cv2.imread(raw, cv2.IMREAD_COLOR)
        cv2.imwrite(os.path.join(HEADS, name + '.jpg'), cv2.resize(a, (240, 240), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_JPEG_QUALITY, 85])
        print('head', p['name'], a.shape[1], a.shape[0])
