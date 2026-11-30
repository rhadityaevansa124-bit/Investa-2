#!/usr/bin/env python3
"""Memotong aset mini game "Isi Keranjang" dari gambar referensi.

Pemakaian:
    python3 tools/make_basket_assets.py <gambar_referensi.png>

Hasil (assets/basket/):
    bg_basket.jpg   latar + bingkai + papan + keranjang; teks dinamis (soal, target,
                    skor bintang, timer) dan tombol sudah dihapus
    btn_peta.png, btn_tambah.png, btn_kurang.png, btn_cek.png, btn_tutup.png
    cloth.png       kain kotak-kotak di depan keranjang (digambar DI ATAS apel)
Semua koordinat memakai piksel gambar referensi 1672 x 941.
"""
import sys
import os
import numpy as np
import cv2
from PIL import Image, ImageDraw

SRC = sys.argv[1] if len(sys.argv) > 1 else "ref.png"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "basket")
os.makedirs(OUT, exist_ok=True)

ref = Image.open(SRC).convert("RGB")
W, H = ref.size
assert (W, H) == (1672, 941), "gambar referensi harus 1672x941, bukan %dx%d" % (W, H)
img = np.array(ref)

# ---------- koordinat (x0, y0, x1, y1) ----------
BUTTONS = {
    "peta":   (25, 27, 268, 122),
    "tambah": (175, 742, 512, 868),
    "kurang": (538, 742, 860, 868),
    "cek":    (888, 742, 1188, 868),
    "tutup":  (1218, 742, 1532, 868),
}
# area teks yang harus dihapus dari latar (diisi ulang lewat kode):
# (kotak, kolom contoh kiri, kolom contoh kanan) - tiap baris diisi dengan
# gradasi dari warna kolom kiri ke kolom kanan.
TEXT_AREAS = {
    "stars":  ((1348, 48, 1450, 100), (1341, 1346), (1452, 1458)),
    "timer":  ((1562, 46, 1634, 101), (1634, 1638), (1634, 1638)),
    "banner": ((262, 168, 1412, 220), (246, 258), (1418, 1432)),
    "target": ((463, 468, 608, 610), (452, 460), (610, 618)),
}


def pill_mask(box, inset=1, ss=4):
    """Topeng pil (sudut membulat penuh) dengan tepi halus."""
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
    lc = arr[y0:y1, left[0]:left[1]].astype(np.float32).mean(axis=1)    # (h, 3)
    rc = arr[y0:y1, right[0]:right[1]].astype(np.float32).mean(axis=1)
    t = np.linspace(0.0, 1.0, x1 - x0, dtype=np.float32)[None, :, None]
    fill = lc[:, None, :] * (1.0 - t) + rc[:, None, :] * t
    out[y0:y1, x0:x1] = np.clip(fill, 0, 255).astype(np.uint8)
    return out


bg = img.copy()

# 1) hapus teks dinamis
for key, (box, left, right) in TEXT_AREAS.items():
    bg = erase_text(bg, box, left, right)

# 2) simpan tombol sebagai sprite berlatar transparan
for name, box in BUTTONS.items():
    x0, y0, x1, y1 = box
    crop = Image.fromarray(img[y0:y1, x0:x1]).convert("RGBA")
    crop.putalpha(pill_mask(box))
    crop.save(os.path.join(OUT, "btn_%s.png" % name))

# 3) kain keranjang (digambar di atas apel)
CX0, CY0 = 700, 340
cx1, cy1 = 1290, 660
crop = img[CY0:cy1, CX0:cx1].astype(np.int32)
r, g, b = crop[..., 0], crop[..., 1], crop[..., 2]
cloth = ((b > 118) | ((g < 112) & (r > 150) & (b > 45))).astype(np.uint8) * 255
poly = np.zeros_like(cloth)
pts = np.array([(70, 100), (508, 92), (512, 132), (320, 236), (300, 236), (82, 142)], np.int32)
cv2.fillPoly(poly, [pts], 255)
cloth = cv2.bitwise_and(cloth, poly)
cloth = cv2.morphologyEx(cloth, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
# isi lubang kecil
ff = cloth.copy()
hh, ww = ff.shape
ffm = np.zeros((hh + 2, ww + 2), np.uint8)
cv2.floodFill(ff, ffm, (0, 0), 255)
cloth = cloth | cv2.bitwise_not(ff)
cloth = cv2.GaussianBlur(cloth, (3, 3), 0)
rgba = np.dstack([crop.astype(np.uint8), cloth])
Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "cloth.png"))
print("kain: offset (%d, %d), ukuran %dx%d" % (CX0, CY0, ww, hh))

# 4) simpan latar
Image.fromarray(bg).save(os.path.join(OUT, "bg_basket.jpg"), quality=93)
print("selesai ->", os.path.normpath(OUT))
