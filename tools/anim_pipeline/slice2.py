import numpy as np, json
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from slice import load_rgba, find_pills

SPEC={
 'kids':dict(path='sheet_kids.png',black=False,
   rows=[('boy',['idle','walk','run']),('boy',['jump','turn','hurt','celebrate']),
         ('girl',['idle','walk','run']),('girl',['jump','turn','hurt','celebrate'])],
   counts={'boy':dict(idle=4,walk=5,run=3,jump=5,turn=5,hurt=3,celebrate=2),
           'girl':dict(idle=4,walk=5,run=3,jump=4,turn=4,hurt=3,celebrate=2)}),
 'explorer':dict(path='sheet_explorer.png',black=True,
   rows=[('explorer',['idle','walk','run']),('explorer',['jump','turn','hurt']),
         ('explorer',['celebrate','climb']),('explorer',['interact','wave'])],
   counts={'explorer':dict(idle=4,walk=5,run=5,jump=5,turn=5,hurt=4,celebrate=5,climb=5,interact=4,wave=6)}),
}

def split_groups(mask_sub, n):
    """kembalikan n label-grup (array label) dari mask_sub berdasarkan CC besar + lembah kolom"""
    lab,k=ndi.label(mask_sub)
    sizes=ndi.sum(mask_sub,lab,range(1,k+1))
    objs=ndi.find_objects(lab)
    big=[i+1 for i in range(k) if sizes[i]>1500]
    # grup awal = CC besar
    groups=[[i] for i in big]
    def bbox(g):
        x0=min(objs[i-1][1].start for i in g); x1=max(objs[i-1][1].stop for i in g)
        y0=min(objs[i-1][0].start for i in g); y1=max(objs[i-1][0].stop for i in g)
        return x0,y0,x1,y1
    # CC kecil -> grup dengan piksel terdekat (distance transform)
    dts=[]
    for g in groups:
        gm=np.isin(lab,g)
        dts.append(ndi.distance_transform_edt(~gm))
    for i in range(1,k+1):
        if i in big: continue
        if sizes[i-1]<25: continue
        pm=(lab==i)
        ds=[dt[pm].min() for dt in dts]
        best=int(np.argmin(ds))
        if ds[best]<70: groups[best].append(i)
    # gabungkan jika terlalu banyak (urut kiri->kanan, gabung yang paling berdekatan/tumpang tindih)
    def center(g): x0,y0,x1,y1=bbox(g); return (x0+x1)/2
    while len(groups)>n:
        groups.sort(key=center)
        gaps=[bbox(groups[i+1])[0]-bbox(groups[i])[2] for i in range(len(groups)-1)]
        j=int(np.argmin(gaps)); groups[j]=groups[j]+groups[j+1]; del groups[j+1]
    out=np.zeros(mask_sub.shape,np.int32)
    groups.sort(key=center)
    for gi,g in enumerate(groups,1):
        for i in g: out[lab==i]=gi
    # jika kurang: belah grup terlebar di lembah kolom
    while out.max()<n:
        ws=[(np.ptp(np.where((out==gi).any(0))[0]),gi) for gi in range(1,out.max()+1)]
        _,gi=max(ws)
        cols=np.where((out==gi).any(0))[0]; x0,x1=cols.min(),cols.max()
        prof=(out==gi).sum(0)[x0:x1+1].astype(float)
        prof=np.convolve(prof,np.ones(5)/5,'same')
        lo,hi=int(len(prof)*.3),int(len(prof)*.7)
        cut=x0+lo+int(np.argmin(prof[lo:hi]))
        sub=(out==gi)
        newlab=out.max()+1
        sub[:, :cut]=False
        out[sub]=newlab
        # relabel urut kiri->kanan
        ids=sorted(range(1,out.max()+1),key=lambda g:np.where((out==g).any(0))[0].mean())
        remap={g:i+1 for i,g in enumerate(ids)}
        o2=np.zeros_like(out)
        for g,i in remap.items(): o2[out==g]=i
        out=o2
    return out

def run(name,spec):
    a=load_rgba(spec['path'],spec['black'])
    lab,pills=find_pills(a)
    pills.sort(key=lambda p:(round(p[0]/80),p[1]))
    H,W=a.shape[:2]
    alpha=a[...,3]
    mask=alpha>(60 if spec["black"] else 200)
    for p in pills: mask[lab==p[4]]=False
    result={}
    idx=0
    rowtops=sorted(set(round(p[0]/80) for p in pills))
    for ri,(char,names) in enumerate(spec['rows']):
        row=pills[idx:idx+len(names)]; idx+=len(names)
        y0=max(0,row[0][0]-5)
        y1=(pills[idx][0]-5) if idx<len(pills) else H
        for ai,nm in enumerate(names):
            x0=max(0,row[ai][1]-20); x1=(row[ai+1][1]-20) if ai+1<len(row) else W
            n=spec['counts'][char][nm]
            sub=mask[y0:y1,x0:x1]
            g=split_groups(sub,n)
            frames=[]
            for gi in range(1,n+1):
                m=(g==gi)
                ys,xs=np.where(m)
                if len(ys)==0: print('KOSONG',char,nm,gi); continue
                frames.append(dict(m=m,box=(xs.min()+x0,ys.min()+y0,xs.max()+1+x0,ys.max()+1+y0),off=(x0,y0)))
            result.setdefault(char,{})[nm]=frames
            print(char,nm,n,[f['box'] for f in frames])
    return a,result

if __name__=='__main__':
    import pickle
    allr={}
    arrs={}
    for k,sp in SPEC.items():
        a,r=run(k,sp); arrs[k]=a; allr[k]=r
    pickle.dump((arrs,allr),open('seg.pkl','wb'))
