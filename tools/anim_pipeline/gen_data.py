import pickle
out=pickle.load(open('/home/claude/work/export.pkl','rb'))
OLDKA={'boy':175.0/320.0,'girl':170.0/303.0,'explorer':175.0/297.0}
OLDH={'boy':320.0,'girl':303.0,'explorer':297.0}
L=['extends RefCounted',
'## Data frame animasi karakter (dibuat otomatis oleh tools/build_anim.py dari sprite sheet).',
'## r = kotak frame di atlas, o = pojok kiri-atas gambar relatif titik pijak (tengah-bawah kaki, px frame),',
'## ht/eye/neck/chest = titik kepala/mata/leher/dada relatif titik pijak (untuk aksesoris Toko),',
'## k = skala px frame -> layar, ka = skala lama (px sprite lama) yang dipakai gambar aksesoris.','','const CHARS := {']
def v(p): return f'Vector2({p[0]}, {p[1]})'
for ch,d in out.items():
    L.append(f'\t"{ch}": {{"tex": "{d["tex"]}", "k": {d["k"]}, "ka": {round(OLDKA[ch],5)}, "old_h": {OLDH[ch]}, "head_w": {d["head_w"]}, "anims": {{')
    for an,frs in d['anims'].items():
        L.append(f'\t\t"{an}": [')
        for f in frs:
            r=f['r']
            L.append(f'\t\t\t{{"r": Rect2({r[0]}, {r[1]}, {r[2]}, {r[3]}), "o": {v(f["o"])}, "ht": {v(f["ht"])}, "eye": {v(f["eye"])}, "gap": {f["gap"]}, "neck": {v(f["neck"])}, "chest": {v(f["chest"])}, "face": {f["face"]}, "acc": {f["acc"]}}},')
        L.append('\t\t],')
    L.append('\t}},')
L.append('}')
open('/home/claude/work/anim_data.gd','w').write('\n'.join(L)+'\n')
