#!/usr/bin/env python3
"""Memotong aset mini game "Pecah Balon" dari gambar referensi.

Pemakaian:
    python3 tools/make_pop_assets.py <gambar_referensi.png>

Hasil (assets/pop/):
    bg_pop.jpg                latar + papan judul + bingkai; teks dinamis (instruksi, angka Target,
                              angka Pecah), balon, tombol Tutup / Bicara / X dan tombol Peta sudah
                              dihapus (digambar lewat kode)
    balloon_green/purple/red/blue.png   balon + simpul + tangkai, TANPA teks, latar transparan.
                              Semua berukuran 240 x 380 dengan pusat badan balon di (120, 105).
    btn_tutup.png, btn_bicara.png, btn_close.png   tombol (latar transparan)
Semua koordinat memakai piksel gambar referensi 1672 x 941. Tombol Peta memakai
assets/flash/btn_peta.png.
"""
import sys
import os
import numpy as np
import cv2
from PIL import Image, ImageDraw

SRC = sys.argv[1] if len(sys.argv) > 1 else "ref.png"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "pop")
os.makedirs(OUT, exist_ok=True)

ref = Image.open(SRC).convert("RGB")
assert ref.size == (1672, 941), "gambar referensi harus 1672x941, bukan %dx%d" % ref.size
im = np.array(ref)
bgr = cv2.cvtColor(im, cv2.COLOR_RGB2BGR)
hsv = cv2.cvtColor(im, cv2.COLOR_RGB2HSV).astype(int)
H, S, V = hsv[..., 0], hsv[..., 1], hsv[..., 2]
HH, WW = H.shape

# ---------------------------------------------------------------- konfigurasi
BALLOONS = {   # nama: (kotak awal GrabCut, fungsi warna hue OpenCV 0-179)
    "green":  ((300, 495, 510, 775),  lambda h: (h >= 45) & (h <= 75)),
    "purple": ((645, 430, 855, 705),  lambda h: (h >= 125) & (h <= 150)),
    "red":    ((900, 270, 1115, 555), lambda h: (h <= 6) | (h >= 172)),
    "blue":   ((1200, 395, 1410, 680), lambda h: (h >= 100) & (h <= 115)),
}
BUTTONS = {"tutup": (649, 786, 1023, 908), "bicara": (1394, 801, 1638, 901)}
CLOSE_C, CLOSE_R = (1515.5, 174.5), 63.5
# (kotak teks, kolom contoh kiri, kolom contoh kanan)
TEXT_AREAS = {
    "banner": ((622, 172, 1052, 244), (606, 616), (1056, 1066)),
    "target": ((451, 166, 516, 224), (444, 450), (518, 524)),
    "pecah":  ((1306, 166, 1414, 224), (1297, 1304), (1418, 1424)),
}
REMOVE_BOXES = [(18, 18, 266, 130)]
REMOVE_PILLS = [(641, 787, 1031, 922), (1385, 795, 1648, 915)]   # Tutup & Bicara (+ bayangan), tanpa menyentuh bingkai
CW, CH, AX, AY = 240, 380, 120, 105     # kanvas sprite balon & titik pusat badan
brown = (H >= 4) & (H <= 24) & (S >= 80) & (S <= 240) & (V >= 70) & (V <= 215)


