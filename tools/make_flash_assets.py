#!/usr/bin/env python3
"""Memotong aset mini game "Hitung Kilat" dari gambar referensi.

Pemakaian:
    python3 tools/make_flash_assets.py <gambar_referensi.png>

Hasil (assets/flash/):
    bg_flash.jpg     latar + papan judul + bingkai pasir; teks dinamis (instruksi, angka
                     waktu, bintang, koin, "Ronde ...") , kerang, tombol panah / BICARA
                     sudah dihapus (diisi lewat kode)
    btn_peta.png, btn_cek.png, btn_tutup.png   tombol (latar transparan)
    shell.png        satu kerang (latar transparan)
Semua koordinat memakai piksel gambar referensi 1672 x 941.
"""
import sys
import os
import numpy as np
import cv2
from PIL import Image, ImageDraw

SRC = sys.argv[1] if len(sys.argv) > 1 else "ref.png"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "flash")
os.makedirs(OUT, exist_ok=True)

ref = Image.open(SRC).convert("RGB")
W, H = ref.size
assert (W, H) == (1672, 941), "gambar referensi harus 1672x941, bukan %dx%d" % (W, H)
img = np.array(ref)

BUTTONS = {
    "peta":  (26, 26, 243, 111),
    "cek":   (500, 784, 853, 897),
    "tutup": (892, 784, 1170, 897),
}
# (kotak, kolom contoh kiri, kolom contoh kanan)
TEXT_AREAS = {
    "banner": ((336, 126, 1338, 170), (326, 334), (1340, 1346)),
    "timer":  ((494, 205, 580, 268), (486, 491), (572, 580)),
    "stars":  ((1380, 45, 1465, 92), (1377, 1381), (1466, 1470)),
    "coins":  ((1533, 45, 1628, 92), (1531, 1533), (1630, 1634)),
    "round":  ((715, 716, 955, 760), (700, 708), (958, 968)),
}
# tombol bawaan gambar yang tidak dipakai di mini game ini (dihapus dengan inpainting)
REMOVE_BOXES = [(14, 760, 336, 915), (1320, 772, 1660, 910)]
# kerang contoh untuk sprite (kotak longgar di sekitar satu kerang)
SHELL_BOX = (1000, 470, 1145, 600)
BOARD = (240, 285, 1445, 690)   # bagian dalam papan pasir (tempat kerang berserakan)


def pill_mask(box, inset=1, ss=4):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    m = Image.new("L", (w * ss, h * ss), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle((inset * ss, inset * ss, (w - inset) * ss - 1, (h - inset) * ss - 1),
                        radius=(h - 2 * inset) * ss // 2, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def erase_text(arr, box, left, right):
    x0, y0, x1, y1 = box
    out = arr.copy()
    lc = arr[y0:y1, left[0]:left[1]].astype(np.float32).mean(axis=1)
    rc = arr[y0:y1, right[0]:right[1]].astype(np.float32).mean(axis=1)
    t = np.linspace(0.0, 1.0, x1 - x0, dtype=np.float32)[None, :, None]
    fill = lc[:, None, :] * (1.0 - t) + rc[:, None, :] * t
    out[y0:y1, x0:x1] = np.clip(fill, 0, 255).astype(np.uint8)
    return out


def shell_mask(arr):
    """Piksel kerang merah muda: merah jauh lebih tinggi daripada hijau (pasir: r-g kecil),
    dan biru tidak lebih rendah dari hijau (bintang laut keemasan: biru jauh di bawah hijau)."""
    a = arr.astype(np.int32)
    return (((a[..., 0] - a[..., 1]) > 38) & (a[..., 2] >= a[..., 1] - 8)).astype(np.uint8) * 255


bg = img.copy()

# 1) hapus teks dinamis
for key, (box, left, right) in TEXT_AREAS.items():
    bg = erase_text(bg, box, left, right)

# 2) hapus kerang dari papan (inpainting di atas topeng yang diperlebar agar bayangan ikut hilang)
bx0, by0, bx1, by1 = BOARD
region = np.ascontiguousarray(bg[by0:by1, bx0:bx1])
m = shell_mask(region)
m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
n, lab, stats, _ = cv2.connectedComponentsWithStats(m, 8)
keep = np.zeros_like(m)
for i in range(1, n):
    if stats[i, cv2.CC_STAT_AREA] > 600:      # abaikan bintik kecil
        keep[lab == i] = 255
m = cv2.dilate(keep, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (37, 37)))
bg[by0:by1, bx0:bx1] = cv2.inpaint(region, m, 9, cv2.INPAINT_TELEA)

# 3) hapus tombol panah & BICARA: inpainting memakai piksel di sekitarnya
full = np.ascontiguousarray(bg)
mask = np.zeros(full.shape[:2], np.uint8)
for (x0, y0, x1, y1) in REMOVE_BOXES:
    cv2.rectangle(mask, (x0, y0), (x1, y1), 255, -1)
inp = cv2.inpaint(full, mask, 15, cv2.INPAINT_TELEA)
# haluskan area hasil inpainting (menyamarkan bercak), tepi dipudarkan supaya menyatu
blur = cv2.GaussianBlur(inp, (0, 0), 9)
soft = cv2.GaussianBlur(cv2.dilate(mask, np.ones((25, 25), np.uint8)), (0, 0), 14).astype(np.float32)[..., None] / 255.0
bg = (inp * (1 - soft) + blur * soft).astype(np.uint8)
bg = np.clip(bg, 0, 255).astype(np.uint8)

# 4) tombol sebagai sprite transparan (diambil dari gambar asli)
for name, box in BUTTONS.items():
    x0, y0, x1, y1 = box
    crop = Image.fromarray(img[y0:y1, x0:x1]).convert("RGBA")
    crop.putalpha(pill_mask(box))
    crop.save(os.path.join(OUT, "btn_%s.png" % name))

# 5) sprite kerang
sx0, sy0, sx1, sy1 = SHELL_BOX
crop = img[sy0:sy1, sx0:sx1]
sm = shell_mask(crop)
sm = cv2.morphologyEx(sm, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
n, lab, stats, _ = cv2.connectedComponentsWithStats(sm, 8)
big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
sm = (lab == big).astype(np.uint8) * 255
# isi lubang (bagian terang di dalam kerang)
ff = sm.copy()
h, w = ff.shape
ffm = np.zeros((h + 2, w + 2), np.uint8)
cv2.floodFill(ff, ffm, (0, 0), 255)
sm = sm | cv2.bitwise_not(ff)
sm = cv2.GaussianBlur(sm, (3, 3), 0)
ys, xs = np.where(sm > 10)
pad = 2
x0, x1 = max(xs.min() - pad, 0), min(xs.max() + pad + 1, w)
y0, y1 = max(ys.min() - pad, 0), min(ys.max() + pad + 1, h)
rgba = np.dstack([crop, sm])[y0:y1, x0:x1]
Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "shell.png"))
print("kerang:", rgba.shape[1], "x", rgba.shape[0])

Image.fromarray(bg).save(os.path.join(OUT, "bg_flash.jpg"), quality=93)
print("selesai ->", os.path.normpath(OUT))
