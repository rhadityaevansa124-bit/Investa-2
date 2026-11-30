class_name EndingFX
extends Node2D
## Efek layar ending: confetti (meriam + hujan), kembang api, kilau, dan simbol matematika
## yang melayang. Semua digambar lewat kode (tanpa tekstur tambahan).
##
## Dipakai oleh scripts/ending.gd:
##   emit_confetti(asal, jumlah, sudut, sebaran, kecepatan_min, kecepatan_maks)
##   launch_firework(posisi, warna)
##   glints  = daftar kilau tetap ({p, r, period, phase, col})
##   rain    = true -> confetti turun pelan terus-menerus
##   full_fx = false -> hanya confetti ringan (untuk perangkat yang berat)

const W := 1280.0
const H := 720.0
const MAX_CONFETTI := 260
const PALETTE: Array[Color] = [
	Color("ffd447"), Color("ff6b6b"), Color("65d6ff"),
	Color("9be564"), Color("c58bff"), Color("ff9fcb"),
]
const SYMBOLS: Array[String] = ["+", "-", "×", "÷", "=", "1", "2", "3", "5", "7", "9"]

var full_fx := true
var rain := false
var glints: Array[Dictionary] = []

var _t := 0.0
var _confetti: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _floaters: Array[Dictionary] = []
var _rain_acc := 0.0


func _ready() -> void:
	for i in 12:
		_floaters.append({
			"x": randf_range(50.0, W - 50.0),
			"y": randf_range(0.0, H),
			"sp": randf_range(14.0, 30.0),
			"ph": randf() * TAU,
			"sym": SYMBOLS[randi() % SYMBOLS.size()],
			"sz": randi_range(28, 46),
			"col": PALETTE[randi() % PALETTE.size()],
		})


# ---------------- API ----------------
func emit_confetti(origin: Vector2, n: int, angle: float, spread: float, speed_min: float, speed_max: float) -> void:
	for i in n:
		if _confetti.size() >= MAX_CONFETTI:
			return
		var a := angle + randf_range(-spread, spread)
		var sp := randf_range(speed_min, speed_max)
		_confetti.append({
			"p": origin + Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0)),
			"v": Vector2(cos(a), sin(a)) * sp,
			"rot": randf() * TAU,
			"spin": randf_range(-9.0, 9.0),
			"w": randf_range(6.0, 11.0),
			"h": randf_range(10.0, 17.0),
			"col": PALETTE[randi() % PALETTE.size()],
			"ph": randf() * TAU,
			"fl": randf_range(5.0, 11.0),
		})


func launch_firework(pos: Vector2, col: Color) -> void:
	var vels: Array[Vector2] = []
	var n := 30
	for i in n:
		var a := TAU * float(i) / float(n) + randf_range(-0.07, 0.07)
		vels.append(Vector2(cos(a), sin(a)) * randf_range(120.0, 230.0))
	_bursts.append({"p": pos, "col": col, "age": 0.0, "vel": vels})


func clear_all() -> void:
	_confetti.clear()
	_bursts.clear()


# ---------------- Simulasi ----------------
func _process(delta: float) -> void:
	_t += delta

	if rain and full_fx:
		_rain_acc += delta * 12.0
		while _rain_acc >= 1.0:
			_rain_acc -= 1.0
			emit_confetti(Vector2(randf_range(0.0, W), -20.0), 1, PI / 2.0, 0.25, 40.0, 110.0)

	var kept: Array[Dictionary] = []
	for c in _confetti:
		var v: Vector2 = c["v"]
		v.y += 300.0 * delta
		v *= maxf(0.0, 1.0 - 2.3 * delta)   # hambatan udara: kecepatan jatuh akhir ~130 px/s
		v.x += sin(_t * 2.1 + float(c["ph"])) * 26.0 * delta
		c["v"] = v
		c["p"] = (c["p"] as Vector2) + v * delta
		c["rot"] = float(c["rot"]) + float(c["spin"]) * delta
		if (c["p"] as Vector2).y < H + 30.0:
			kept.append(c)
	_confetti = kept

	var live: Array[Dictionary] = []
	for b in _bursts:
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) < 1.4:
			live.append(b)
	_bursts = live

	queue_redraw()


