class_name RegionFX
extends RefCounted
## Animasi latar untuk tiap wilayah. Semuanya digambar lewat kode dari satu nilai waktu `t`
## (tanpa node tambahan, tanpa simpan status), dipanggil dari Region._draw():
##   draw_back()  -> di atas gambar latar, di belakang tanah/hiasan/karakter
##   draw_front() -> di atas tanah (daun jatuh, kupu-kupu, kunang-kunang), di bawah karakter
## Goyangan pohon & riak air dikerjakan shader (shaders/bg_sway.gdshader) lewat bg_params().
##
## Hutan : berkas cahaya matahari, debu cahaya, daun berguguran, kupu-kupu, pohon bergoyang
## Desa  : asap cerobong, kilau jendela, burung terbang, kupu-kupu, kelopak bunga
## Pulau : perahu layar, ikan melompat, kilau air, camar, awan berarak, laut beriak
## Kastil: bintang berkelip, kilau kristal, bintang jatuh, kunang-kunang, debu ajaib

const W := 1280.0
const H := 720.0
const BG_PARALLAX := 0.45   # harus sama dengan BgLayer.PARALLAX
const GROUND_Y := 560.0     # harus sama dengan Region.GROUND_Y


# ================= Parameter shader latar =================
static func bg_params(idx: int) -> Dictionary:
	match idx:
		0:
			return {"sway": 0.0065, "sway_speed": 1.0}
		1:
			return {"sway": 0.0030, "sway_speed": 1.2}
		2:
			return {"sway": 0.0, "water_amp": 0.0035, "water_top": 0.59, "water_bottom": 0.84}
	return {}


static func draw_back(c: CanvasItem, idx: int, t: float, cx: float) -> void:
	match idx:
		0:
			_hutan_back(c, t, cx)
		1:
			_desa_back(c, t, cx)
		2:
			_pulau_back(c, t, cx)
		3:
			_kastil_back(c, t, cx)


static func draw_front(c: CanvasItem, idx: int, t: float, cx: float) -> void:
	match idx:
		0:
			_hutan_front(c, t, cx)
		1:
			_desa_front(c, t, cx)
		2:
			_pulau_front(c, t, cx)
		3:
			_kastil_front(c, t, cx)


# ================= Bantu =================
static func _h(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + 4.1414) * 43758.5453, 1.0)


## Titik (u, v: 0..1) pada salinan latar ke-k (0..2), mengikuti cermin dan parallax.
static func bgp(cx: float, k: int, u: float, v: float) -> Vector2:
	var shift := cx * BG_PARALLAX
	var kk := floori((cx - 640.0 + shift) / W) + k
	var x := kk * W - shift
	var px := x + u * W
	if posmod(kk, 2) != 0:
		px = x + W - u * W
	return Vector2(px, v * H)


static func _on_screen(p: Vector2, cx: float, margin: float = 160.0) -> bool:
	return p.x > cx - 640.0 - margin and p.x < cx + 640.0 + margin


## Bintang 4 sudut.
static func sparkle(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	if r < 0.8:
		return
	var w := r * 0.2
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -r), p + Vector2(w, -w), p + Vector2(r, 0), p + Vector2(w, w),
		p + Vector2(0, r), p + Vector2(-w, w), p + Vector2(-r, 0), p + Vector2(-w, -w)]), col)


## Kilau sesaat yang berulang (mis. di jendela atau kristal).
static func glint(c: CanvasItem, p: Vector2, r: float, t: float, period: float, phase: float, col: Color) -> void:
	var q := fposmod(t / period + phase, 1.0)
	if q > 0.22:
		return
	var s := sin(q / 0.22 * PI)
	c.draw_circle(p, r * 0.7 * s, Color(col.r, col.g, col.b, 0.22 * s))
	sparkle(c, p, r * s, Color(col.r, col.g, col.b, 0.95 * s))


