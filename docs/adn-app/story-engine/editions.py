# Story engine, v4: builds two editions from the adn.com feed with everything story mode needs:
# paragraphs (with links), where each photo's gap goes, captions, photo framing data and related stories.
# Round 23: also the stories The Rabbit Hole links to (deep.py), so a reader can go down the rabbit hole
# inside the app. Every related story carries the id of the story it opens.
import json, re
from datetime import datetime
F = json.load(open('pipe/feed.json'))
AUTH = {**json.load(open('pipe/authors.json')), **json.load(open('pipe/authors_deep.json'))}; HEADS = json.load(open('pipe/headblobs.json'))
D = json.load(open('pipe/deep.json'))
ROI = {**json.load(open('pipe/roi.json')), **json.load(open('pipe/roi2.json')), **json.load(open('pipe/roi_deep.json'))}
BLOB = {**json.load(open('pipe/blobs.json')), **json.load(open('pipe/blobs2.json')), **json.load(open('pipe/blobs_deep.json'))}
ED1 = ['housing-density', 'education-commissioner', 'pebble', 'clemency', 'abbott-loop', 'iditarod-names', 'uaa-mens-cross-country', 'this-weekend-around-anchorage']
# Edition 2, "more of today": Alaska-section stories first, then national/wire, then opinion.
ED2 = ['trump-has-asked', 'transportation-secretary', 'crazy-november', 'supreme-court-weighs', 'trump-administration-proposes-new-school-lunch', '9-kitchen', 'opinion-measles', 'opinion-before-you-ban']
import html
LT = {}
for line in open('pipe/linktitles.tsv'):
    u, _, t = line.rstrip('\n').partition('\t')
    if t: LT[u.rstrip('/')] = html.unescape(t)
CARRIED = {'housing-density', 'education-commissioner'}
KICK = {('alaska-news', 'anchorage'): 'Anchorage', ('alaska-news', ''): 'Alaska', ('alaska-news', 'crime-courts'): 'Crime & courts', ('politics', ''): 'Politics',
        ('sports', 'uaa-athletics'): 'Sports · UAA', ('outdoors-adventure', 'iditarod'): 'Iditarod', ('arts', ''): 'Things to do', ('alaska-news', 'military'): 'Military',
        ('alaska-news', 'aviation'): 'Aviation', ('nation-world', ''): 'Nation & world', ('opinions', ''): 'Opinion', ('alaska-life', 'advice'): 'Life',
        ('business-economy', ''): 'Business', ('sports', 'national-sports'): 'Sports'}
VIOLENT = r'\b(killed|died|death|dead|murder\w*|shooting|shot|homicide|fatal|execution|assault|rape|manslaughter|victim\w*)\b'
PROPER = {'anchorage', 'alaska', 'alaskans', 'alaskan', 'iditarod', 'assembly', 'dunleavy', 'pebble', 'juneau', 'fairbanks', 'trump', 'senate', 'legislature', 'bristol',
          'bay', 'kenai', 'mat-su', 'sullivan', 'murkowski', 'begich', 'peltola', 'dec', 'nov', 'abbott', 'loop', 'mmhop', 'hegseth', 'pentagon', 'cashman', 'mackey', 'nome', 'willow'}
ACRO = {'epa', 'uaa', 'faa', 'cfp', 'ceo', 'us', 'u.s.', 'mmhop', 'apd', 'gop', 'nfl'}

def plain(p): return ''.join(r['t'] for r in p)
def find(key): return [x for x in F if key in x['link']][0]
def anchor(r, cap):
    # Where to center the photo. The photo decides first: analyze3 found the people and its main
    # subject (the biggest face in focus). Owner's rule: the caption usually agrees with the photo,
    # but when they differ, the photo's natural main subject wins. So the caption only breaks a tie:
    # two or more people in focus, none clearly bigger than the person the caption names.
    # Captions name the subject first and often say where they stand:
    # "Brooke Rollins, left, is joined by Robert F. Kennedy Jr." -> the leftmost face.
    # Only a position given with the first-named person counts (before "and", "with", "joined",
    # "including"...), so "Anthony Porter leads a group including Edgar Vera (left)" gives none.
    # Blurry people never reach the group, so a caption can't pull the frame onto them
    # ("Donald Trump, left, speaks as Pete Hegseth listens": Trump is blurred; Hegseth stays).
    a = {'ax': r['ax'], 'ay': r['ay'], 'mx': r['mx'], 'my': r['my'], 'gw': r['gw'], 'solo': r['solo']}
    g = r.get('group') or []
    if len(g) < 2: return a
    first = re.split(r'\b(?:and|with|joins|joined|including|as|while|after|during|at|in)\b', cap, maxsplit=1)[0]
    m = re.search(r'(?:,|\()\s*(far left|left|far right|right|center)\s*(?:,|\))', first)
    if not m: return a
    pos = m.group(1)
    i = 0 if 'left' in pos else len(g) - 1 if 'right' in pos else len(g) // 2
    x, y, fw, fh = g[i]
    if g[r['main']][2] > 1.3 * fw: return a   # the photo has a clear main subject: it wins
    a['mx'], a['my'], a['cue'] = round(x + fw / 2, 3), round(y + fh / 2, 3), pos
    return a

