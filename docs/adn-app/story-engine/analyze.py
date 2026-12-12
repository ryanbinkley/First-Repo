import cv2, json, os, sys, numpy as np
from PIL import Image, ImageOps
RAW, OUT = sys.argv[1], sys.argv[2]
casc=cv2.CascadeClassifier(cv2.data.haarcascades+'haarcascade_frontalface_default.xml')
prof=cv2.CascadeClassifier(cv2.data.haarcascades+'haarcascade_profileface.xml')
res={}
for f in sorted(os.listdir(RAW)):
    n=f[:-4]
    im=ImageOps.exif_transpose(Image.open(os.path.join(RAW,f))).convert('RGB')
    W,H=im.size
    s=1600/max(W,H)
    if s<1: im=im.resize((round(W*s),round(H*s)),Image.LANCZOS)
    im.save(os.path.join(OUT,n+'.jpg'),quality=80,optimize=True,progressive=True)
    a=np.array(im)[:,:,::-1]; h,w=a.shape[:2]
    g=cv2.cvtColor(a,cv2.COLOR_BGR2GRAY)
    faces=list(casc.detectMultiScale(g,1.1,6,minSize=(int(w*0.025),int(w*0.025))))
    faces+=list(prof.detectMultiScale(g,1.1,7,minSize=(int(w*0.03),int(w*0.03))))
    sal=cv2.saliency.StaticSaliencyFineGrained_create()
    ok,sm=sal.computeSaliency(a); sm=(sm*255).astype('uint8') if sm.max()<=1 else sm.astype('uint8')
    sm=cv2.GaussianBlur(sm,(0,0),w/60)
    _,th=cv2.threshold(sm,0,255,cv2.THRESH_BINARY+cv2.THRESH_OTSU)
    cnt,lab,stats,cent=cv2.connectedComponentsWithStats(th)
    if cnt>1:
        # strongest region: sum of saliency within component
        best=max(range(1,cnt),key=lambda i: sm[lab==i].sum())
        sx,sy=cent[best]
    else: sx,sy=w/2,h/2
    if faces:
        # weight by area; keep the group: use bbox of all faces
        xs=[x for x,y,fw,fh in faces]+[x+fw for x,y,fw,fh in faces]; ys=[y for x,y,fw,fh in faces]+[y+fh for x,y,fw,fh in faces]
        fx=(min(xs)+max(xs))/2; fy=(min(ys)+max(ys))/2
        group_w=(max(xs)-min(xs))/w
        method='faces'
        cropfrac=(h*390/844)/w
        if group_w>cropfrac*0.9:
            x,y,fw,fh=max(faces,key=lambda r:r[2]*r[3])
            fx,fy=x+fw/2,y+fh/2; method='largest face'
    else:
        fx,fy,group_w,method=sx,sy,0,'saliency'
    # mean luminance top band & bottom band (for scrim strength)
    lum=cv2.cvtColor(a,cv2.COLOR_BGR2LAB)[:,:,0]
    res[n]={k:(float(v) if hasattr(v,'item') else v) for k,v in {'w':w,'h':h,'fx':round(fx/w*100,1),'fy':round(fy/h*100,1),'method':method,'faces':len(faces),'group_w':round(group_w,2),
            'lum_top':int(lum[:h//5].mean()),'lum_bottom':int(lum[-h//4:].mean()),'kb':os.path.getsize(os.path.join(OUT,n+'.jpg'))//1024}.items()}
    print(n,res[n])
json.dump(res,open(sys.argv[3],'w'),indent=1)
