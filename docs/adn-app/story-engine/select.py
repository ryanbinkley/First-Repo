import sys,re,json,html
import xml.etree.ElementTree as ET
ns={'content':'http://purl.org/rss/1.0/modules/content/','dc':'http://purl.org/dc/elements/1.1/'}
items=ET.parse(sys.argv[1]).getroot().find('channel').findall('item')
want=['pebble','abbott-loop','uaa-mens-cross-country','iditarod-names','this-weekend-around-anchorage','housing-density','clemency','education-commissioner']
out=[]
for w in want:
    it=[i for i in items if w in i.find('link').text][0]
    enc=it.find('content:encoded',ns).text or ''
    imgs=[]
    for m in re.finditer(r'<img ([^>]+)/?>',enc):
        a=dict(re.findall(r'(\w+)="([^"]*)"',m.group(1)))
        imgs.append({'src':a.get('src'),'alt':html.unescape(a.get('alt','')),'w':int(a.get('width',0) or 0),'h':int(a.get('height',0) or 0)})
    paras=[html.unescape(re.sub('<[^>]+>','',p)).strip() for p in re.findall(r'<p>(.*?)</p>',enc,re.S)]
    # interleave: record position of images among paragraphs
    seq=[]
    for m in re.finditer(r'<img [^>]+>|<p>(.*?)</p>',enc,re.S):
        if m.group(0).startswith('<img'): seq.append(('img',len([s for s in seq if s[0]=='img'])))
        else: seq.append(('p',html.unescape(re.sub('<[^>]+>','',m.group(1))).strip()))
    link=it.find('link').text
    out.append({'slug':w,'title':html.unescape(it.find('title').text),'link':link,'section':link.split('/')[3],'sub':link.split('/')[4],
      'author':(it.find('dc:creator',ns).text if it.find('dc:creator',ns) is not None else ''),'dek':html.unescape(it.find('description').text or ''),
      'date':it.find('pubDate').text,'images':imgs,'seq':seq,'words':sum(len(p.split()) for p in paras)})
json.dump(out,open(sys.argv[2],'w'),indent=1)
for o in out: print(o['slug'],o['section'],o['sub'],len(o['images']),o['words'],o['author'],'|',[i['alt'][-45:] for i in o['images']])