OUTLET = re.compile(r'Associated Press|Washington Post|New York Times|Alaska Beacon|Bloomberg|Reuters|Wall Street Journal|Los Angeles Times|Special to|Daily News|Public Media', re.I)

def split_byline(by):
    """'Fatima Hussein and Matthew Perrone, Associated Press' -> (['Fatima Hussein', 'Matthew Perrone'], 'Associated Press')."""
    parts = [x.strip() for x in by.split(',')]; outlet = ''
    if len(parts) > 1 and OUTLET.search(parts[-1]): outlet = parts.pop()
    elif len(parts) == 1 and OUTLET.search(parts[0]): return [], parts[0]
    names = [n.strip() for x in parts for n in re.split(r'\s+and\s+', x) if n.strip()]
    return names, outlet

def plain_text(p): return ''.join(r['t'] for r in p).strip()

def author_card(key, s):
    """The end-of-story author card, and the story's paragraphs without any tagline moved into it.
    Staff: name, headshot and bio from adn.com (Arc's credits). Opinion writers and contributors:
    the italic tagline at the end of the piece ("Trevor Storrs is president and CEO of ..."), moved
    out of the story. Wire stories: the reporters' names and their news organization.
    No card when the only byline is an organization ("Associated Press", "Anchorage Daily News")."""
    paras = list(s['paras']); credits = [c for c in AUTH.get(key, {}).get('people', []) if c['name']]
    names, outlet = split_byline(s['author'])
    staff = [c for c in credits if c['bio']]
    if staff: names, outlet = [c['name'] for c in staff], ''
    people = []
    for n in names:
        c = next((c for c in staff if c['name'] == n), None)
        people.append({'name': n, 'bio': c['bio'] if c else '', 'img': HEADS.get(n, ''), 'page': c['page'] if c else '', 'org': outlet})
    # A contributor's tagline: one of the last paragraphs, all in italics, starting with their name.
    for k in range(len(paras) - 1, max(-1, len(paras) - 4), -1):
        r = paras[k]; t = plain_text(r)
        if not all(x['i'] or not x['t'].strip() for x in r): continue
        who = next((pp for pp in people if t.startswith(pp['name'])), None)
        if who and not who['bio']:
            who['bio'] = re.sub(r'\s+([.,])', r'\1', t); paras.pop(k); break
    if not people: return None, paras, s['author']
    byline = s['author']
    if staff and (s['author'] in ('Anchorage Daily News', '') or not any(n in s['author'] for n in names)):
        byline = ' and '.join(names)
    return {'label': 'About the author' + ('s' if len(people) > 1 else ''), 'people': people}, paras, byline

def split_cap(alt):
    alt = alt.strip(); m = re.search(r'\(([^()]*)\)\s*$', alt)
    return (alt[:m.start()].strip(), m.group(1).strip()) if m else (alt, '')
def tone(s):
    hits = set(re.findall(VIOLENT, ' '.join(plain(p) for p in s['paras']).lower()))
    if s['sub'] == 'crime-courts' or len(hits) >= 3: return 'quiet'
    return 'lively' if s['section'] in ('sports', 'outdoors-adventure', 'arts') else 'civic'
def slug_title(url):
    slug = [p for p in url.rstrip('/').split('/') if p][-1]
    words = slug.split('-'); out = []
    fix = {'heres': "here's", 'whats': "what's", 'dont': "don't", 'cant': "can't", 'wont': "won't", 'isnt': "isn't", 'doesnt': "doesn't", 'theyre': "they're", 'youre': "you're"}
    for i, w in enumerate(words):
        w = fix.get(w, w)
        if w in ACRO: w = w.upper()
        elif w in PROPER or i == 0: w = w[:1].upper() + w[1:]
        out.append(w)
    return ' '.join(out)