def pill_mask(box, inset=1, ss=4):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    m = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(m).rounded_rectangle((inset * ss, inset * ss, (w - inset) * ss - 1, (h - inset) * ss - 1),
                                        radius=(h - 2 * inset) * ss // 2, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def erase_text(arr, box, left, right):
    x0, y0, x1, y1 = box
    out = arr.copy()
    lc = arr[y0:y1, left[0]:left[1]].astype(np.float32).mean(axis=1)
    rc = arr[y0:y1, right[0]:right[1]].astype(np.float32).mean(axis=1)
    t = np.linspace(0.0, 1.0, x1 - x0, dtype=np.float32)[None, :, None]
    fill = np.clip(lc[:, None, :] * (1.0 - t) + rc[:, None, :] * t, 0, 255).astype(np.uint8)
    out[y0:y1, x0:x1] = cv2.GaussianBlur(fill, (0, 0), sigmaX=1.0, sigmaY=3.0)   # haluskan garis antarbaris
    return out


def fill_rows(arr, mask, gap=5):
    """Isi piksel bertopeng dengan interpolasi horizontal per baris dari piksel sekitar."""
    out = arr.astype(np.float32).copy()
    for y in range(HH):
        row = mask[y] > 0
        if not row.any():
            continue
        xs = np.where(row)[0]
        starts = [xs[0]] + [xs[i] for i in range(1, len(xs)) if xs[i] != xs[i - 1] + 1]
        ends = [xs[i] for i in range(len(xs) - 1) if xs[i + 1] != xs[i] + 1] + [xs[-1]]
        for a, b in zip(starts, ends):
            la, lb = max(a - gap - 4, 0), max(a - gap, 1)
            ra, rb = min(b + gap + 1, WW - 1), min(b + gap + 5, WW)
            lc = arr[y, la:lb].astype(np.float32).mean(axis=0)
            rc = arr[y, ra:rb].astype(np.float32).mean(axis=0)
            t = np.linspace(0, 1, b - a + 1, dtype=np.float32)[:, None]
            out[y, a:b + 1] = lc * (1 - t) + rc * t
    return np.clip(out, 0, 255).astype(np.uint8)


# ---------------------------------------------------------------- 1) balon
info, shapes = {}, {}
for k, (rect, hf) in BALLOONS.items():
    x0, y0, x1, y1 = rect
    mask = np.zeros((HH, WW), np.uint8)
    cv2.grabCut(bgr, mask, (x0, y0, x1 - x0, y1 - y0), np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_RECT)
    m = ((mask == 1) | (mask == 3)).astype(np.uint8) * 255
    n, lab, st, _ = cv2.connectedComponentsWithStats(m, 8)
    m = (lab == 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))).astype(np.uint8) * 255
    top = np.where(m > 0)[0].min()
    cnt, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    pts = np.vstack([c.reshape(-1, 2) for c in cnt])
    pts = pts[pts[:, 1] < top + 100]                      # busur atas saja (bagian bawah bocor ke latar)
    (cx, cy), r = cv2.minEnclosingCircle(pts.astype(np.float32))
    body = np.zeros_like(m)
    cv2.circle(body, (int(round(cx)), int(round(cy))), int(r + 1), 255, -1)
    body = cv2.bitwise_and(body, m)
    circ = np.zeros_like(m)
    cv2.circle(circ, (int(round(cx)), int(round(cy))), int(r - 2), 255, -1)
    body = cv2.bitwise_or(body, circ)
    yb = int(cy + r)
    band = np.zeros((HH, WW), bool)
    band[yb - 12:yb + 48, int(cx) - 32:int(cx) + 33] = True
    km = (hf(H) & (S > 100) & (V > 50) & band) | (brown & band & (np.arange(HH)[:, None] < yb + 16))
    km = cv2.morphologyEx(km.astype(np.uint8) * 255, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(km, 8)
    knot = np.zeros_like(km)
    for i in range(1, n):
        comp = (lab == i).astype(np.uint8) * 255
        if st[i, cv2.CC_STAT_AREA] > 60 and (cv2.dilate(body, np.ones((7, 7), np.uint8)) & comp).any():
            knot |= comp
    kys = np.where(cv2.bitwise_and(knot, cv2.bitwise_not(body)) > 0)[0]
    info[k] = dict(cx=float(cx), cy=float(cy), r=float(r), kb=int(kys.max()) if len(kys) else yb + 30)
    shapes[k] = (body, knot)
    print("balon", k, "pusat (%.0f, %.0f) r=%.0f" % (cx, cy, r))

# tangkai dari balon ungu (bersih di atas langit)
p = info["purple"]
pcx = int(round(p["cx"]))
sb = np.zeros((HH, WW), bool)
sb[p["kb"] - 3:702, pcx - 14:pcx + 15] = True
st_m = cv2.morphologyEx((brown & sb).astype(np.uint8) * 255, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
n, lab, stt, _ = cv2.connectedComponentsWithStats(st_m, 8)
st_m = (lab == 1 + int(np.argmax(stt[1:, cv2.CC_STAT_AREA]))).astype(np.uint8) * 255
ys, xs = np.where(st_m > 0)
sx0, sx1, sy0, sy1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
stick_rgb = im[sy0:sy1, sx0:sx1].copy()
stick_a = cv2.GaussianBlur(st_m[sy0:sy1, sx0:sx1], (3, 3), 0)
stick_dx = (sx0 + sx1) / 2 - p["cx"]


def paste(rgba, rgb, a, x, y):
    h, w = a.shape
    X0, Y0, X1, Y1 = max(x, 0), max(y, 0), min(x + w, CW), min(y + h, CH)
    if X1 <= X0 or Y1 <= Y0:
        return
    sub = rgb[Y0 - y:Y1 - y, X0 - x:X1 - x].astype(np.float32)
    sa = a[Y0 - y:Y1 - y, X0 - x:X1 - x].astype(np.float32) / 255
    dst = rgba[Y0:Y1, X0:X1].astype(np.float32)
    da = dst[..., 3:4] / 255
    oa = sa[..., None] + da * (1 - sa[..., None])
    col = (sub * sa[..., None] + dst[..., :3] * da * (1 - sa[..., None])) / np.maximum(oa, 1e-4)
    rgba[Y0:Y1, X0:X1, :3] = col.astype(np.uint8)
    rgba[Y0:Y1, X0:X1, 3] = (oa[..., 0] * 255).astype(np.uint8)


for k, d in info.items():
    cx, cy = d["cx"], d["cy"]
    body, knot = shapes[k]
    shape = cv2.erode(cv2.bitwise_or(body, knot), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3)))
    # hapus teks bawaan: tiap baris diisi gradasi dari piksel badan di kiri & kanan teks
    clean = im.astype(np.float32).copy()
    y0, y1, xa, xb = int(cy - 32), int(cy + 50), int(cx - 64), int(cx + 64)
    L = im[y0:y1, xa - 8:xa - 2].astype(np.float32).mean(axis=1)
    R = im[y0:y1, xb + 2:xb + 8].astype(np.float32).mean(axis=1)
    t = np.linspace(0, 1, xb - xa, dtype=np.float32)[None, :, None]
    clean[y0:y1, xa:xb] = L[:, None, :] * (1 - t) + R[:, None, :] * t
    rect = np.zeros((HH, WW), np.uint8)
    rect[y0:y1, xa:xb] = 255
    ring = cv2.subtract(cv2.dilate(rect, np.ones((17, 17), np.uint8)), cv2.erode(rect, np.ones((17, 17), np.uint8)))
    w = np.clip((cv2.GaussianBlur(ring, (0, 0), 4).astype(np.float32) / 255.0)[..., None] * 1.6, 0, 1)
    clean = np.clip(clean * (1 - w) + cv2.GaussianBlur(clean, (0, 0), 7) * w, 0, 255).astype(np.uint8)
    rgba = np.zeros((CH, CW, 4), np.uint8)
    ox, oy = int(round(cx)) - AX, int(round(cy)) - AY
    paste(rgba, stick_rgb, stick_a, int(round(AX + stick_dx - (sx1 - sx0) / 2)), d["kb"] - oy - 3)
    pad = 60
    cl = np.pad(clean, ((pad, pad), (pad, pad), (0, 0)), mode="edge")
    aa = np.pad(cv2.GaussianBlur(shape, (0, 0), 0.8), ((pad, pad), (pad, pad)))
    paste(rgba, cl[oy + pad:oy + pad + CH, ox + pad:ox + pad + CW], aa[oy + pad:oy + pad + CH, ox + pad:ox + pad + CW], 0, 0)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "balloon_%s.png" % k))

