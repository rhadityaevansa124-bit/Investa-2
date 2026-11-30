"""Membuat potongan elemen UI + latar bersih untuk halaman Pilih Wilayah.

Jalankan dari akar proyek:   python3 tools/build_region_select_assets.py
Butuh: opencv-python, numpy.

Masukan : assets/region_select_modern.png (1672x941)
Keluaran: assets/regionselect/*.png  (kartu, judul, tombol kembali, penghitung, percikan, plate)
Setelah dijalankan, perbarui konstanta SLICES di scripts/region_select.gd dengan nilai yang dicetak.
Perkiraan batas elemen ada di dict ELEMS / SPARKS di bawah; ubah bila posisi gambar berubah.
"""
import cv2, numpy as np, json, os
import sys
SRC='assets/region_select_modern.png'
OUT=sys.argv[1] if len(sys.argv)>1 else 'assets/regionselect'
os.makedirs(OUT, exist_ok=True)
img = cv2.imread(SRC); H,W = img.shape[:2]

# (x0,y0,x1,y1) perkiraan batas luar elemen pada gambar 1672x941
ELEMS = {
 'card0':  ((101,203,458,815), (70,90,40)),
 'card1':  ((494,224,822,810), (70,90,40)),
 'card2':  ((858,224,1192,810), (70,90,40)),
 'card3':  ((1238,224,1568,810), (70,90,40)),
 'title':  ((492,16,1186,162), (14,14,12)),
 'back':   ((30,18,298,126), (14,14,12)),
 'counter':((1392,34,1642,120), (14,14,12)),
}

def grabcut(rect, margins):
    x0,y0,x1,y1 = rect; mx,mt,mb = margins
    rx0,ry0,rx1,ry1 = max(0,x0-mx), max(0,y0-mt), min(W,x1+mx), min(H,y1+mb)
    roi = img[ry0:ry1, rx0:rx1].copy()
    m = np.full(roi.shape[:2], cv2.GC_BGD, np.uint8)
    def sl(a,b,c,d): return (slice(max(0,b-ry0),d-ry0), slice(max(0,a-rx0),c-rx0))
    m[sl(x0-int(mx*.65),y0-int(mt*.8),x1+int(mx*.65),y1+int(mb*.6))] = cv2.GC_PR_BGD
    m[sl(x0-8,y0-8,x1+8,y1+8)] = cv2.GC_PR_FGD
    m[sl(x0+12,y0+12,x1-12,y1-12)] = cv2.GC_FGD
    bg = np.zeros((1,65)); fg = np.zeros((1,65))
    cv2.grabCut(roi, m, None, bg, fg, 6, cv2.GC_INIT_WITH_MASK)
    a = np.where((m==cv2.GC_FGD)|(m==cv2.GC_PR_FGD),255,0).astype(np.uint8)
    # bersihkan: ambil komponen terbesar, tutup lubang, haluskan tepi
    n,lab,st,_ = cv2.connectedComponentsWithStats(a)
    if n>2:
        k = 1+np.argmax(st[1:,cv2.CC_STAT_AREA]); a = np.where(lab==k,255,0).astype(np.uint8)
    inv = 255-a
    n,lab,st,_ = cv2.connectedComponentsWithStats(inv)
    for k in range(1,n):
        if st[k,cv2.CC_STAT_AREA] < 4000: a[lab==k]=255   # tambal lubang kecil
    a = cv2.morphologyEx(a, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(7,7)))
    a = cv2.morphologyEx(a, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))
    return (rx0,ry0,rx1,ry1), a

def spark_mask(box):
    x0,y0,x1,y1 = box
    roi = img[y0:y1,x0:x1].astype(int)
    b,g,r = roi[...,0],roi[...,1],roi[...,2]
    m = ((r>215)&(g>150)&(b<130)).astype(np.uint8)*255
    m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(7,7)))
    # buang komponen kecil
    n,lab,st,_ = cv2.connectedComponentsWithStats(m)
    out = np.zeros_like(m)
    for k in range(1,n):
        if st[k,cv2.CC_STAT_AREA] > 120: out[lab==k]=255
    full = np.zeros((H,W),np.uint8); full[y0:y1,x0:x1]=out
    return full