static func _leaf(c: CanvasItem, p: Vector2, ang: float, flip: float, size: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		var q := Vector2(cos(a) * size, sin(a) * size * 0.42 * flip)
		pts.append(p + q.rotated(ang))
	c.draw_colored_polygon(pts, col)
	c.draw_line(p + Vector2(-size, 0).rotated(ang), p + Vector2(size, 0).rotated(ang), col.darkened(0.25), 1.5)


## Daun / kelopak yang jatuh pelan sambil berputar dan terbawa angin ke kiri.
static func falling(c: CanvasItem, t: float, cx: float, n: int, seed_i: int, colors: Array, size: float) -> void:
	var left := cx - 640.0
	for i in n:
		var period := 9.0 + 6.0 * _h(seed_i + i * 3)
		var p := fposmod(t / period + _h(seed_i + i * 5 + 1), 1.0)
		var x0 := _h(seed_i + i * 7 + 2) * 1400.0
		var x := fposmod(x0 - p * 240.0 + sin(p * TAU * 2.0 + float(i)) * 38.0 - cx * 0.85, 1400.0) - 60.0 + left
		var y := -24.0 + p * (GROUND_Y + 10.0)
		var al := smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.86, 1.0, p))
		var col: Color = colors[i % colors.size()]
		col.a = al
		var ang := sin(p * TAU * 3.0 + float(i) * 1.3) * 0.9 + 0.4
		var flip := 0.3 + 0.7 * absf(cos(p * TAU * 4.0 + float(i)))
		_leaf(c, Vector2(x, y), ang, flip, size * (0.8 + 0.4 * _h(seed_i + i)), col)


## Bintik cahaya / debu melayang yang berkedip pelan.
static func motes(c: CanvasItem, t: float, cx: float, n: int, seed_i: int, col: Color, y_min: float, y_max: float) -> void:
	var left := cx - 640.0
	for i in n:
		var x := left + fposmod(_h(seed_i + i * 3) * 1400.0 - cx * 0.7, 1400.0) - 60.0
		var y := lerpf(y_min, y_max, _h(seed_i + i * 5 + 1))
		var pos := Vector2(x, y) + Vector2(sin(t * 0.4 + float(i) * 1.7) * 30.0, cos(t * 0.33 + float(i) * 2.1) * 22.0)
		var tw := 0.5 + 0.5 * sin(t * 1.5 + float(i) * 3.1)
		var a := 0.15 + 0.5 * tw
		c.draw_circle(pos, 6.0, Color(col.r, col.g, col.b, a * 0.25))
		c.draw_circle(pos, 2.2, Color(col.r, col.g, col.b, a))


static func _butterfly(c: CanvasItem, p: Vector2, flap: float, col: Color, s: float) -> void:
	var f := 0.22 + 0.78 * absf(flap)
	var dark := Color("3b2a20")
	c.draw_set_transform(p, 0.0, Vector2(f, 1.0))
	for sd in 2:
		var side := -1.0 + 2.0 * float(sd)
		c.draw_circle(Vector2(side * 7.0 * s, -5.0 * s), 6.5 * s, col)
		c.draw_circle(Vector2(side * 5.5 * s, 4.5 * s), 4.5 * s, col.darkened(0.15))
		c.draw_circle(Vector2(side * 7.5 * s, -6.0 * s), 2.0 * s, Color(1, 1, 1, 0.75))
	c.draw_set_transform(p, 0.0, Vector2.ONE)
	c.draw_rect(Rect2(-1.5 * s, -6.0 * s, 3.0 * s, 12.0 * s), dark)
	c.draw_line(Vector2(0, -6.0 * s), Vector2(-4.0 * s, -11.0 * s), dark, 1.2)
	c.draw_line(Vector2(0, -6.0 * s), Vector2(4.0 * s, -11.0 * s), dark, 1.2)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func butterflies(c: CanvasItem, t: float, cx: float, n: int, seed_i: int, palette: Array, y_base: float) -> void:
	var left := cx - 640.0
	for i in n:
		var spd := 26.0 + 14.0 * _h(seed_i + i)
		var x := left + fposmod(_h(seed_i + i * 5 + 2) * 1500.0 + t * spd - cx * 0.8, 1500.0) - 110.0
		var y := y_base + float(i) * 22.0 + sin(t * 0.9 + float(i) * 2.0) * 38.0 + sin(t * 2.6 + float(i)) * 9.0
		var flap := sin(t * (12.0 + float(i)) + float(i))
		var col: Color = palette[i % palette.size()]
		_butterfly(c, Vector2(x, y), flap, col, 1.0)


