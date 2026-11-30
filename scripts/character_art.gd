extends RefCounted
## Data & gambar karakter/aksesoris untuk Toko Koin.
## Aksesoris digambar lewat kode agar cocok di semua karakter (tanpa aset baru).
## Semua fungsi gambar memakai "ruang piksel-sprite": pemanggil memanggil draw_set_transform dengan
## skala k sehingga 1 unit = 1 piksel sprite; titik asal = (tengah sprite, y = piv).

# Titik penting tiap karakter (dalam piksel sprite): mata, puncak kepala, leher, dada.
const SKINS := {
	"boy": {"name": "Bobi", "tex": "boy_idle", "w": 183.0, "h": 320.0, "draw_h": 175.0,
		"eye": Vector2(110, 123), "gap": 47.0, "head_top": Vector2(100, 8), "head_w": 165.0,
		"neck": Vector2(98, 178), "chest": Vector2(92, 208)},
	"girl": {"name": "Cici", "tex": "girl", "w": 211.0, "h": 303.0, "draw_h": 170.0,
		"eye": Vector2(133, 100), "gap": 47.0, "head_top": Vector2(125, 10), "head_w": 165.0,
		"neck": Vector2(120, 160), "chest": Vector2(118, 188)},
	"explorer": {"name": "Joni", "tex": "explorer", "w": 202.0, "h": 297.0, "draw_h": 175.0,
		"eye": Vector2(123, 105), "gap": 36.0, "head_top": Vector2(122, 8), "head_w": 150.0,
		"neck": Vector2(118, 150), "chest": Vector2(104, 178)},
}

# Katalog toko. Satu aksesoris per "slot" boleh dipakai bersamaan.
const ITEMS := [
	{"id": "skin_boy", "kind": "skin", "skin": "boy", "name": "Bobi", "desc": "Teman petualanganmu", "price": 0},
	{"id": "skin_girl", "kind": "skin", "skin": "girl", "name": "Cici", "desc": "Anak perempuan yang periang", "price": 40},
	{"id": "skin_explorer", "kind": "skin", "skin": "explorer", "name": "Joni si Penjelajah", "desc": "Suka menjelajah hutan", "price": 60},
	{"id": "acc_glasses", "kind": "acc", "slot": "face", "name": "Kacamata Bulat", "desc": "Terlihat pintar!", "price": 15},
	{"id": "acc_shades", "kind": "acc", "slot": "face", "name": "Kacamata Keren", "desc": "Gaya anak kece", "price": 25},
	{"id": "acc_scarf", "kind": "acc", "slot": "neck", "name": "Syal Merah", "desc": "Hangat dan manis", "price": 20},
	{"id": "acc_badge", "kind": "acc", "slot": "chest", "name": "Lencana Bintang", "desc": "Tanda anak hebat", "price": 25},
	{"id": "acc_aura", "kind": "acc", "slot": "fx", "name": "Bintang Berkilau", "desc": "Bintang mengelilingimu", "price": 30},
	{"id": "acc_cape", "kind": "acc", "slot": "back", "name": "Jubah Pahlawan", "desc": "Berkibar saat berlari", "price": 35},
	{"id": "acc_crown", "kind": "acc", "slot": "head", "name": "Mahkota Emas", "desc": "Melayang di atas kepala", "price": 45},
]


static func find_item(id: String) -> Dictionary:
	for it in ITEMS:
		if str(it["id"]) == id:
			return it
	return {}


static func _p(m: Dictionary, piv: float, v: Vector2) -> Vector2:
	return Vector2(v.x - float(m["w"]) * 0.5, v.y - piv)


## layer = "back" (jubah, di belakang badan) atau "front" (sisanya, di depan badan).
## `meta` (opsional): titik penting per-frame animasi (lihat player.gd). Jika kosong dipakai data SKINS (sprite diam).
## Kunci "face" = 0 menyembunyikan aksesoris wajah; "acc" = 0 menyembunyikan syal & lencana (mis. saat karakter terbaring).
static func draw_acc(c: CanvasItem, skin: String, eq: Dictionary, piv: float, t: float, sway: float, layer: String, meta: Dictionary = {}) -> void:
	var m: Dictionary = meta if not meta.is_empty() else SKINS.get(skin, SKINS["boy"])
	var show_face := int(m.get("face", 1)) == 1
	var show_body := int(m.get("acc", 1)) == 1
	var sh: float = m["h"]
	var nk: Vector2 = m["neck"]
	if layer == "back":
		if str(eq.get("back", "")) == "acc_cape":
			_cape(c, _p(m, piv, nk), (sh - nk.y) * 0.78, sway)
		return
	var gap: float = m["gap"]
	var hw: float = m["head_w"]
	var eye: Vector2 = _p(m, piv, m["eye"])
	if show_face:
		match str(eq.get("face", "")):
			"acc_glasses":
				_glasses(c, eye, gap)
			"acc_shades":
				_shades(c, eye, gap)
	if show_body and str(eq.get("neck", "")) == "acc_scarf":
		_scarf(c, _p(m, piv, nk), hw * 0.30, sway)
	if show_body and str(eq.get("chest", "")) == "acc_badge":
		_star(c, _p(m, piv, m["chest"]), 15.0, Color("ffc933"), Color("9a6a00"))
	if str(eq.get("head", "")) == "acc_crown":
		_crown(c, _p(m, piv, m["head_top"]) + Vector2(0.0, -22.0 + sin(t * 3.0) * 3.0), hw * 0.42, t)
	if str(eq.get("fx", "")) == "acc_aura":
		_aura(c, _p(m, piv, Vector2(float(m["w"]) * 0.5, sh * 0.48)), t, sh, 105.0)


