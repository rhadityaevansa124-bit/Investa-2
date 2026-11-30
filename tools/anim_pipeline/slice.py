import numpy as np, json, sys
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

def load_rgba(path, black_bg):
    im=Image.open(path).convert('RGBA'); a=np.array(im).astype(np.float32)
    if black_bg:
        mx=a[...,:3].max(2)
        alpha=np.clip((mx-14)/(48-14),0,1)
        solid=ndi.binary_fill_holes(mx>30)
        alpha=np.where(solid,np.maximum(alpha,1.0)*0+1.0,alpha)  # isi lubang di dalam karakter
        # tepi: gunakan ramp agar anti-alias halus
        edge=ndi.binary_dilation(solid,iterations=1)&~solid
        alpha=np.where(edge,np.clip((mx-14)/(48-14),0,1),alpha)
        a[...,3]=alpha*255
    return a

def find_pills(a, mask_th=60):
    mask=a[...,3]>mask_th
    lab,n=ndi.label(mask)
    pills=[]
    for i,sl in enumerate(ndi.find_objects(lab),1):
        h=sl[0].stop-sl[0].start; w=sl[1].stop-sl[1].start
        m=lab[sl]==i
        if h<50 and w>60 and w/h>1.8 and m.sum()>1200:
            rgb=a[sl][...,:3][m]
            if rgb[:,2].mean()>rgb[:,0].mean()+40:
                pills.append((sl[0].start,sl[1].start,sl[0].stop,sl[1].stop,i))
    return lab,pills

def main(path,black,names_rows,counts):
    a=load_rgba(path,black)
    lab,pills=find_pills(a)
    # urutkan: baris (y dikelompokkan) lalu x
    pills.sort(key=lambda p:(round(p[0]/80),p[1]))
    print(len(pills),'pill'); 
    for p in pills: print(p)
    return a,lab,pills
if __name__=='__main__':
    main('sheet_kids.png',False,None,None)
    main('sheet_explorer.png',True,None,None)