## Burung (atau camar) terbang melintasi layar dengan kepakan sayap.
static func birds(c: CanvasItem, t: float, cx: float, n: int, seed_i: int, col: Color, y0: float, speed: float, size: float) -> void:
	var left := cx - 640.0
	for i in n:
		var sp := speed * (0.85 + 0.3 * _h(seed_i + i))
		var x := left + fposmod(_h(seed_i + i * 3) * 1800.0 + t * sp - cx * 0.3, 1800.0) - 260.0
		var y := y0 + float(i) * 38.0 + sin(t * 0.8 + float(i) * 1.9) * 14.0
		var w := sin(t * (7.0 + float(i) * 0.7) + float(i) * 2.0)
		var tip := (-3.0 - 7.0 * w) * size
		var wx := 12.0 * size
		c.draw_polyline(PackedVector2Array([
			Vector2(x - wx, y + tip), Vector2(x - wx * 0.45, y + tip * 0.35 - size), Vector2(x, y + 1.5 * size),
			Vector2(x + wx * 0.45, y + tip * 0.35 - size), Vector2(x + wx, y + tip)]), col, 2.4 * size, true)


# ================= HUTAN =================
static func _hutan_back(c: CanvasItem, t: float, cx: float) -> void:
	# Berkas cahaya matahari menembus dedaunan; terang-redupnya berdenyut pelan.
	var rays := [Vector3(0.58, 0.060, 0.2), Vector3(0.70, 0.085, 1.7), Vector3(0.84, 0.055, 3.1)]
	for ri in rays.size():
		var r: Vector3 = rays[ri]
		var pulse := 0.5 + 0.5 * sin(t * 0.6 + r.z * 2.0)
		var a := 0.04 + 0.08 * pulse
		var slant := 0.20 + 0.02 * sin(t * 0.35 + r.z)
		for k in 3:
			var p_tl := bgp(cx, k, r.x, 0.0)
			var p_tr := bgp(cx, k, r.x + r.y, 0.0)
			var p_bl := bgp(cx, k, r.x - slant, 0.82)
			var p_br := bgp(cx, k, r.x + r.y - slant + 0.07, 0.82)
			if not (_on_screen(p_tl, cx, 500.0) or _on_screen(p_bl, cx, 500.0)):
				continue
			var top := Color(1.0, 0.96, 0.70, a)
			var bot := Color(1.0, 0.96, 0.70, 0.0)
			c.draw_polygon(PackedVector2Array([p_tl, p_tr, p_br, p_bl]), PackedColorArray([top, top, bot, bot]))


static func _hutan_front(c: CanvasItem, t: float, cx: float) -> void:
	motes(c, t, cx, 14, 100, Color(1.0, 0.95, 0.6), 110.0, GROUND_Y - 120.0)
	falling(c, t, cx, 9, 200, [Color("7bd34f"), Color("ffb347"), Color("c6e04a"), Color("e8803a")], 9.0)
	butterflies(c, t, cx, 3, 300, [Color("ff7eb6"), Color("ffd23f"), Color("6ec6ff")], GROUND_Y - 210.0)


