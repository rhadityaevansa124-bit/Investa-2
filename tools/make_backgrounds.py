"""Membuat latar wilayah (bg_desa, bg_pulau, bg_kastil) dari sprite yang ada.
Jalankan:  python3 tools/make_backgrounds.py   (butuh Pillow + numpy)
Hasil disimpan di assets/. Latar ini ditampilkan berulang secara cermin (parallax) oleh region.gd,
jadi tepi kiri/kanan tidak perlu sama."""
import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1536, 864
SP = "assets/sprites/"


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def vgrad(stops, h=H, w=W):
    """stops: [(pos 0..1, '#hex'), ...] -> gambar RGB gradasi vertikal."""
    arr = np.zeros((h, w, 3), dtype=np.float32)
    ys = np.linspace(0, 1, h)
    cols = [hexc(c) for _, c in stops]
    ps = [p for p, _ in stops]
    for ch in range(3):
        arr[:, :, ch] = np.interp(ys, ps, [c[ch] for c in cols])[:, None]
    return Image.fromarray(arr.astype(np.uint8), "RGB").convert("RGBA")


def radial(size, color, strength=1.0, power=2.0):
    s = size
    yy, xx = np.mgrid[0:s, 0:s]
    d = np.sqrt((xx - s / 2) ** 2 + (yy - s / 2) ** 2) / (s / 2)
    a = np.clip(1 - d, 0, 1) ** power * strength
    img = np.zeros((s, s, 4), dtype=np.uint8)
    img[..., 0], img[..., 1], img[..., 2] = color
    img[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(img, "RGBA")


def glow(base, center, size, color, strength=1.0, power=2.0):
    g = radial(size, color, strength, power)
    base.alpha_composite(g, (int(center[0] - size / 2), int(center[1] - size / 2)))


def safe_blur(im, r, fill):
    """Blur RGBA tanpa tepi gelap: piksel transparan diberi warna `fill` dulu."""
    a = np.array(im).astype(np.float32)
    m = a[..., 3] < 8
    a[m, 0], a[m, 1], a[m, 2] = fill
    return Image.fromarray(a.astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(r))


def cloud(base, x, y, s, color=(255, 255, 255), alpha=235, shade=(205, 225, 245)):
    s = s * 0.55
    layer = Image.new("RGBA", base.size, color + (0,))
    d = ImageDraw.Draw(layer)
    parts = [(0, 0, 60), (62, -22, 78), (132, 0, 58), (66, 14, 56), (-34, 16, 42), (170, 18, 40)]
    for dx, dy, r in parts:  # bayangan bawah
        d.ellipse([x + dx * s - r * s, y + dy * s - r * s + 14 * s, x + dx * s + r * s, y + dy * s + r * s + 14 * s], fill=shade + (alpha,))
    for dx, dy, r in parts:
        d.ellipse([x + dx * s - r * s, y + dy * s - r * s, x + dx * s + r * s, y + dy * s + r * s], fill=color + (alpha,))
    layer = safe_blur(layer, 3 * s, color)
    base.alpha_composite(layer)


def hills(base, y0, amp, freqs, color_top, color_bot, seed, haze_col=None, haze=0.0, bottom=H):
    rnd = random.Random(seed)
    ph = [rnd.random() * 6.28 for _ in freqs]
    pts = []
    for x in range(0, W + 8, 8):
        y = y0
        for (f, a), p in zip(freqs, ph):
            y -= amp * a * (0.5 + 0.5 * math.sin(x * f + p))
        pts.append((x, y))
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(pts + [(W, bottom), (0, bottom)], fill=255)
    top = min(p[1] for p in pts)
    grad = vgrad([(0, color_top), (1, color_bot)], h=H)
    if haze_col is not None and haze > 0:
        ov = Image.new("RGBA", (W, H), haze_col + (int(255 * haze),))
        grad.alpha_composite(ov)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer.paste(grad, (0, 0), mask)
    # tepi atas terang
    edge = mask.filter(ImageFilter.GaussianBlur(2))
    base.alpha_composite(layer)
    return pts


def sprite(base, name, cx, bottom, height, haze_col=None, haze=0.0, blur=0.0, flip=False):
    im = Image.open(SP + name + ".png").convert("RGBA")
    k = height / im.size[1]
    im = im.resize((max(1, int(im.size[0] * k)), int(height)), Image.LANCZOS)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    if haze_col is not None and haze > 0:
        a = np.array(im).astype(np.float32)
        a[..., :3] = a[..., :3] * (1 - haze) + np.array(haze_col, dtype=np.float32) * haze
        im = Image.fromarray(a.astype(np.uint8), "RGBA")
    if blur > 0:
        im = safe_blur(im, blur, haze_col if haze_col is not None else (255, 255, 255))
    # bayangan lembut di bawah
    sh = Image.new("RGBA", base.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([cx - im.size[0] * 0.45, bottom - 6, cx + im.size[0] * 0.45, bottom + 10], fill=(0, 0, 0, 38))
    base.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    base.alpha_composite(im, (int(cx - im.size[0] / 2), int(bottom - im.size[1])))


def blob_tree(base, x, bottom, h, col, dark, trunk=(110, 78, 50)):
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rectangle([x - h * 0.05, bottom - h * 0.4, x + h * 0.05, bottom], fill=trunk + (255,))
    for dx, dy, r in [(0, -0.62, 0.34), (-0.22, -0.48, 0.26), (0.22, -0.48, 0.26), (0, -0.4, 0.3)]:
        cx, cy, rr = x + dx * h, bottom + dy * h, r * h
        d.ellipse([cx - rr, cy - rr + rr * 0.25, cx + rr, cy + rr + rr * 0.25], fill=dark + (255,))
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=col + (255,))
    base.alpha_composite(layer.filter(ImageFilter.GaussianBlur(0.8)))


def sparkle(base, x, y, r, col=(255, 255, 255), a=220):
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.line([x - r, y, x + r, y], fill=col + (a,), width=2)
    d.line([x, y - r, x, y + r], fill=col + (a,), width=2)
    d.ellipse([x - r * 0.35, y - r * 0.35, x + r * 0.35, y + r * 0.35], fill=col + (a,))
    base.alpha_composite(layer.filter(ImageFilter.GaussianBlur(0.8)))


def finish(img, name, vignette=0.22, warm=None):
    arr = np.array(img.convert("RGB")).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    d = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
    v = 1 - vignette * np.clip(d - 0.55, 0, 1)
    arr *= v[..., None]
    if warm:
        arr = arr * (1 - warm[1]) + np.array(warm[0], dtype=np.float32) * warm[1]
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").save("assets/" + name)
    print("tersimpan", name)


# ---------------------------------------------------------------- DESA
def desa():
    rnd = random.Random(11)
    img = vgrad([(0, "#6cc7ff"), (0.45, "#b7e6ff"), (0.72, "#fff1d0"), (1, "#ffe6b3")])
    glow(img, (1180, 190), 760, (255, 236, 170), 0.85, 1.6)
    glow(img, (1180, 190), 220, (255, 252, 225), 1.0, 1.2)
    for x, y, s in [(140, 130, 1.3), (520, 90, 0.9), (860, 170, 1.1), (1330, 100, 0.8), (330, 260, 0.7)]:
        cloud(img, x, y, s, shade=(214, 232, 247))
    sky_haze = (225, 240, 250)
    hills(img, 560, 130, [(0.004, 1.0), (0.011, 0.35)], "#a6d99a", "#86c47c", 3, sky_haze, 0.25)
    hills(img, 610, 95, [(0.006, 1.0), (0.015, 0.3)], "#8fcf74", "#6fb560", 7, sky_haze, 0.12)
    for x in range(40, W, 118):
        blob_tree(img, x + rnd.randint(-25, 25), 676 + rnd.randint(-6, 8), 70 + rnd.randint(0, 40), (110, 190, 80), (78, 150, 60))
    # desa di kejauhan
    names = ["hut", "mansion", "treehouse", "hut", "mansion", "treehouse", "hut", "mansion"]
    for i, n in enumerate(names):
        x = 110 + i * 195 + rnd.randint(-20, 20)
        sprite(img, n, x, 668 + rnd.randint(-8, 8), 150 + rnd.randint(-12, 22), sky_haze, 0.22, 0.4)
    hills(img, 720, 70, [(0.008, 1.0), (0.02, 0.25)], "#79c35a", "#4f9a3f", 21)
    for _ in range(26):  # bunga di rumput depan
        x, y = rnd.randint(0, W), rnd.randint(690, 780)
        c = rnd.choice([(255, 107, 154), (255, 210, 63), (255, 255, 255)])
        ImageDraw.Draw(img, "RGBA").ellipse([x - 4, y - 4, x + 4, y + 4], fill=c + (230,))
    for x, y in [(1060, 120), (1100, 165), (1010, 150)]:  # burung kecil
        ImageDraw.Draw(img, "RGBA").arc([x - 12, y - 6, x, y + 6], 200, 340, fill=(60, 70, 110, 220), width=3)
        ImageDraw.Draw(img, "RGBA").arc([x, y - 6, x + 12, y + 6], 200, 340, fill=(60, 70, 110, 220), width=3)
    finish(img, "bg_desa.png", 0.18, ((255, 214, 150), 0.05))


# ---------------------------------------------------------------- PULAU
def pulau():
    rnd = random.Random(5)
    horizon = 500
    img = vgrad([(0, "#2fb8ff"), (0.35, "#8fe0ff"), (horizon / H, "#e9fbff")])
    sea = vgrad([(0, "#7fe3f0"), (0.12, "#28c4e6"), (0.5, "#0b92d6"), (1, "#0a6fb8")], h=H - horizon)
    img.alpha_composite(sea, (0, horizon))
    glow(img, (1100, 230), 820, (255, 245, 190), 0.8, 1.7)
    glow(img, (1100, 230), 200, (255, 255, 235), 1.0, 1.1)
    for x, y, s in [(120, 120, 1.2), (480, 190, 0.8), (780, 100, 1.0), (1340, 150, 0.9), (1000, 330, 0.6)]:
        cloud(img, x, y, s, shade=(205, 232, 248))
    # pantulan matahari di laut
    refl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(refl)
    for i in range(14):
        y = horizon + 10 + i * 20
        w = 150 - i * 7 + rnd.randint(-10, 10)
        rd.ellipse([1100 - w, y, 1100 + w, y + 6], fill=(255, 255, 255, 110 - i * 6))
    img.alpha_composite(safe_blur(refl, 3.0, (255, 255, 255)))
    # ombak halus
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(120):
        y = rnd.randint(horizon + 12, 690)
        x = rnd.randint(0, W)
        L = 18 + (y - horizon) * 0.18
        d.line([x, y, x + L, y], fill=(255, 255, 255, int(70 + (y - horizon) * 0.2)), width=2)
    sea_haze = (205, 240, 250)
    # bukit jauh di cakrawala
    hills(img, horizon + 14, 30, [(0.013, 1.0)], "#6cc5a4", "#4aa88f", 4, sea_haze, 0.55, bottom=horizon + 18)
    # pulau-pulau jauh
    sprite(img, "island", 230, horizon + 40, 150, sea_haze, 0.45, 0.9)
    sprite(img, "island", 760, horizon + 30, 110, sea_haze, 0.55, 1.1, flip=True)
    sprite(img, "island", 1380, horizon + 46, 170, sea_haze, 0.38, 0.8)
    # perahu layar
    boat = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(boat)
    bx, by = 560, 590
    bd.polygon([(bx - 44, by), (bx + 44, by), (bx + 28, by + 16), (bx - 28, by + 16)], fill=(170, 110, 62, 255))
    bd.polygon([(bx, by - 92), (bx, by - 6), (bx + 46, by - 6)], fill=(255, 255, 255, 255))
    bd.polygon([(bx - 4, by - 78), (bx - 4, by - 8), (bx - 40, by - 8)], fill=(255, 235, 150, 255))
    bd.line([bx, by - 96, bx, by], fill=(110, 78, 50, 255), width=3)
    img.alpha_composite(boat.filter(ImageFilter.GaussianBlur(0.6)))
    for _ in range(40):
        sparkle(img, rnd.randint(0, W), rnd.randint(horizon + 20, 690), rnd.randint(4, 9), a=rnd.randint(110, 220))
    # pasir pantai depan
    hills(img, 748, 34, [(0.007, 1.0), (0.019, 0.3)], "#f6dc92", "#e2bd72", 12)
    finish(img, "bg_pulau.png", 0.16, ((255, 240, 200), 0.04))


# ---------------------------------------------------------------- KASTIL
def kastil():
    rnd = random.Random(9)
    img = vgrad([(0, "#1f1850"), (0.3, "#4b2f96"), (0.6, "#a35bc9"), (0.82, "#ff9fb0"), (1, "#ffd1a0")])
    # bintang
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(170):
        x, y = rnd.randint(0, W), int(rnd.random() ** 1.7 * 460)
        r = rnd.choice([1, 1, 2, 2, 3])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, rnd.randint(110, 240)))
    for _ in range(14):
        sparkle(img, rnd.randint(0, W), rnd.randint(20, 330), rnd.randint(6, 11), (255, 245, 200), 200)
    # bulan sabit
    glow(img, (1180, 170), 420, (255, 236, 190), 0.55, 2.0)
    moon = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(moon)
    md.ellipse([1130, 120, 1230, 220], fill=(255, 243, 205, 255))
    md.ellipse([1156, 108, 1256, 208], fill=(0, 0, 0, 0))
    # lubangi sabit
    mask = Image.new("L", (W, H), 255)
    ImageDraw.Draw(mask).ellipse([1158, 106, 1258, 206], fill=0)
    moon.putalpha(Image.composite(moon.getchannel("A"), Image.new("L", (W, H), 0), mask))
    img.alpha_composite(moon)
    # awan senja ungu-merah muda
    for x, y, s in [(160, 300, 1.4), (560, 240, 1.0), (940, 340, 1.2), (1320, 290, 0.9)]:
        cloud(img, x, y, s, color=(255, 190, 215), alpha=170, shade=(190, 120, 190))
    haze = (255, 170, 190)
    hills(img, 580, 150, [(0.004, 1.0), (0.012, 0.35)], "#7d5bc0", "#5b3fa0", 2, haze, 0.35)
    # kastil-kastil jauh
    sprite(img, "castle_big", 330, 600, 300, haze, 0.42, 1.0)
    sprite(img, "castle_big", 1200, 590, 340, haze, 0.40, 0.9, flip=True)
    sprite(img, "castle_big", 770, 610, 230, haze, 0.5, 1.2)
    hills(img, 650, 100, [(0.007, 1.0), (0.017, 0.3)], "#5f4aa8", "#3b2d78", 6, (190, 120, 190), 0.18)
    for x in range(30, W, 150):  # pohon siluet
        blob_tree(img, x + rnd.randint(-30, 30), 690 + rnd.randint(-6, 10), 80 + rnd.randint(0, 40), (74, 64, 140), (50, 44, 104), (60, 44, 80))
    hills(img, 735, 60, [(0.008, 1.0), (0.021, 0.25)], "#4a3f8f", "#2a2450", 14)
    # kunang-kunang
    glowl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for _ in range(34):
        x, y = rnd.randint(0, W), rnd.randint(420, 720)
        glow(glowl, (x, y), rnd.randint(18, 34), (255, 236, 130), 0.9, 1.5)
    img.alpha_composite(glowl)
    finish(img, "bg_kastil.png", 0.25, ((255, 160, 210), 0.03))


if __name__ == "__main__":
    desa()
    pulau()
    kastil()