def date_of(url):
    m = re.search(r'/(\d{4})/(\d{2})/(\d{2})/', url)
    if not m: return ''
    d = datetime(int(m.group(1)), int(m.group(2)), int(m.group(3)))
    return d.strftime('%b. ') + str(d.day) + ('' if d.year == 2026 else d.strftime(', %Y'))
def label(sec, sub): return KICK.get((sec, sub), KICK.get((sec, ''), sec.replace('-', ' ').title()))

def breaks(at, n):
    """Where each photo's gap goes, as a paragraph index. The lead photo (at the top on adn.com) gets its gap
    after the opening, about 4 paragraphs in, sooner if the second photo is close. The rest go where adn.com has them."""
    pos = []
    for k, a in enumerate(at):
        if k == 0 and a == 0:
            a = 4 if len(at) < 2 else min(4, max(2, at[1] - 2))
        if pos: a = max(a, pos[-1] + 2)
        a = min(max(a, 1), max(1, n - 1))
        if pos and a <= pos[-1]: break
        pos.append(a)
    return pos

def related(s, key):
    out, seen = [], {s['link'].rstrip('/')}
    for p in s['paras']:                       # 1) what the reporter linked in the story
        for r in p:
            h = r['href'].split('?')[0].rstrip('/')
            if re.match(r'https://www\.adn\.com/.+/\d{4}/\d{2}/\d{2}/', h + '/') and h not in seen and 'guidelines' not in h:
                seen.add(h); hit = [x for x in F if x['link'].rstrip('/') == h]
                sec = h.split('adn.com/')[1].split('/')
                lsub = sec[1] if len(sec) > 1 and not sec[1].isdigit() else ''
                out.append({'title': hit[0]['title'] if hit else LT.get(h) or slug_title(h), 'meta': label(sec[0], lsub) + ' · ' + date_of(h + '/'), 'href': h + '/', 'why': 'link',
                            'same': bool(s['sub']) and sec[0] == s['section'] and lsub == s['sub']})
    # Links on the story's own subject first: when the story has a subsection (Iditarod, say), linked stories
    # from that subsection come before side links, such as background on a person (round 14: the new
    # Iditarod CEO's work on the USS Ted Stevens commissioning). Newest first within each group.
    out.sort(key=lambda r: re.search(r'/(\d{4}/\d{2}/\d{2})/', r['href']).group(1), reverse=True)
    out.sort(key=lambda r: not r['same'])
    for r in out: del r['same']
    out = out[:3]
    stop = set('the a an of to in for on and at as is are be with by from after before over its it new how what why who says said will can'.split())
    tw = set(w for w in re.findall(r'[a-z]+', s['title'].lower()) if w not in stop and len(w) > 3)
    cands = []
    for x in F:                                  # 2) same topic in today's feed
        if x['link'].rstrip('/') in seen: continue
        sc = (2 if x['sub'] and x['sub'] == s['sub'] and x['section'] == s['section'] else 0)
        sc += 1.5 * len(tw & set(w for w in re.findall(r'[a-z]+', x['title'].lower()) if len(w) > 3))
        if sc >= 3: cands.append((sc, x))
    for sc, x in sorted(cands, key=lambda c: -c[0]):
        if len(out) >= 3: break
        out.append({'title': x['title'], 'meta': label(x['section'], x['sub']) + ' · ' + date_of(x['link']), 'href': x['link'], 'why': 'topic'})
    out = out[:3]
    head = 'Keep reading'
    if not out:                                  # 3) nothing on the subject: say so, and offer the section instead
        same = [x for x in F if x['section'] == s['section'] and x['link'] != s['link']][:3]
        head = 'More in ' + label(s['section'], '')
        out = [{'title': x['title'], 'meta': label(x['section'], x['sub']) + ' · ' + date_of(x['link']), 'href': x['link'], 'why': 'section'} for x in same]
    return {'head': head, 'items': out}

def short(slug): return '-'.join(slug.split('-')[:4])

