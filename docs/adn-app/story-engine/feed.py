# Parse the adn.com RSS feed into stories: paragraphs as text runs (with links), image positions, captions.
import re, html, json, sys
import xml.etree.ElementTree as ET
ns = {'content': 'http://purl.org/rss/1.0/modules/content/', 'dc': 'http://purl.org/dc/elements/1.1/'}

def runs(ph):
    """Paragraph HTML -> [{'t': text, 'href': url or ''}] with entities decoded and other tags dropped."""
    ph = html.unescape(ph) if '&lt;a' in ph else ph
    out = []; pos = 0
    for m in re.finditer(r'<a\s[^>]*href="([^"]+)"[^>]*>(.*?)</a>', ph, re.S):
        if m.start() > pos: out.append({'t': html.unescape(re.sub('<[^>]+>', '', ph[pos:m.start()])), 'href': ''})
        out.append({'t': html.unescape(re.sub('<[^>]+>', '', m.group(2))), 'href': html.unescape(m.group(1))})
        pos = m.end()
    if pos < len(ph): out.append({'t': html.unescape(re.sub('<[^>]+>', '', ph[pos:])), 'href': ''})
    out = [r for r in out if r['t']]
    for r in out: r['t'] = re.sub(r'\s+', ' ', r['t'])
    if out: out[0]['t'] = out[0]['t'].lstrip(); out[-1]['t'] = out[-1]['t'].rstrip()
    return out

def parse(path):
    items = ET.parse(path).getroot().find('channel').findall('item'); res = []
    for it in items:
        enc = it.find('content:encoded', ns).text or ''
        link = it.find('link').text; parts = link.split('adn.com/')[1].split('/')
        paras, imgs = [], []
        for m in re.finditer(r'<img ([^>]+?)/?>|<p>(.*?)</p>', enc, re.S):
            if m.group(0).startswith('<img'):
                a = dict(re.findall(r'(\w+)="([^"]*)"', m.group(1)))
                imgs.append({'src': html.unescape(a.get('src', '')), 'alt': html.unescape(a.get('alt', '')), 'at': len(paras)})
            else:
                r = runs(m.group(2))
                if r and ''.join(x['t'] for x in r).strip(): paras.append(r)
        cr = it.find('dc:creator', ns)
        res.append({'slug': parts[-2] if parts[-1] == '' else parts[-1], 'link': link, 'section': parts[0], 'sub': parts[1] if not parts[1].isdigit() else '',
                    'title': html.unescape(it.find('title').text), 'dek': html.unescape(re.sub('<[^>]+>', '', it.find('description').text or '')),
                    'author': cr.text if cr is not None else '', 'date': it.find('pubDate').text, 'paras': paras, 'images': imgs,
                    'words': sum(len(''.join(x['t'] for x in p).split()) for p in paras)})
    return res

if __name__ == '__main__':
    R = parse(sys.argv[1]); json.dump(R, open(sys.argv[2], 'w'), ensure_ascii=False, indent=1)
    for r in R: print(r['slug'][:60], r['section'], r['sub'], len(r['paras']), [i['at'] for i in r['images']])