## Gambar karakter utuh (diam) + aksesoris; dipakai pratinjau di toko.
static func draw_preview(c: CanvasItem, skin: String, eq: Dictionary, bottom_center: Vector2, height: float, t: float) -> void:
	var m: Dictionary = SKINS.get(skin, SKINS["boy"])
	var k: float = height / float(m["h"])
	var piv: float = m["h"]
	var tx := Art.tex(str(m["tex"]))
	c.draw_set_transform(bottom_center, 0.0, Vector2(k, k))
	draw_acc(c, skin, eq, piv, t, -6.0, "back")
	if tx != null:
		c.draw_texture_rect(tx, Rect2(-float(m["w"]) * 0.5, -piv, float(m["w"]), piv), false)
	draw_acc(c, skin, eq, piv, t, -6.0, "front")
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Ikon kecil untuk baris toko.
static func draw_icon(c: CanvasItem, id: String, center: Vector2, size: float, t: float) -> void:
	var it := find_item(id)
	if it.is_empty():
		return
	if str(it["kind"]) == "skin":
		draw_preview(c, str(it["skin"]), {}, center + Vector2(0.0, size * 0.5), size, t)
		return
	var k := size / 100.0
	if id == "acc_cape":
		k *= 0.7
	elif id == "acc_scarf":
		k *= 0.9
	c.draw_set_transform(center, 0.0, Vector2(k, k))
	match id:
		"acc_glasses":
			_glasses(c, Vector2.ZERO, 44.0)
		"acc_shades":
			_shades(c, Vector2.ZERO, 44.0)
		"acc_scarf":
			_scarf(c, Vector2(0.0, -8.0), 38.0, 0.0)
		"acc_badge":
			_star(c, Vector2.ZERO, 36.0, Color("ffc933"), Color("9a6a00"))
		"acc_aura":
			_aura(c, Vector2.ZERO, t, 100.0, 42.0)
		"acc_cape":
			_cape(c, Vector2(-5.0, -45.0), 90.0, -10.0)
		"acc_crown":
			_crown(c, Vector2(0.0, 18.0), 70.0, t)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------- Gambar tiap aksesoris ----------
static func _glasses(c: CanvasItem, e: Vector2, gap: float) -> void:
	var r := gap * 0.40
	var ink := Color("2b2b3a")
	for s in [-1.0, 1.0]:
		var p := e + Vector2(s * gap * 0.5, 0.0)
		c.draw_circle(p, r, Color(0.8, 0.95, 1.0, 0.22))
		c.draw_arc(p, r, 0.0, TAU, 26, ink, 4.5, true)
		c.draw_line(p + Vector2(-r * 0.55, -r * 0.3), p + Vector2(-r * 0.15, -r * 0.7), Color(1, 1, 1, 0.8), 3.0, true)
	c.draw_line(e + Vector2(-gap * 0.5 + r, 0.0), e + Vector2(gap * 0.5 - r, 0.0), ink, 4.0, true)


static func _shades(c: CanvasItem, e: Vector2, gap: float) -> void:
	var w := gap * 0.84
	var h := gap * 0.52
	var ink := Color(0.08, 0.08, 0.14, 0.96)
	for s in [-1.0, 1.0]:
		var p := e + Vector2(s * gap * 0.5, 0.0)
		c.draw_rect(Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h), ink)
		c.draw_line(Vector2(p.x - w * 0.3, p.y - h * 0.28), Vector2(p.x - w * 0.05, p.y - h * 0.28), Color(1, 1, 1, 0.5), 3.0, true)
	c.draw_line(Vector2(e.x - gap * 0.5 + w * 0.5, e.y - h * 0.2), Vector2(e.x + gap * 0.5 - w * 0.5, e.y - h * 0.2), ink, 5.0, true)