# ---------------- Gambar ----------------
func _draw() -> void:
	if full_fx:
		_draw_floaters()
	_draw_bursts()
	_draw_confetti()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if full_fx:
		for g in glints:
			RegionFX.glint(self, g["p"] as Vector2, float(g["r"]), _t, float(g["period"]), float(g["phase"]), g["col"] as Color)


func _draw_floaters() -> void:
	var font := ModalPopup.ui_font()
	for f in _floaters:
		var y := fposmod(float(f["y"]) - _t * float(f["sp"]), H + 100.0) - 50.0
		var x := float(f["x"]) + sin(_t * 0.8 + float(f["ph"])) * 18.0
		var fade := clampf(sin(y / H * PI), 0.0, 1.0)
		var col: Color = f["col"]
		var sz: int = f["sz"]
		var txt: String = f["sym"]
		draw_string_outline(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(0.2, 0.1, 0.35, 0.35 * fade))
		draw_string(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(col.r, col.g, col.b, 0.55 * fade))


func _draw_confetti() -> void:
	for c in _confetti:
		var flip := cos(_t * float(c["fl"]) + float(c["ph"]))
		draw_set_transform(c["p"] as Vector2, float(c["rot"]), Vector2(1.0, flip))
		var col: Color = c["col"]
		var shade := 0.72 + 0.28 * absf(flip)
		var w: float = c["w"]
		var h: float = c["h"]
		draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(col.r * shade, col.g * shade, col.b * shade, 1.0))


func _draw_bursts() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for b in _bursts:
		var age: float = b["age"]
		var origin: Vector2 = b["p"]
		var col: Color = b["col"]
		var life := clampf(1.0 - age / 1.4, 0.0, 1.0)
		if age < 0.16:
			var f := 1.0 - age / 0.16
			draw_circle(origin, 34.0 * (1.0 - f * 0.4), Color(1, 1, 0.9, 0.5 * f))
		var travel := (1.0 - exp(-2.4 * age)) / 2.4
		for v in (b["vel"] as Array[Vector2]):
			var pos := origin + v * travel + Vector2(0.0, 70.0 * age * age)
			var tail := pos - v.normalized() * (14.0 * life)
			draw_line(tail, pos, Color(col.r, col.g, col.b, 0.55 * life), 2.0, true)
			draw_circle(pos, 3.2 * life + 0.6, Color(1.0, 0.98, 0.85, life))
			draw_circle(pos, 6.0 * life, Color(col.r, col.g, col.b, 0.28 * life))


# ---------------- Sinar cahaya (aditif) ----------------
class Rays extends Node2D:
	## Berkas cahaya berputar pelan dari belakang karakter utama.
	var origin := Vector2(640.0, 330.0)
	var strength := 0.0
	var _t := 0.0

	func _ready() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _process(delta: float) -> void:
		_t += delta
		if strength > 0.01:
			queue_redraw()

	func _draw() -> void:
		if strength <= 0.01:
			return
		var n := 14
		for i in n:
			var a0 := _t * 0.12 + TAU * float(i) / float(n)
			var half := TAU / float(n) * 0.17
			var reach := 1200.0
			var p1 := origin + Vector2(cos(a0 - half), sin(a0 - half)) * reach
			var p2 := origin + Vector2(cos(a0 + half), sin(a0 + half)) * reach
			var a := strength * (0.11 + 0.05 * sin(_t * 1.7 + float(i) * 1.3))
			var c0 := Color(1.0, 0.95, 0.7, a)
			var c1 := Color(1.0, 0.95, 0.7, 0.0)
			draw_polygon(PackedVector2Array([origin, p1, p2]), PackedColorArray([c0, c1, c1]))
