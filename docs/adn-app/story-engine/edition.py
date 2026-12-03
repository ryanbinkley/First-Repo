# The automatic "story engine": turns RSS stories + photo analysis into an edition with layout decisions.
import json, re, sys, math
S=json.load(open('pipe/stories.json')); F=json.load(open('pipe/focal.json')); B=json.load(open('pipe/blobs.json'))
ORDER=['housing-density','education-commissioner','pebble','clemency','abbott-loop','iditarod-names','uaa-mens-cross-country','this-weekend-around-anchorage']
CARRIED={'housing-density','education-commissioner'}
KICK={('alaska-news','anchorage'):'Anchorage',('alaska-news','2026'):'Alaska',('alaska-news','crime-courts'):'Crime & courts',('politics','2026'):'Politics',
      ('sports','uaa-athletics'):'Sports · UAA',('outdoors-adventure','iditarod'):'Iditarod',('arts','2026'):'Things to do'}
VIOLENT=r'\b(killed|died|death|dead|murder\w*|shooting|shot|homicide|fatal|execution|assault|rape|manslaughter|victim\w*)\b'
def tone(s):
    txt=' '.join(v for t,v in s['seq'] if t=='p').lower()
    hits=set(re.findall(VIOLENT,txt))
    if s['sub']=='crime-courts' or len(hits)>=3: return 'quiet','Quiet layout: crime story. Still photo, no motion, photos don’t rotate.'
    if s['section'] in ('sports','outdoors-adventure','arts'): return 'lively','Lively story: livelier motion.'
    return 'civic','News story: slow, gentle motion.'
def split_cap(alt):
    alt=alt.strip(); m=re.search(r'\(([^()]*)\)\s*$',alt)
    if m: return alt[:m.start()].strip(), m.group(1).strip()
    return alt,''
FRAME={'faces':'framed on the faces','largest face':'framed on the main face','saliency':'framed on the most striking area'}
out=[]
for slug in ORDER:
    s=[x for x in S if x['slug']==slug][0]
    t,why=tone(s)
    imgs=[]
    for i,im in enumerate(s['images']):
        n=f'{slug}-{i}'; f=F[n]; cap,cr=split_cap(im['alt'])
        imgs.append({'src':B[n],'fx':f['fx'],'fy':f['fy'],'ar':round(f['w']/f['h'],3),'cap':cap,'credit':cr,'frame':FRAME[f['method']]})
    # auto layout blocks
    paras=[v for k,v in s['seq'] if k=='p' and v]
    blocks=[]; img_i=1; pending=None
    seq=[x for x in s['seq'] if not (x[0]=='p' and not x[1])]
    # find paragraph index where each later image sits
    pi=0; anchors={}
    for k,v in seq:
        if k=='img':
            if v>0: anchors.setdefault(pi,[]).append(v)
        else: pi+=1
    i=0
    while i<len(paras):
        for v in anchors.get(i,[]):
            im=imgs[v]
            if t=='quiet':
                blocks.append({'kind':'inline','img':im,'paras':[]})
            else:
                take=paras[i:i+2]; i+=len(take)
                blocks.append({'kind':'sticky','img':im,'paras':take})
                break
        else:
            blocks.append({'kind':'p','text':paras[i]}); i+=1; continue
    words=s['words']
    out.append({'id':slug,'kicker':KICK.get((s['section'],s['sub']),s['section'].title()),'title':s['title'],'dek':s['dek'],
      'byline':s['author'],'mins':max(1,round(words/230)),'nphotos':len(imgs),'carried':slug in CARRIED,'tone':t,'toneNote':why,
      'imgs':imgs,'blocks':blocks,'link':s['link']})
json.dump(out,open('pipe/edition.json','w'),ensure_ascii=False)
for o in out: print(o['id'],o['tone'],o['mins'],'min',[b['kind'] for b in o['blocks'] if b['kind']!='p'],len(o['blocks']))