# ================= DESA =================
static func _desa_back(c: CanvasItem, t: float, cx: float) -> void:
	for k in 3:
		# Asap mengepul dari cerobong rumah
		var a := bgp(cx, k, 0.654, 0.07)
		if _on_screen(a, cx, 100.0):
			for i in 6:
				var p := fposmod(t / 4.5 + float(i) / 6.0, 1.0)
				var pos := a + Vector2(p * 55.0 + sin(p * 6.0 + float(i)) * 8.0, -p * 120.0 - 4.0)
				var al := smoothstep(0.0, 0.12, p) * (1.0 - p) * 0.55
				c.draw_circle(pos, 6.0 + p * 20.0, Color(0.96, 0.96, 0.98, al))
		# Kilau di kaca jendela rumah
		var w1 := bgp(cx, k, 0.508, 0.267)
		var w2 := bgp(cx, k, 0.673, 0.400)
		if _on_screen(w1, cx, 100.0):
			glint(c, w1, 13.0, t, 5.0, 0.10, Color(1, 1, 0.9))
		if _on_screen(w2, cx, 100.0):
			glint(c, w2, 11.0, t, 5.0, 0.55, Color(1, 1, 0.9))
	birds(c, t, cx, 3, 400, Color(0.18, 0.24, 0.32, 0.9), 70.0, 55.0, 1.0)


static func _desa_front(c: CanvasItem, t: float, cx: float) -> void:
	falling(c, t, cx, 7, 500, [Color("ffb3cf"), Color("ffffff"), Color("ffd6e6")], 6.5)
	butterflies(c, t, cx, 2, 600, [Color("ffd23f"), Color("ff9f6b")], GROUND_Y - 120.0)