# ---------------------------------------------------------------- 2) latar
bg = im.copy()
for key, (box, left, right) in TEXT_AREAS.items():
    bg = erase_text(bg, box, left, right)
# balon dihapus: interpolasi horizontal per baris
bmask = np.zeros((HH, WW), np.uint8)
for k, (body, knot) in shapes.items():
    bmask |= cv2.bitwise_or(body, knot)
    d = info[k]
    cv2.line(bmask, (int(d["cx"] + stick_dx), d["kb"] - 3), (int(d["cx"] + stick_dx + 4), d["kb"] + 70), 255, 13)
for k, d in info.items():
    cxk = int(d["cx"])
    bb = np.zeros((HH, WW), bool)
    bb[d["kb"] - 8:d["kb"] + 130, cxk - 34:cxk + 35] = True
    bmask |= (brown & bb).astype(np.uint8) * 255
bmask = cv2.dilate(bmask, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (19, 19)))
filled = fill_rows(bg, bmask)
soft = cv2.GaussianBlur(bmask, (0, 0), 3).astype(np.float32)[..., None] / 255
bg = (cv2.GaussianBlur(filled, (0, 0), 2.5) * soft + filled * (1 - soft)).astype(np.uint8)
bg = np.where(bmask[..., None] > 0, bg, np.where(soft > 0, bg, im if False else bg))
# tombol & X dihapus dengan inpainting (digambar ulang sebagai sprite)
# tombol Tutup & Bicara: isi per baris (pasir halus; tepi bawah bingkai ikut menyambung lurus)
pmask = np.zeros((HH, WW), np.uint8)
for box in REMOVE_PILLS:
    pmask[box[1]:box[3], box[0]:box[2]] |= np.array(pill_mask(box, inset=0))
