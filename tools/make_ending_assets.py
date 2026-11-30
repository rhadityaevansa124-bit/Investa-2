#!/usr/bin/env python3
"""Memotong assets/ending_screen.png menjadi lapisan untuk animasi layar ending.

Hasil (assets/ending/):
  btn_again.png   - tombol "Main Lagi" (RGBA, tepi halus)
  btn_menu.png    - tombol "Menu Utama" (RGBA)
  bg_clean.png    - gambar ending tanpa anak utama (diisi inpaint); sprite hero menutupinya
  hero.png        - anak utama + piala (dipotong dengan rembg)
  girl_l / exp_l / girl_r / exp_r.png - teman-teman (potongan persegi, tepi memudar)
Semua lapisan menempel persis di atas assets/ending_screen.png (koordinat gambar 1672x941).
Jalankan: python3 tools/make_ending_assets.py
"""
import os
import numpy as np
import cv2
from PIL import Image

SRC = "assets/ending_screen.png"
OUT = "assets/ending"
os.makedirs(OUT, exist_ok=True)

src = Image.open(SRC).convert("RGB")
im = np.array(src)
H, W, _ = im.shape

# kotak tombol dalam piksel gambar (x0, y0, x1, y1)
BUTTONS = {
    "btn_again": (477, 797, 827, 919),
    "btn_menu": (846, 797, 1194, 919),
}


def pill_mask(box, shrink=0):
    x0, y0, x1, y1 = box
    x0 += shrink; y0 += shrink; x1 -= shrink; y1 -= shrink
    h = y1 - y0
    r = h // 2
    m = np.zeros((H, W), np.uint8)
    cv2.rectangle(m, (x0 + r, y0), (x1 - r, y1), 255, -1)
    cv2.circle(m, (x0 + r, y0 + r), r, 255, -1)
    cv2.circle(m, (x1 - r, y0 + r), r, 255, -1)
    return m


# ---- sprite tombol (RGBA) ----
for name, box in BUTTONS.items():
    x0, y0, x1, y1 = box
    m = pill_mask(box)
    m = cv2.GaussianBlur(m, (0, 0), 1.0)
    rgba = np.dstack([im, m])[y0:y1, x0:x1]
    Image.fromarray(rgba, "RGBA").save(f"{OUT}/{name}.png")
    print(name, rgba.shape[1], "x", rgba.shape[0])
print("ok")


# ---- karakter (butuh: pip install rembg onnxruntime) ----
# Dipotong per karakter dari gambar asli. Dipakai sebagai lapisan yang hanya
# membesar (scale >= 1) dari kaki, jadi selalu menutupi gambar aslinya.
CHARS = {
    # hanya karakter utama (potongan teman dibuat di cut_friends)
    "hero": (520, 300, 890, 705),
}


def cut_characters():
    from rembg import remove, new_session
    sess = new_session("isnet-anime")
    sc = 1672 / 1456
    meta = {}
    for name, b in CHARS.items():
        bb = [int(v * sc) for v in b]
        bb[2] = min(bb[2], W)
        bb[3] = min(bb[3], H)
        crop = src.crop(tuple(bb))
        cut = np.array(remove(crop, session=sess))
        a = cut[..., 3]
        binm = (a > 140).astype(np.uint8)
        n, lab, stats, _ = cv2.connectedComponentsWithStats(binm, 8)
        if n > 1:
            # komponen terbesar saja (buang potongan tetangga)
            big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
            binm = (lab == big).astype(np.uint8)
        binm = cv2.morphologyEx(binm, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
        sil = binm.copy()                                      # siluet asli
        halo = cv2.dilate(binm, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))   # sprite 4 px lebih besar
        alpha = cv2.GaussianBlur(halo * 255, (0, 0), 1.0)
        rgb = np.array(crop)
        rgba = np.dstack([rgb, alpha])
        ys, xs = np.where(alpha > 8)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        if name == "hero":
            y1 = min(y1, 797 - bb[1])   # berhenti tepat di atas tombol
            # latar tanpa hero: siluet + 2 px diisi inpaint (tertutup sprite saat diam,
            # dan hanya tampak sebagai pita tipis saat hero melompat)
            full = np.zeros((H, W), np.uint8)
            full[bb[1]:bb[1] + sil.shape[0], bb[0]:bb[0] + sil.shape[1]] = sil
            full[797:, :] = 0
            full = cv2.dilate(full, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
            clean = cv2.inpaint(im, full, 7, cv2.INPAINT_TELEA)
            Image.fromarray(clean).save(f"{OUT}/bg_clean.png", optimize=True)
        rgba = rgba[y0:y1, x0:x1]
        Image.fromarray(rgba, "RGBA").save(f"{OUT}/{name}.png")
        meta[name] = (bb[0] + int(x0), bb[1] + int(y0), rgba.shape[1], rgba.shape[0])
        print(name, meta[name])
    return meta

# Teman-teman: potongan persegi dari gambar asli dengan tepi kiri/kanan/atas memudar.
# Hanya dibesarkan sangat tipis dari kaki, sehingga tidak terlihat ada "bayangan ganda".
FRIENDS = {
    "girl_l": (0, 455, 285, 835),
    "exp_l": (225, 520, 485, 820),
    "girl_r": (1228, 545, 1445, 815),
    "exp_r": (1420, 500, 1672, 815),
}


def cut_friends(feather=22):
    for name, (x0, y0, x1, y1) in FRIENDS.items():
        crop = np.array(src.crop((x0, y0, x1, y1)))
        h, w = crop.shape[:2]
        m = np.ones((h, w), np.float32)
        ramp_x = np.minimum(np.arange(w), np.arange(w)[::-1]) / float(feather)
        ramp_y = np.arange(h) / float(feather)           # hanya tepi atas; bawah tidak memudar
        # tepi yang menempel ke batas gambar tidak perlu memudar
        if x0 == 0:   # menempel ke tepi kiri gambar: tidak perlu memudar di sisi itu
            ramp_x = np.clip(np.arange(w)[::-1] / float(feather), 0, 1)
        if x1 >= W:   # menempel ke tepi kanan gambar
            ramp_x = np.clip(np.arange(w) / float(feather), 0, 1)
        m = np.minimum(m, np.clip(ramp_x, 0, 1)[None, :])
        m = np.minimum(m, np.clip(ramp_y, 0, 1)[:, None])
        m = m * m * (3 - 2 * m)
        rgba = np.dstack([crop, (m * 255).astype(np.uint8)])
        Image.fromarray(rgba, "RGBA").save(f"{OUT}/{name}.png")
        print(name, (x0, y0, w, h))


if os.environ.get("CUT_CHARS", "1") == "1":
    try:
        META = cut_characters()
        cut_friends()
    except Exception as e:  # rembg tidak terpasang
        print("lewati karakter:", e)
