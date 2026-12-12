import json
from PIL import Image, ImageDraw, ImageFilter
R=json.load(open('pipe/roi.json'))
W,H=390,844; CARD_H=300; cardTop=H-40-CARD_H
WY0, WY1 = 84, cardTop-14
def frame(r):
    w,h=r['w'],r['h']; x0,y0,x1,y1=r['roi']
    rw,rh=(x1-x0)*w,(y1-y0)*h
    s_cover=max(W/w,H/h)
    s_fit=min(W*0.94/rw,(WY1-WY0)*0.94/rh)
    s_floor=max(W/w,(WY1-WY0+40)/h)
    s=s_cover if s_fit>=s_cover else max(s_fit,s_floor)
    dw,dh=w*s,h*s
    cx=(x0+x1)/2*w*s; cy=(y0+y1)/2*h*s
    ox=W/2-cx; ox=min(0,max(W-dw,ox))
    oy=(WY0+WY1)/2-cy
    if dh>=H: oy=min(0,max(H-dh,oy))
    else: oy=min(WY0-20,max(WY1+20-dh,oy))
    return s,ox,oy,dw,dh
tiles=[]
for n,r in R.items():
    s,ox,oy,dw,dh=frame(r)
    im=Image.open('img_out/'+n+'.jpg').convert('RGB')
    ph=Image.new('RGB',(W,H))
    bg=im.resize((round(max(W/r['w'],H/r['h'])*r['w']*1.15),round(max(W/r['w'],H/r['h'])*r['h']*1.15))).filter(ImageFilter.GaussianBlur(28))
    ph.paste(bg,((W-bg.size[0])//2,(H-bg.size[1])//2))
    ph=Image.blend(ph,Image.new('RGB',(W,H)),0.35)
    sharp=im.resize((round(dw),round(dh)))
    ph.paste(sharp,(round(ox),round(oy)))
    d=ImageDraw.Draw(ph,'RGBA')
    d.rectangle([0,0,W,90],fill=(0,0,0,90))
    d.rectangle([73,cardTop,317,cardTop+CARD_H],fill=(250,250,248,235))
    d.text((80,cardTop+10),n[:28],fill=(0,0,0))
    d.text((80,cardTop+26),'%s s=%.2f vis=%.0f%%'%(r['kind'],s,100*min(1,W/dw)),fill=(0,0,0))
    tiles.append(ph.resize((W//2,H//2)))
cols=6; rows=(len(tiles)+cols-1)//cols
sheet=Image.new('RGB',(cols*W//2,rows*H//2),(40,40,40))
for i,t in enumerate(tiles): sheet.paste(t,((i%cols)*W//2,(i//cols)*H//2))
sheet.save('pipe/framesim.jpg',quality=80); print(sheet.size)