static func _scarf(c: CanvasItem, n: Vector2, hw: float, sway: float) -> void:
	var red := Color("e53935")
	var dk := Color("a82220")
	var pts := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0
		pts.append(n + Vector2(lerpf(-hw, hw, u), -6.0 + 16.0 * (1.0 - pow(2.0 * u - 1.0, 2.0))))
	c.draw_polyline(pts, dk, 26.0, true)
	c.draw_polyline(pts, red, 20.0, true)
	var tp := n + Vector2(-hw + 20.0, 6.0)  # ujung syal menjuntai di belakang
	var tail := PackedVector2Array([tp, tp + Vector2(26.0, 2.0), tp + Vector2(30.0 + sway * 0.4, 60.0), tp + Vector2(2.0 + sway * 0.4, 56.0)])
	c.draw_colored_polygon(tail, red)
	c.draw_polyline(PackedVector2Array([tail[3], tail[2]]), Color("fff3c4"), 5.0, true)


static func _star(c: CanvasItem, p: Vector2, r: float, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	c.draw_colored_polygon(pts, fill)
	var o := PackedVector2Array(pts)
	o.append(pts[0])
	c.draw_polyline(o, edge, 3.0, true)


static func _crown(c: CanvasItem, p: Vector2, w: float, t: float) -> void:
	c.draw_circle(p + Vector2(0.0, -12.0), w * 0.75, Color(1.0, 0.9, 0.4, 0.14))
	var pts := PackedVector2Array([
		p + Vector2(-w * 0.5, 0.0), p + Vector2(-w * 0.5, -30.0), p + Vector2(-w * 0.25, -14.0),
		p + Vector2(0.0, -36.0), p + Vector2(w * 0.25, -14.0), p + Vector2(w * 0.5, -30.0), p + Vector2(w * 0.5, 0.0)])
	c.draw_colored_polygon(pts, Color("ffc933"))
	var o := PackedVector2Array(pts)
	o.append(pts[0])
	c.draw_polyline(o, Color("9a6a00"), 4.0, true)
	c.draw_rect(Rect2(p.x - w * 0.5, p.y - 8.0, w, 8.0), Color("ffdf6b"))
	c.draw_circle(p + Vector2(0.0, -14.0), 5.0, Color("e53935"))
	c.draw_circle(p + Vector2(-w * 0.3, -10.0), 3.5, Color("3aa6ff"))
	c.draw_circle(p + Vector2(w * 0.3, -10.0), 3.5, Color("3ddc84"))
	_sparkle(c, p + Vector2(w * 0.62, -30.0 + sin(t * 5.0) * 4.0), 6.0, Color.WHITE)


static func _sparkle(c: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0.0, -s), p + Vector2(s * 0.3, -s * 0.3), p + Vector2(s, 0.0), p + Vector2(s * 0.3, s * 0.3),
		p + Vector2(0.0, s), p + Vector2(-s * 0.3, s * 0.3), p + Vector2(-s, 0.0), p + Vector2(-s * 0.3, -s * 0.3)]), col)


static func _aura(c: CanvasItem, center: Vector2, t: float, h: float, rx: float) -> void:
	for k in 5:
		var a := t * 1.7 + k * TAU / 5.0
		var p := center + Vector2(cos(a) * rx, sin(a) * h * 0.42)
		var sz := 9.0 + 4.0 * sin(t * 4.0 + k)
		_sparkle(c, p, sz, Color("fff1a8") if k % 2 == 0 else Color("ffd23f"))


static func _cape(c: CanvasItem, n: Vector2, length: float, sway: float) -> void:
	var red := Color("d92b3a")
	var dk := Color(0.55, 0.08, 0.15, 0.55)
	var pts := PackedVector2Array([
		n + Vector2(-46.0, 4.0), n + Vector2(34.0, 4.0), n + Vector2(40.0 + sway * 0.5, length * 0.55),
		n + Vector2(26.0 + sway, length), n + Vector2(-20.0 + sway * 0.7, length * 0.92), n + Vector2(-70.0 + sway, length)])
	c.draw_colored_polygon(pts, red)
	c.draw_colored_polygon(PackedVector2Array([
		n + Vector2(-30.0, 6.0), n + Vector2(20.0, 6.0), n + Vector2(6.0 + sway * 0.5, length * 0.85),
		n + Vector2(-50.0 + sway, length * 0.9)]), dk)
	c.draw_polyline(PackedVector2Array([pts[3], pts[4], pts[5]]), Color("ffc933"), 5.0, true)
