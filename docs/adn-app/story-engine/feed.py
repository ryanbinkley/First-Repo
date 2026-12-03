# Parse the adn.com RSS feed into stories: paragraphs as text runs (links, bold, italics),
# subheads, image positions and captions.
#
# Inside each <p>, the feed escapes the story's own markup (&lt;i&gt;, &lt;a href=...&gt;), and
# sometimes escapes it twice (A&amp;amp;M). So each paragraph is unescaped until it stops changing,
# then read as HTML. Embeds (Hearken question forms, newsletter sign-ups: anything with a script,
# iframe or form) are left out of the story, as are "---" separators.
import re, html, json, sys
import xml.etree.ElementTree as ET
ns = {'content': 'http://purl.org/rss/1.0/modules/content/', 'dc': 'http://purl.org/dc/elements/1.1/'}
EMBED = re.compile(r'<\s*(script|iframe|form|noscript|style)\b|<div[^>]*class="_form', re.I)
TOKEN = re.compile(r'<(/?)(a|b|strong|i|em|br)\b([^>]*)>|<[^>]+>', re.I)

def unescape_all(s):
    for _ in range(3):
        t = html.unescape(s)
        if t == s: break
        s = t
    return s

def runs(ph):
    """Paragraph HTML -> [{'t', 'href', 'b', 'i'}]: link, bold and italic kept; other tags dropped."""
    out, pos, href, b, i = [], 0, '', 0, 0
    def add(text):
        text = re.sub(r'\s+', ' ', text)
        if not text: return
        r = {'t': text, 'href': href, 'b': b > 0, 'i': i > 0}
        if out and all(out[-1][k] == r[k] for k in ('href', 'b', 'i')): out[-1]['t'] += text
        else: out.append(r)
    for m in TOKEN.finditer(ph):
        add(ph[pos:m.start()]); pos = m.end()
        close, tag = m.group(1), (m.group(2) or '').lower()
        if tag == 'a':
            if close: href = ''
            else:
                h = re.search(r'href\s*=\s*"([^"]*)"', m.group(3) or '') or re.search(r"href\s*=\s*'([^']*)'", m.group(3) or '')
                href = h.group(1).strip() if h else ''
        elif tag in ('b', 'strong'): b += -1 if close else 1
        elif tag in ('i', 'em'): i += -1 if close else 1
        elif tag == 'br': add(' ')
    add(ph[pos:])
    if out: out[0]['t'] = out[0]['t'].lstrip(); out[-1]['t'] = out[-1]['t'].rstrip()
    return [r for r in out if r['t']]

def parse(path):
    items = ET.parse(path).getroot().find('channel').findall('item'); res = []
    for it in items:
        enc = it.find('content:encoded', ns).text or ''
        link = it.find('link').text; parts = link.split('adn.com/')[1].split('/')
        paras, imgs, dropped = [], [], []
        for m in re.finditer(r'<img ([^>]+?)/?>|<p>(.*?)</p>|<h([2-4])>(.*?)</h\3>', enc, re.S):
            if m.group(0).startswith('<img'):
                a = dict(re.findall(r'(\w+)="([^"]*)"', m.group(1)))
                imgs.append({'src': html.unescape(a.get('src', '')), 'alt': html.unescape(a.get('alt', '')), 'at': len(paras)})
                continue
            inner = unescape_all(m.group(2) if m.group(2) is not None else m.group(4))
            if EMBED.search(inner): dropped.append(re.sub(r'\s+', ' ', inner)[:80]); continue
            r = runs(inner)
            text = ''.join(x['t'] for x in r).strip()
            if not text or re.fullmatch(r'[-–—_*\s]+', text): continue
            if m.group(4) is not None:                       # a subhead
                for x in r: x['sub'] = True
            paras.append(r)
        cr = it.find('dc:creator', ns)
        res.append({'slug': parts[-2] if parts[-1] == '' else parts[-1], 'link': link, 'section': parts[0], 'sub': parts[1] if not parts[1].isdigit() else '',
                    'title': html.unescape(it.find('title').text), 'dek': html.unescape(re.sub('<[^>]+>', '', it.find('description').text or '')),
                    'author': cr.text if cr is not None else '', 'date': it.find('pubDate').text, 'paras': paras, 'images': imgs, 'dropped': dropped,
                    'words': sum(len(''.join(x['t'] for x in p).split()) for p in paras)})
    return res

if __name__ == '__main__':
    R = parse(sys.argv[1]); json.dump(R, open(sys.argv[2], 'w'), ensure_ascii=False, indent=1)
    for r in R: print(r['slug'][:50].ljust(51), len(r['paras']), [i['at'] for i in r['images']], ('dropped: ' + str(r['dropped'])) if r['dropped'] else '')
