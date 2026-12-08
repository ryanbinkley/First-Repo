# Author bios for the end-of-story card, read from each story's adn.com page (Arc's credits.by).
# In production these come from Arc's author service or the app feed.
import json, re, sys, os
DIR = sys.argv[1] if len(sys.argv) > 1 else 'adn/story'
OUT = sys.argv[2] if len(sys.argv) > 2 else 'pipe/authors.json'
out = {}
for f in sorted(os.listdir(DIR)):
    if not f.endswith('.html'): continue
    sid = f[:-5]; h = open(os.path.join(DIR, f), encoding='utf-8', errors='replace').read()
    m = re.search(r'Fusion\.globalContent\s*=\s*(\{.*?\});\s*Fusion\.', h, re.S)
    if not m: print('no content', sid); continue
    g = json.loads(m.group(1)); people = []
    for b in g.get('credits', {}).get('by', []):
        o = b.get('additional_properties', {}).get('original', {})
        img = (b.get('image') or {}).get('url') or o.get('image') or ''
        people.append({'name': b.get('name') or o.get('byline') or '', 'type': b.get('type', ''), 'role': o.get('role', ''),
                       'bio': (b.get('description') or o.get('bio') or '').strip(), 'image': img,
                       'page': ('https://www.adn.com' + b['url']) if (b.get('url') or '').startswith('/') else (b.get('url') or ''),
                       'org': b.get('org', '') or (b.get('affiliation') or [{}])[0].get('name', '') if isinstance(b.get('affiliation'), list) else b.get('org', '')})
    dist = g.get('distributor', {}); src = g.get('source', {})
    out[sid] = {'people': people, 'distributor': dist.get('name', '') or dist.get('subcategory', ''), 'source': src.get('name', '') or src.get('system', '')}
    print(sid.ljust(30), out[sid]['distributor'], '|', [(p['name'], p['type'], p['role'], len(p['bio']), bool(p['image'])) for p in people])
json.dump(out, open(OUT, 'w'), ensure_ascii=False, indent=1)