bg = fill_rows(bg, pmask, gap=4)
psoft = cv2.GaussianBlur(pmask, (0, 0), 3).astype(np.float32)[..., None] / 255.0
bg = np.clip(bg * (1 - 0.7 * psoft) + cv2.GaussianBlur(bg, (0, 0), 5) * 0.7 * psoft, 0, 255).astype(np.uint8)
# tombol Peta & X: inpainting
mask = np.zeros((HH, WW), np.uint8)
for (x0, y0, x1, y1) in REMOVE_BOXES:
    cv2.rectangle(mask, (x0, y0), (x1, y1), 255, -1)
cv2.circle(mask, (int(CLOSE_C[0]), int(CLOSE_C[1])), int(CLOSE_R) + 8, 255, -1)
inp = cv2.inpaint(np.ascontiguousarray(bg), mask, 9, cv2.INPAINT_TELEA)
blur = cv2.GaussianBlur(inp, (0, 0), 5)
sm = cv2.GaussianBlur(mask, (0, 0), 3).astype(np.float32)[..., None] / 255.0
bg = np.clip(inp * (1 - 0.6 * sm) + blur * 0.6 * sm, 0, 255).astype(np.uint8)
Image.fromarray(bg).save(os.path.join(OUT, "bg_pop.jpg"), quality=93)

# ---------------------------------------------------------------- 3) tombol
for name, box in BUTTONS.items():
    x0, y0, x1, y1 = box
    crop = Image.fromarray(im[y0:y1, x0:x1]).convert("RGBA")
    crop.putalpha(pill_mask(box))
    crop.save(os.path.join(OUT, "btn_%s.png" % name))
r = int(CLOSE_R)
cx0, cy0 = int(round(CLOSE_C[0])) - r - 1, int(round(CLOSE_C[1])) - r - 1
size = 2 * r + 2
crop = Image.fromarray(im[cy0:cy0 + size, cx0:cx0 + size]).convert("RGBA")
ss = 4
cm = Image.new("L", (size * ss, size * ss), 0)
ImageDraw.Draw(cm).ellipse((1 * ss, 1 * ss, (size - 1) * ss, (size - 1) * ss), fill=255)
crop.putalpha(cm.resize((size, size), Image.LANCZOS))
crop.save(os.path.join(OUT, "btn_close.png"))
print("selesai ->", os.path.normpath(OUT))
