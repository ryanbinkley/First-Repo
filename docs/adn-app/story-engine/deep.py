# Stories that The Rabbit Hole links to, read from their adn.com pages (Arc's ANS, Fusion.globalContent),
# into the same shape as feed.py's stories: paragraphs as text runs, subheads, photos with captions and
# where they sit among the paragraphs (round 23). In production these come from Arc's content API.
import json, re, sys, os, html
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feed import runs, unescape_all, EMBED

def ans(path):
    h = open(path, encoding='utf-8', errors='replace').read()
    m = re.search(r'Fusion\.globalContent\s*=\s*(\{.*?\});\s*Fusion\.', h, re.S)
    return json.loads(m.group(1)) if m else None

def credit(im):
    by = (im.get('credits') or {}).get('by') or []
    names = [b.get('byline') or b.get('name') or '' for b in by]
    aff = [a.get('name', '') for b in by for a in (b.get('affiliation') or []) if a.get('name')]
    s = ', '.join(n for n in names if n)
    if aff and s and aff[0] not in s: s += ' / ' + aff[0]
    return s or ''

def resizer(im, width=1600):
    # The photo through adn.com's image resizer, signed with the image's own key (Arc resizer v2).
    ext = (im.get('url') or '.jpg').rsplit('.', 1)[-1]; a = (im.get('auth') or {}).get('1', '')
    return f"https://www.adn.com/resizer/v2/{im.get('_id', '')}.{ext}?auth={a}&width={width}" if a and im.get('_id') else ''

def alt(cap, cr):
    # adn.com captions already end with the credit in parentheses, as the feed's alt text does.
    return cap if re.search(r'\)\s*$', cap) or not cr else cap + ' (' + cr + ')'

def byline(g):
    by = (g.get('credits') or {}).get('by') or []
    names = [b.get('name') or (b.get('additional_properties') or {}).get('original', {}).get('byline') or '' for b in by]
    names = [n for n in names if n]
    return ' and '.join(names) if len(names) < 3 else ', '.join(names[:-1]) + ' and ' + names[-1]

def story(path, link):
    g = ans(path); parts = link.split('adn.com/')[1].split('/')
    paras, imgs, dropped = [], [], []
    for e in g['content_elements']:
        t = e['type']
        if t == 'image':
            cap = (e.get('caption') or '').strip(); cr = credit(e)
            imgs.append({'src': e.get('url', ''), 'get': resizer(e), 'alt': alt(cap, cr), 'at': len(paras), 'w': e.get('width'), 'h': e.get('height')})
        elif t in ('text', 'header'):
            inner = unescape_all(e.get('content') or '')
            if EMBED.search(inner): dropped.append(re.sub(r'\s+', ' ', inner)[:80]); continue
            r = runs(inner); text = ''.join(x['t'] for x in r).strip()
            if not text or re.fullmatch(r'[-–—_*\s]+', text): continue
            if t == 'header':
                for x in r: x['sub'] = True
            paras.append(r)
        elif t == 'raw_html': dropped.append(re.sub(r'\s+', ' ', e.get('content') or '')[:80])
    pb = (g.get('promo_items') or {}).get('basic') or {}
    if pb.get('type') == 'image' and pb.get('url') and not any(i['src'] == pb['url'] for i in imgs):
        cap = (pb.get('caption') or '').strip(); cr = credit(pb)
        imgs.insert(0, {'src': pb['url'], 'get': resizer(pb), 'alt': alt(cap, cr), 'at': 0, 'w': pb.get('width'), 'h': pb.get('height')})
    return {'slug': parts[-2] if parts[-1] == '' else parts[-1], 'link': link, 'section': parts[0], 'sub': parts[1] if not parts[1].isdigit() else '',
            'title': html.unescape((g.get('headlines') or {}).get('basic', '')), 'dek': html.unescape(re.sub('<[^>]+>', '', (g.get('subheadlines') or {}).get('basic', '') or (g.get('description') or {}).get('basic', ''))),
            'author': byline(g), 'date': g.get('display_date', ''), 'paras': paras, 'images': imgs, 'dropped': dropped,
            'words': sum(len(''.join(x['t'] for x in p).split()) for p in paras), 'distributor': (g.get('distributor') or {}).get('name', '')}

if __name__ == '__main__':
    d, out = sys.argv[1], sys.argv[2]; R = []
    for line in open(os.path.join(d, 'urls.tsv')):
        slug, url = line.rstrip('\n').split('\t')
        s = story(os.path.join(d, slug + '.html'), url); s['key'] = slug; R.append(s)
        print(slug[:50].ljust(51), len(s['paras']), [i['at'] for i in s['images']], s['author'][:40], ('dropped ' + str(len(s['dropped']))) if s['dropped'] else '')
    json.dump(R, open(out, 'w'), ensure_ascii=False, indent=1)
