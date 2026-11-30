class_name StartFX
extends Control
## Efek visual halaman start (digambar lewat kode):
##   mode "back"     : berkas cahaya, awan melayang, gelembung cahaya (bokeh)
##   mode "symbols"  : simbol matematika melayang, muncul dengan efek membal
##   mode "sparkles" : kilau berkedip di sekitar logo

const SYMS := [
	{"g": "+", "p": Vector2(255, 170), "s": 84, "c": Color("ffc928"), "d": 1.10, "sp": 1.4, "ph": 0.0, "tilt": -0.15},
	{"g": "+", "p": Vector2(292, 262), "s": 56, "c": Color("46b5ff"), "d": 1.25, "sp": 1.7, "ph": 1.3, "tilt": 0.10},
	{"g": "=", "p": Vector2(352, 338), "s": 70, "c": Color("3ddc84"), "d": 1.40, "sp": 1.2, "ph": 2.1, "tilt": -0.08},
	{"g": "×", "p": Vector2(1215, 176), "s": 88, "c": Color("ff6bd6"), "d": 1.15, "sp": 1.3, "ph": 0.7, "tilt": 0.14},
	{"g": "3", "p": Vector2(1244, 298), "s": 78, "c": Color("ffa726"), "d": 1.30, "sp": 1.5, "ph": 2.8, "tilt": -0.10},
	{"g": "÷", "p": Vector2(1186, 404), "s": 72, "c": Color("a678ff"), "d": 1.45, "sp": 1.1, "ph": 1.9, "tilt": 0.12},
	{"g": "+", "p": Vector2(1050, 388), "s": 50, "c": Color("ff8f3d"), "d": 1.55, "sp": 1.8, "ph": 0.4, "tilt": 0.05},
	{"g": "−", "p": Vector2(1100, 104), "s": 64, "c": Color("46b5ff"), "d": 1.20, "sp": 1.6, "ph": 3.3, "tilt": -0.12},
	{"g": "7", "p": Vector2(1118, 232), "s": 60, "c": Color("3ddc84"), "d": 1.60, "sp": 1.25, "ph": 1.1, "tilt": 0.08},
]
const CLOUDS := [
	{"x": 120.0, "y": 125.0, "s": 1.1, "v": 14.0},
	{"x": 560.0, "y": 195.0, "s": 1.5, "v": 9.0},
	{"x": 980.0, "y": 105.0, "s": 0.9, "v": 18.0},
	{"x": 1350.0, "y": 165.0, "s": 1.2, "v": 11.0},
]
const SPARKS := [
	{"p": Vector2(318, 66), "s": 20.0, "sp": 2.4, "ph": 0.0},
	{"p": Vector2(968, 52), "s": 17.0, "sp": 2.9, "ph": 1.4},
	{"p": Vector2(1002, 258), "s": 14.0, "sp": 2.2, "ph": 2.6},
	{"p": Vector2(310, 244), "s": 13.0, "sp": 3.1, "ph": 0.9},
	{"p": Vector2(640, 20), "s": 12.0, "sp": 2.7, "ph": 3.7},
	{"p": Vector2(470, 300), "s": 11.0, "sp": 3.3, "ph": 2.0},
	{"p": Vector2(860, 300), "s": 12.0, "sp": 2.5, "ph": 4.4},
	{"p": Vector2(520, 130), "s": 10.0, "sp": 3.6, "ph": 5.1},
]

var mode := "back"
var t := 0.0
var _bokeh: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 18:
		_bokeh.append({
			"x": rng.randf_range(0.0, 1280.0), "y": rng.randf_range(0.0, 760.0),
			"r": rng.randf_range(4.0, 13.0), "v": rng.randf_range(8.0, 26.0),
			"a": rng.randf_range(0.14, 0.32), "w": rng.randf_range(0.5, 1.6),
		})


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	match mode:
		"back":
			_draw_back()
		"symbols":
			_draw_symbols()
		"sparkles":
			_draw_sparkles()


static func back_out(k: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)


func _draw_back() -> void:
	for i in 3:
		var sway := sin(t * 0.4 + i * 1.7) * 40.0
		var x0 := 700.0 + i * 220.0 + sway
		var a := 0.05 + 0.025 * sin(t * 0.7 + i)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0, -20), Vector2(x0 + 110.0, -20), Vector2(x0 - 330.0, 740), Vector2(x0 - 470.0, 740)]),
			Color(1.0, 0.98, 0.82, a))
	for c in CLOUDS:
		var cd: Dictionary = c
		var x := fposmod(t * float(cd["v"]) + float(cd["x"]), 1700.0) - 210.0
		var fade := clampf((x - 120.0) / 220.0, 0.0, 1.0)  # memudar di dekat papan petunjuk kiri
		UIKit.draw_cloud(self, Vector2(x, float(cd["y"])), float(cd["s"]), Color(1, 1, 1, 0.9 * fade))
	for b in _bokeh:
		var bd: Dictionary = b
		var y := fposmod(float(bd["y"]) - t * float(bd["v"]), 780.0) - 30.0
		var x: float = float(bd["x"]) + sin(t * float(bd["w"]) + float(bd["y"])) * 14.0
		var al: float = float(bd["a"]) * (0.7 + 0.3 * sin(t * 1.3 + float(bd["x"])))
		draw_circle(Vector2(x, y), float(bd["r"]), Color(1.0, 1.0, 0.9, al))


func _draw_symbols() -> void:
	var font := UIKit.bold_font()
	for s in SYMS:
		var sd: Dictionary = s
		var k := clampf((t - float(sd["d"])) / 0.6, 0.0, 1.0)
		if k <= 0.0:
			continue
		var sc := back_out(k)
		var sp: float = float(sd["sp"])
		var ph: float = float(sd["ph"])
		var bob := Vector2(sin(t * sp + ph) * 6.0, cos(t * sp * 0.8 + ph) * 10.0)
		var rot: float = sin(t * sp * 0.7 + ph) * 0.18 + float(sd["tilt"])
		var fs: int = int(float(sd["s"]) * 1.2)
		var glyph: String = sd["g"]
		var gw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base := Vector2(-gw / 2.0, (font.get_ascent(fs) - font.get_descent(fs)) / 2.0)
		var col: Color = sd["c"]
		draw_set_transform(sd["p"] + bob, rot, Vector2(sc, sc))
		draw_string_outline(font, base + Vector2(0, 7), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Color(0.05, 0.15, 0.4, 0.25))
		draw_string_outline(font, base, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 13, Color.WHITE)
		draw_string(font, base, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sparkles() -> void:
	if t < 1.2:
		return
	for s in SPARKS:
		var sd: Dictionary = s
		var k := pow(maxf(0.0, sin(t * float(sd["sp"]) + float(sd["ph"]))), 3.0)
		if k < 0.02:
			continue
		var c: Vector2 = sd["p"]
		var r: float = float(sd["s"]) * k
		draw_circle(c, r * 0.9, Color(1.0, 0.95, 0.6, 0.20 * k))
		var pts := PackedVector2Array()
		for i in 8:
			var a := float(i) * PI / 4.0
			var rr: float = r if i % 2 == 0 else r * 0.26
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color(1, 1, 1, 0.95))
