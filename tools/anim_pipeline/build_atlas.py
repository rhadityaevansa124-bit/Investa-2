import numpy as np, pickle, json, math
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
arrs,allr=pickle.load(open('seg.pkl','rb'))
SRC={'boy':'kids','girl':'kids','explorer':'explorer'}
PAD=2
def frame_mask(char,anim,idx,fr,a,others_mask):
    x0,y0,x1,y1=fr['box']; ox,oy=fr['off']
    m=np.zeros(a.shape[:2],bool); mm=fr['m']; m[oy:oy+mm.shape[0],ox:ox+mm.shape[1]]=mm
    # buang bayangan semi-transparan (sheet anak): hanya piksel pekat dianggap badan
    if SRC[char]=='kids':
        solid=m&(a[...,3]>200)
        m=ndi.binary_dilation(solid,iterations=2)&(a[...,3]>8)
        m=m|(solid)
    lab,k=ndi.label(m)
    if k==0: return m
    sizes=ndi.sum(m,lab,range(1,k+1)); main=int(np.argmax(sizes))+1
    mainm=lab==main
    # buang serpihan tetangga yang menempel tipis: buka (opening) lalu rekonstruksi dari inti terbesar
    core=ndi.binary_opening(mainm,iterations=3)
    cl,ck=ndi.label(core)
    if ck>0:
        cs=ndi.sum(core,cl,range(1,ck+1)); big=cl==(int(np.argmax(cs))+1)
        mainm=ndi.binary_dilation(big,iterations=7)&mainm
    ys=np.where(mainm.any(1))[0]; main_bot=ys.max()
    keep=mainm.copy()
    near_other=ndi.binary_dilation(others_mask,iterations=3)
    for i in range(1,k+1):
        if i==main: continue
        cm=lab==i; ar=sizes[i-1]
        if ar<40: continue
        cy=np.where(cm.any(1))[0]
        if ar<900 and (cm&near_other).any(): continue          # serpihan tetangga
        if anim in('jump',) and cy.min()>main_bot-40 and ar<3500: continue  # debu/bayangan di kaki
        cxs=np.where(cm.any(0))[0]; mxs=np.where(mainm.any(0))[0]; mys=np.where(mainm.any(1))[0]
        outside=(cxs.min()<mxs.min()-2) or (cxs.max()>mxs.max()+2)
        if ar<1500 and outside and (cy.min()+cy.max())/2>mys.min()+0.45*(mys.max()-mys.min()): continue  # serpihan mencuat di sisi badan
        keep|=cm
    return keep
def build():
    atlas={}; meta={}
    for char,anims in {c:allr[SRC[c]][c] for c in SRC}.items():
        a=arrs[SRC[char]]
        frames=[]  # (anim,idx,img,info)
        # peta semua mask lain per region untuk deteksi serpihan
        for anim,frs in anims.items():
            for i,fr in enumerate(frs):
                others=np.zeros(a.shape[:2],bool)
                for j,fo in enumerate(frs):
                    if j==i: continue
                    x0,y0=fo['off']; mm=fo['m']; others[y0:y0+mm.shape[0],x0:x0+mm.shape[1]]|=mm
                keep=frame_mask(char,anim,i,fr,a,others)
                ys,xs=np.where(keep)
                bx0,by0,bx1,by1=xs.min(),ys.min(),xs.max()+1,ys.max()+1
                c=a[by0-PAD:by1+PAD,bx0-PAD:bx1+PAD].copy()
                kk=ndi.binary_dilation(keep,iterations=1)[by0-PAD:by1+PAD,bx0-PAD:bx1+PAD]
                c[...,3]*=kk
                img=Image.fromarray(c.clip(0,255).astype(np.uint8),'RGBA')
                # badan utama untuk jangkar
                lab,k=ndi.label(keep); sizes=ndi.sum(keep,lab,range(1,k+1)); main=lab==(int(np.argmax(sizes))+1)
                my,mx=np.where(main)
                foot=my.max()+1; cx=float(mx.mean())
                top=my.min(); head_x=float(mx[my<top+6].mean())
                frames.append(dict(anim=anim,idx=i,img=img,
                    ox=bx0-PAD,oy=by0-PAD,  # posisi pojok kiri-atas crop di sheet
                    foot=foot-(by0-PAD),cx=cx-(bx0-PAD),
                    head=(head_x-(bx0-PAD),top-(by0-PAD)),
                    bw=int(bx1-bx0),bh=int(by1-by0),
                    mainbox=(int(mx.min()-(bx0-PAD)),int(my.min()-(by0-PAD)),int(mx.max()+1-(bx0-PAD)),int(my.max()+1-(by0-PAD)))))
        atlas[char]=frames
    return atlas
if __name__=='__main__':
    atlas=build()
    pickle.dump(atlas,open('atlas.pkl','wb'))
    for c,fr in atlas.items(): print(c,len(fr),sum(f['img'].width*f['img'].height for f in fr))