full_masks = {}
meta = {}
for name,(rect,mg) in ELEMS.items():
    box,a = grabcut(rect,mg)
    rx0,ry0,rx1,ry1 = box
    fm = np.zeros((H,W),np.uint8); fm[ry0:ry1,rx0:rx1]=a
    full_masks[name]=fm
SPARKS = {'spark_back':(304,8,356,80), 'spark_card':(60,140,150,215)}
for name,box in SPARKS.items():
    fm = spark_mask(box)
    full_masks[name]=fm


# ---- parameter halo per elemen: (dilate px, feather sigma) ----
HALO = {'card0':(24,11),'card1':(5,3),'card2':(5,3),'card3':(5,3),
        'title':(12,6),'back':(12,6),'counter':(10,5),'spark_back':(5,2.5),'spark_card':(5,2.5)}
alphas = {}
for name,fm in full_masks.items():
    r,sg = HALO[name]
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1))
    a = cv2.dilate(fm,k).astype(np.float32)/255.0
    a = cv2.GaussianBlur(a,(0,0),sg)
    # pastikan inti (mask asli) tetap 1
    a = np.maximum(a, cv2.GaussianBlur(fm.astype(np.float32)/255.0,(0,0),0.8))
    alphas[name]=a

for name,a in alphas.items():
    ys,xs = np.where(a>0.01)
    x0,x1 = max(0,xs.min()-1), min(W,xs.max()+2)
    y0,y1 = max(0,ys.min()-1), min(H,ys.max()+2)
    rgba = np.dstack([img[y0:y1,x0:x1], (a[y0:y1,x0:x1]*255).round().astype(np.uint8)])
    cv2.imwrite(f'{OUT}/{name}.png', rgba)
    meta[name]=[int(x0),int(y0),int(x1-x0),int(y1-y0)]

# ---- latar bersih: gradasi vertikal (langit -> padang) di area elemen ----
support = np.zeros((H,W),np.float32)
for a_ in alphas.values(): support = np.maximum(support,a_)
unknown = cv2.dilate((support>0.02).astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(11,11)))
unknown = cv2.morphologyEx(unknown, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_RECT,(75,1)))
unknown = cv2.morphologyEx(unknown, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_RECT,(1,25)))

src = cv2.GaussianBlur(img.astype(np.float32),(0,0),5)
fill = src.copy()
for x in range(W):
    col = unknown[:,x]
    y = 0
    while y < H:
        if col[y]:
            y0 = y
            while y < H and col[y]: y += 1
            y1 = y            # [y0,y1) tak dikenal
            ta = max(y0-1,0); tb = min(y1,H-1)
            ca, cb = src[ta,x], src[tb,x]
            n = y1-y0
            t = (np.arange(n,dtype=np.float32)+1)/(n+1)
            t = (t*t*(3-2*t))[:,None]          # smoothstep
            fill[y0:y1,x] = ca[None,:]*(1-t) + cb[None,:]*t
        else:
            y += 1
fill = cv2.GaussianBlur(fill,(0,0),sigmaX=110,sigmaY=6)
unk2 = cv2.dilate(unknown, cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(31,31)))
blend = cv2.GaussianBlur(unk2.astype(np.float32),(0,0),9)[...,None]
blend = np.clip(blend,0,1)
plate = img.astype(np.float32)*(1-blend) + fill*blend
rng = np.random.default_rng(1)
plate = np.clip(plate + rng.normal(0,1.0,plate.shape).astype(np.float32)*blend,0,255).astype(np.uint8)
cv2.imwrite(f'{OUT}/plate.png', plate)

print('Salin nilai ini ke konstanta SLICES di scripts/region_select.gd:')
for k,(x,y,w,h) in meta.items():
    print('\t"%s": Rect2(%d, %d, %d, %d),' % (k,x,y,w,h))
