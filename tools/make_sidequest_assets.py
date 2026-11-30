"""Memotong aset Side Quest dari sheet referensi (PNG transparan).
Pemakaian: python3 tools/make_sidequest_assets.py <sheet.png>
Butuh: pip install pillow numpy scipy
Hasil: assets/sidequest/*.png
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

src = sys.argv[1] if len(sys.argv) > 1 else "sheet.png"
out = os.path.join(os.path.dirname(__file__), "..", "assets", "sidequest")
os.makedirs(out, exist_ok=True)
im = Image.open(src).convert("RGBA")
alpha = np.array(im)[:, :, 3] > 20
lab, n = ndi.label(ndi.binary_dilation(alpha, iterations=2))
objs = ndi.find_objects(lab)

# nomor komponen -> nama file (urutan hasil label pada sheet referensi)
NAMES = {
    4: "npc_hutan", 1: "npc_desa", 3: "npc_pulau", 2: "npc_kastil",
    8: "chest", 7: "star", 13: "coin", 10: "scroll", 11: "scroll_star",
    9: "exclaim", 12: "bubble", 6: "board",
    16: "apple_tree", 18: "bread_stall", 17: "palm", 21: "gem",
}

def crop_component(i, name):
    ys, xs = objs[i - 1]
    mask = ndi.binary_dilation(lab == i, iterations=1)[ys, xs]
    sub = np.array(im)[ys, xs].copy()
    sub[~mask, 3] = 0
    Image.fromarray(sub).save(os.path.join(out, name + ".png"))
    return Image.fromarray(sub)

saved = {}
for i, name in NAMES.items():
    saved[name] = crop_component(i, name)

# Barel + peti apel + peti kerang (satu komponen) -> pisah per kolom
ys, xs = objs[20 - 1]
sub = np.array(im)[ys, xs].copy()
sub[~ndi.binary_dilation(lab == 20, iterations=1)[ys, xs], 3] = 0
col = (sub[:, :, 3] > 20).any(axis=0)
runs, start = [], None
for x, v in enumerate(col):
    if v and start is None:
        start = x
    if not v and start is not None:
        runs.append((start, x)); start = None
if start is not None:
    runs.append((start, len(col)))
runs = [r for r in runs if r[1] - r[0] > 20]
for r, name in zip(runs, ["barrel", "crate_apple", "crate_shell"]):
    Image.fromarray(sub[:, r[0]:r[1]]).save(os.path.join(out, name + ".png"))

# Tiga pil status (Misi Baru / Aktif / Selesai)
ys, xs = objs[15 - 1]
sub = np.array(im)[ys, xs].copy()
sub[~ndi.binary_dilation(lab == 15, iterations=1)[ys, xs], 3] = 0
col = (sub[:, :, 3] > 20).any(axis=0)
runs, start = [], None
for x, v in enumerate(col):
    if v and start is None:
        start = x
    if not v and start is not None:
        runs.append((start, x)); start = None
if start is not None:
    runs.append((start, len(col)))
runs = [r for r in runs if r[1] - r[0] > 40]
for r, name in zip(runs, ["pill_new", "pill_active", "pill_done"]):
    Image.fromarray(sub[:, r[0]:r[1]]).save(os.path.join(out, name + ".png"))

# Potret bulat (kepala NPC) dengan cincin hijau + latar krem
def portrait(name, top_frac=0.0, head_frac=0.66):
    img = saved[name]
    w, h = img.size
    side = int(max(w, h * head_frac) * 0.95)
    cx = w // 2
    box = (cx - side // 2, int(h * top_frac), cx + side // 2, int(h * top_frac) + side)
    crop = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    crop.paste(img, (-box[0], -box[1]))
    S = 256
    crop = crop.resize((S, S), Image.LANCZOS)
    bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(bg)
    d.ellipse((4, 4, S - 5, S - 5), fill=(222, 245, 200, 255))
    bg.alpha_composite(crop)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((4, 4, S - 5, S - 5), fill=255)
    bg.putalpha(Image.composite(bg.split()[3], Image.new("L", (S, S), 0), mask))
    d = ImageDraw.Draw(bg)
    d.ellipse((4, 4, S - 5, S - 5), outline=(70, 160, 60, 255), width=9)
    d.ellipse((13, 13, S - 14, S - 14), outline=(255, 255, 255, 200), width=3)
    bg.save(os.path.join(out, "portrait_" + name.split("_")[1] + ".png"))

for n_ in ["npc_hutan", "npc_desa", "npc_pulau", "npc_kastil"]:
    portrait(n_)
print(sorted(os.listdir(out)))
