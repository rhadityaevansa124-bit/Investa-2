import numpy as np, pickle, json, math
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
atlas=pickle.load(open('atlas.pkl','rb'))
OLD={ # SKINS lama (px sprite lama), ukuran gambar, tinggi gambar saat digambar
 'boy':dict(file='boy_idle',draw_h=175.0,eye=(110,123),gap=47.0,head_top=(100,8),head_w=165.0,neck=(98,178),chest=(92,208)),
 'girl':dict(file='girl',draw_h=170.0,eye=(133,100),gap=47.0,head_top=(125,10),head_w=165.0,neck=(120,160),chest=(118,188)),
 'explorer':dict(file='explorer',draw_h=175.0,eye=(123,105),gap=36.0,head_top=(122,8),head_w=150.0,neck=(118,150),chest=(104,178)),
}
def detect_eyes(f):
    img=np.array(f['img']).astype(np.float32)
    a=img[...,3]; lum=img[...,:3].mean(2)
    mx0,my0,mx1,my1=f['mainbox']; mh=my1-my0
    reg=np.zeros(a.shape,bool); reg[my0:my0+int(mh*0.45),mx0:mx1]=True
    D=(lum<48)&(a>200)&reg
    lab,k=ndi.label(D)
    blobs=[]
    solid=a>200
    for i,sl in enumerate(ndi.find_objects(lab),1):
        ar=(lab[sl]==i).sum(); h=sl[0].stop-sl[0].start; w=sl[1].stop-sl[1].start
        if ar<25 or ar>600 or h<6 or w<4 or h/w>3.2 or w/h>2.5: continue
        cy,cx=ndi.center_of_mass(lab==i)
        ring=ndi.binary_dilation(lab==i,iterations=4)&~(lab==i)
        if (~solid[ring]).mean()>0.05: continue   # menyentuh tepi karakter = bukan mata
        # lingkaran sekitar harus dominan terang (kulit) -> bukan garis
        blobs.append((cx,cy,ar))
    return blobs
def pack(frames,W=1024):
    x=y=rowh=0; pos=[]
    for f in frames:
        w,h=f['img'].size
        if x+w+2>W: x=0;y+=rowh+2;rowh=0
        pos.append((x,y)); x+=w+2; rowh=max(rowh,h)
    return pos,y+rowh+2
out={}
dbg=[]
for char,frames in atlas.items():
    o=OLD[char]
    old=Image.open(f'/home/claude/v4/investakidz/assets/sprites/{o["file"]}.png').convert('RGBA'); oa=np.array(old)[...,3]
    ys,xs=np.where(oa>128); ob=(xs.min(),ys.min(),xs.max()+1,ys.max()+1); oh_full=old.size[1]
    idle0=[f for f in frames if f['anim']=='idle'][0]
    mb=idle0['mainbox']; nsx=(mb[2]-mb[0])/(ob[2]-ob[0]); nsy=(mb[3]-mb[1])/(ob[3]-ob[1])
    def mp(p): return ((p[0]-ob[0])*nsx+mb[0],(p[1]-ob[1])*nsy+mb[1])
    k_old=o['draw_h']/oh_full
    k=(ob[3]-ob[1])*k_old/(mb[3]-mb[1])   # px frame baru -> px layar
    lm={n:mp(o[n]) for n in('eye','head_top','neck','chest')}
    dneck=(lm['neck'][0]-lm['head_top'][0],lm['neck'][1]-lm['head_top'][1])
    dchest=(lm['chest'][0]-lm['head_top'][0],lm['chest'][1]-lm['head_top'][1])
    deye=(lm['eye'][0]-lm['head_top'][0],lm['eye'][1]-lm['head_top'][1])
    gap_new=o['gap']*nsx
    pos,H=pack(frames)
    at=Image.new('RGBA',(1024,H),(0,0,0,0))
    data={}
    for f,(px,py) in zip(frames,pos):
        at.alpha_composite(f['img'],(px,py))
        blobs=detect_eyes(f)
        hx,hy=f['head']
        mbx0,mby0,mbx1,mby1=f['mainbox']
        lying=(mbx1-mbx0)>1.05*(mby1-mby0)
        back=(f['anim']=='turn' and ((char=='boy' and f['idx']>=3) or (char=='girl' and f['idx']>=3) or (char=='explorer' and f['idx']>=3)))
        if len(blobs)>=2:
            blobs=sorted(blobs,key=lambda b:-b[2])[:2]
            ex=(blobs[0][0]+blobs[1][0])/2; ey=(blobs[0][1]+blobs[1][1])/2; gap=abs(blobs[0][0]-blobs[1][0])
            gap=max(gap,gap_new*0.35)
        elif len(blobs)==1 and f['anim'] in ('walk','run'):
            g=gap_new*0.5; ex=blobs[0][0]-g*0.5; ey=blobs[0][1]; gap=g
        else:
            ex=hx+deye[0]; ey=hy+deye[1]; gap=gap_new
        cx,foot=f['cx'],f['foot']
        rel=lambda x,y:(round(x-cx,1),round(y-foot,1))
        d=dict(r=(px,py,f['img'].width,f['img'].height),o=(round(-cx,1),round(-foot,1)),
               ht=rel(hx,hy),eye=rel(ex,ey),gap=round(gap,1),
               neck=rel(hx+dneck[0],hy+dneck[1]),chest=rel(hx+dchest[0],hy+dchest[1]),
               face=0 if (back or lying) else 1,acc=0 if lying else 1)
        data.setdefault(f['anim'],[]).append(d)
        dbg.append((char,f,d,ex,ey,hx,hy,len(blobs)))
    out[char]=dict(k=round(k,4),tex=f'anim_{char}',w=1024,h=H,head_w=round(o['head_w']*nsx,1),anims=data)
    at.save(f'/home/claude/work/anim_{char}.png',optimize=True)
    print(char,'atlas',at.size,'k',round(k,3))
pickle.dump(out,open('export.pkl','wb'))
# debug: gambar landmark
import random
sel=[d for d in dbg if d[1]['anim'] in('idle','walk','run','jump','hurt')]
tiles=[]
for char,f,d,ex,ey,hx,hy,nb in sel:
    im=f['img'].copy().convert('RGBA'); bg=Image.new('RGBA',im.size,(120,190,120,255)); bg.alpha_composite(im)
    dr=ImageDraw.Draw(bg)
    dr.ellipse([ex-3,ey-3,ex+3,ey+3],outline=(255,0,0,255),width=2)
    dr.ellipse([hx-3,hy-3,hx+3,hy+3],outline=(0,0,255,255),width=2)
    bg=bg.resize((im.width*1,im.height*1)); tiles.append((bg,f'{char[:1]}{f["anim"][:2]}{f["idx"]}:{nb}'))
W=1500;x=y=0;rh=0;cv=Image.new('RGBA',(W,1800),(255,255,255,255));dd=ImageDraw.Draw(cv)
for t,l in tiles:
    if x+t.width>W: x=0;y+=rh+12;rh=0
    cv.alpha_composite(t,(x,y+10)); dd.text((x,y),l,fill=(0,0,0,255)); x+=t.width+6; rh=max(rh,t.height)
cv.crop((0,0,W,y+rh+14)).save('/tmp/dbg_lm.png')