def build(keys, carried, src=None):
    ed = []
    for key in keys:
        s = src[key] if src else find(key); akey = s.get('key', key); imgs = []
        for i, im in enumerate(s['images'][:3]):
            n = f'{key}-{i}'
            if n not in BLOB: continue
            r = ROI[n]; cap, cr = split_cap(im['alt'])
            imgs.append({'src': BLOB[n], 'fx': r['fx'], 'fy': r['fy'], 'w': r['w'], 'h': r['h'], 'kind': r['kind'], 'roi': r['roi'], 'fill': r['fill'], **anchor(r, cap),
                         'cap': cap, 'credit': cr, 'at': im['at']})
        card, paras, byline = author_card(akey, s)
        n = len(paras); bk = breaks([im['at'] for im in imgs], n)
        imgs = imgs[:len(bk)]
        ed.append({'id': key, 'kicker': label(s['section'], s['sub']), 'title': s['title'], 'dek': s['dek'], 'byline': byline, 'author': card,
                   'mins': max(1, round(s['words'] / 230)), 'nphotos': len(imgs), 'carried': key in carried, 'tone': tone(s),
                   'imgs': imgs, 'paras': paras, 'breaks': bk, 'related': (deep_related(s) if src else related(s, key)), 'link': s['link']})
    return ed


# The Rabbit Hole's own stories (round 23). Each gets its own Rabbit Hole at the end, made only from stories
# the app has (the editions' and these), so every tap stays in the app; production would draw on the archive.
# The reporter's links come first; then stories on the same subject: the same subsection, or headlines that
# share words with this one's (generic political words don't count, so "Trump administration" alone doesn't
# tie Pebble to school lunches); with neither, more from the same section.
DS = {short(d['key']): d for d in D}
POOL = [x for x in F if any(x['link'].rstrip('/') == u.rstrip('/') for u in open('adn/story/urls.tsv').read().split())] + D
GENERIC = set('trump administration biden federal says said will after over with from about their there this that what here know new more year years long final first last next time week weeks ago'.split())
STOP = set('the a an of to in for on and at as is are be with by from its it how why who can alaska alaska’s alaskans alaskan anchorage anchorage’s state'.split()) | GENERIC
def words(t): return set(w for w in re.findall(r"[a-z’]+", t.lower()) if w not in STOP and len(w) > 3)
def item(x, why): return {'title': x['title'], 'meta': label(x['section'], x['sub']) + ' · ' + date_of(x['link']), 'href': x['link'], 'why': why}
def deep_related(s):
    me = s['link'].rstrip('/'); seen = {me}; out = []
    for p in s['paras']:
        for r in p:
            h = r['href'].split('?')[0].rstrip('/'); x = [y for y in POOL if y['link'].rstrip('/') == h]
            if x and h not in seen: seen.add(h); out.append(item(x[0], 'link'))
    tw = words(s['title']); bw = words(' '.join(plain(p) for p in s['paras'][:6])); cands = []
    for x in POOL:
        if x['link'].rstrip('/') in seen: continue
        same = bool(x['sub']) and x['sub'] == s['sub'] and x['section'] == s['section']; shared = tw & words(x['title'])
        if not same and not shared: continue
        sc = 2 * same + 1.5 * len(shared) + 0.5 * len(bw & words(x['title']))
        if sc >= 3: cands.append((sc, x))
    for sc, x in sorted(cands, key=lambda c: -c[0]):
        if len(out) >= 4: break
        seen.add(x['link'].rstrip('/')); out.append(item(x, 'topic'))
    head = 'Keep reading'
    if not out:
        head = 'More in ' + label(s['section'], '')
        out = [item(x, 'section') for x in POOL if x['section'] == s['section'] and x['link'].rstrip('/') not in seen][:4]
    return {'head': head, 'items': out[:4]}

E = [build(ED1, CARRIED), build(ED2, set()), build(list(DS), set(), DS)]
for k, d in DS.items(): E[2][list(DS).index(k)]['id'] = k
ID = {s['link'].rstrip('/'): s['id'] for ed in E for s in ed}
for ed in E:
    for s in ed:
        for r in s['related']['items']: r['id'] = ID.get(r['href'].rstrip('/'), '')
json.dump(E, open('pipe/editions.json', 'w'), ensure_ascii=False)
for n, ed in enumerate(E):
    for s in ed: print(n, s['id'][:28].ljust(28), s['breaks'], s['related']['head'], [(r['why'], r['id'][:24] or 'NO ID', r['title'][:40]) for r in s['related']['items']])