# ================= PULAU =================
static func _sailboat(c: CanvasItem, p: Vector2, t: float, s: float) -> void:
	var roll := sin(t * 1.3) * 0.05
	# Buih di belakang perahu
	for j in 3:
		var fa := 0.5 - 0.15 * float(j)
		c.draw_line(Vector2(p.x - 40.0 * s - float(j) * 22.0 * s, p.y + 14.0 * s),
			Vector2(p.x - 26.0 * s - float(j) * 22.0 * s, p.y + 14.0 * s), Color(1, 1, 1, fa), 3.0, true)
	c.draw_set_transform(p, roll, Vector2(s, s))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-34, 0), Vector2(34, 0), Vector2(24, 14), Vector2(-24, 14)]), Color("8a4f2a"))
	c.draw_rect(Rect2(-33, 0, 66, 4), Color("ffe9c7"))
	c.draw_line(Vector2(0, 0), Vector2(0, -72), Color("5a3b22"), 3.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(3, -68), Vector2(3, -8), Vector2(40, -8)]), Color("ffffff"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-3, -58), Vector2(-3, -8), Vector2(-28, -8)]), Color("ffe08a"))
	var fl := sin(t * 6.0) * 3.0
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, -72), Vector2(-14, -68.0 + fl), Vector2(0, -63)]), Color("ff5d5d"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _fish_jump(c: CanvasItem, t: float, cx: float) -> void:
	var left := cx - 640.0
	var cycle := 8.5
	var n := floori(t / cycle)
	var s := fposmod(t, cycle)
	if s > 2.4:
		return
	var x0 := left + 220.0 + _h(n * 3 + 11) * 760.0
	var y0 := H * (0.64 + 0.06 * _h(n * 5 + 3))
	var dx := 130.0
	var hgt := 100.0
	# Cincin riak di tempat melompat dan mendarat
	var rings := [Vector3(x0, 0.0, 0.9), Vector3(x0 + dx, 1.4, 1.0)]
	for ri in rings.size():
		var rg: Vector3 = rings[ri]
		var rr := (s - rg.y) / rg.z
		if rr < 0.0 or rr > 1.0:
			continue
		c.draw_set_transform(Vector2(rg.x, y0 + 6.0), 0.0, Vector2(1.0, 0.32))
		c.draw_arc(Vector2.ZERO, 8.0 + rr * 34.0, 0.0, TAU, 28, Color(1, 1, 1, (1.0 - rr) * 0.8), 3.0, true)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if s > 1.4:
		return
	var q := s / 1.4
	var pos := Vector2(x0 + q * dx, y0 - sin(q * PI) * hgt)
	var vel := Vector2(dx, -cos(q * PI) * hgt * PI)
	var ang := vel.angle()
	var wig := sin(t * 28.0) * 4.0
	c.draw_set_transform(pos, ang, Vector2.ONE)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-9, 0), Vector2(-25, -10.0 + wig), Vector2(-25, 10.0 + wig)]), Color("ff8a3d"))
	c.draw_set_transform(pos, ang, Vector2(1.0, 0.55))
	c.draw_circle(Vector2.ZERO, 14.0, Color("ff8a3d"))
	c.draw_circle(Vector2(0, 5.0), 9.0, Color("ffe0b0"))
	c.draw_set_transform(pos, ang, Vector2.ONE)
	c.draw_circle(Vector2(8, -2), 2.4, Color.WHITE)
	c.draw_circle(Vector2(8.6, -2), 1.3, Color("1d2b64"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _pulau_back(c: CanvasItem, t: float, cx: float) -> void:
	var left := cx - 640.0
	# Awan tambahan berarak pelan
	for i in 3:
		var x := left + fposmod(float(i) * 620.0 + t * (8.0 + 4.0 * float(i)) - cx * 0.2, 1700.0) - 220.0
		var y := 38.0 + float(i) * 52.0 + sin(t * 0.3 + float(i)) * 4.0
		UIKit.draw_cloud(c, Vector2(x, y), 0.8 + 0.22 * float(i), Color(1, 1, 1, 0.9))
	# Kilau matahari di permukaan air
	for i in 26:
		var px := left + fposmod(_h(i * 3 + 1) * 1500.0 - cx * BG_PARALLAX, 1400.0) - 60.0
		var py := H * (0.595 + 0.19 * _h(i * 5 + 2))
		var q := fposmod(t * 0.35 + _h(i * 7 + 3) * 5.0, 1.0)
		var s := pow(maxf(sin(q * PI), 0.0), 6.0)
		if s < 0.08:
			continue
		sparkle(c, Vector2(px, py), 5.0 + 6.0 * s, Color(1, 1, 1, 0.9 * s))
	# Perahu layar berlayar pelan, naik-turun di ombak
	var bx := left + fposmod(300.0 + t * 16.0 - cx * BG_PARALLAX, 1500.0) - 120.0
	_sailboat(c, Vector2(bx, 452.0 + sin(t * 1.7) * 3.0), t, 1.0)
	_fish_jump(c, t, cx)
	birds(c, t, cx, 3, 700, Color(1, 1, 1, 0.95), 70.0, 42.0, 1.1)


static func _pulau_front(c: CanvasItem, t: float, cx: float) -> void:
	falling(c, t, cx, 5, 800, [Color("ff8fb1"), Color("ffd23f"), Color("ffffff")], 7.0)


# ================= KASTIL =================
static func _kastil_back(c: CanvasItem, t: float, cx: float) -> void:
	var left := cx - 640.0
	# Bintang berkelip
	for i in 34:
		var px := left + fposmod(_h(i * 3 + 1) * 1450.0 - cx * BG_PARALLAX, 1400.0) - 60.0
		var py := 14.0 + _h(i * 5 + 2) * 180.0
		var q := 0.5 + 0.5 * sin(t * (0.9 + _h(i * 7 + 3) * 1.6) + _h(i * 11 + 4) * 20.0)
		var r := 2.0 + 4.0 * _h(i * 13 + 5)
		sparkle(c, Vector2(px, py), r * (0.35 + 0.8 * q), Color(1, 0.97, 0.8, 0.25 + 0.7 * q))
	# Cahaya bulan berdenyut + kilau kristal di puncak kastil
	var gems := [Vector3(0.783, 0.348, 26.0), Vector3(0.212, 0.399, 20.0), Vector3(0.501, 0.489, 14.0)]
	for k in 3:
		var m := bgp(cx, k, 0.765, 0.197)
		if _on_screen(m, cx, 200.0):
			var pulse := 1.0 + 0.12 * sin(t * 0.9)
			c.draw_circle(m, 140.0 * pulse, Color(1, 0.95, 0.7, 0.03))
			c.draw_circle(m, 100.0 * pulse, Color(1, 0.95, 0.7, 0.04))
			c.draw_circle(m, 66.0 * pulse, Color(1, 0.95, 0.75, 0.05))
		for gi in gems.size():
			var g: Vector3 = gems[gi]
			var gp := bgp(cx, k, g.x, g.y)
			if _on_screen(gp, cx, 100.0):
				glint(c, gp, g.z, t, 3.2, float(gi) * 0.31, Color(1, 0.9, 0.6))
	# Bintang jatuh tiap beberapa detik
	var cyc := 6.5
	var n := floori(t / cyc)
	var q2 := fposmod(t, cyc) / 1.1
	if q2 <= 1.0:
		var start := Vector2(left + 380.0 + _h(n * 3 + 1) * 800.0, 30.0 + _h(n * 5 + 2) * 110.0)
		var dir := Vector2(-0.82, 0.57)
		var head := start + dir * (q2 * 470.0)
		var fade := sin(q2 * PI)
		for j in 9:
			var a := head - dir * (float(j) * 15.0)
			var b := head - dir * (float(j + 1) * 15.0)
			c.draw_line(a, b, Color(1, 0.97, 0.85, fade * (1.0 - float(j) / 9.0) * 0.85), 4.0 - float(j) * 0.35, true)
		c.draw_circle(head, 4.5, Color(1, 1, 0.95, fade))
		sparkle(c, head, 10.0 * fade, Color(1, 1, 0.9, fade))


static func _kastil_front(c: CanvasItem, t: float, cx: float) -> void:
	var left := cx - 640.0
	# Kunang-kunang berpendar
	for i in 14:
		var x := left + fposmod(_h(i * 3 + 1) * 1400.0 - cx * 0.8, 1400.0) - 60.0
		var y := 300.0 + _h(i * 5 + 2) * 260.0
		var pos := Vector2(x, y) + Vector2(sin(t * 0.5 + float(i) * 1.9) * 40.0, cos(t * 0.42 + float(i) * 2.7) * 28.0)
		var g := pow(0.5 + 0.5 * sin(t * 1.6 + float(i) * 4.0), 2.0)
		c.draw_circle(pos, 12.0, Color(1.0, 0.95, 0.5, 0.18 * g))
		c.draw_circle(pos, 6.0, Color(1.0, 0.95, 0.5, 0.35 * g))
		c.draw_circle(pos, 2.5, Color(1.0, 1.0, 0.75, 0.3 + 0.7 * g))
	# Debu ajaib naik dari tanah
	var cols := [Color("ff9ed8"), Color("8fe9ff"), Color("ffe58a")]
	for i in 9:
		var life := 5.0 + 3.0 * _h(i * 7 + 1)
		var p := fposmod(t / life + _h(i * 3 + 2), 1.0)
		var x := left + fposmod(_h(i * 5 + 3) * 1400.0 - cx * 0.9, 1400.0) - 60.0 + sin(p * 7.0 + float(i)) * 18.0
		var y := GROUND_Y - 20.0 - p * 300.0
		var col: Color = cols[i % cols.size()]
		col.a = sin(p * PI) * 0.9
		sparkle(c, Vector2(x, y), 4.0 + 3.0 * _h(i * 11 + 4), col)
