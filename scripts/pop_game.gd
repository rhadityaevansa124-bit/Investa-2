class_name PopGame
extends Control
## Mini game "Pecah Balon!" - tampilan layar penuh mengikuti desain referensi.
## Balon berisi soal naik dari bawah. Ketuk balon yang hasilnya sama dengan angka Target.
## Pecahkan sejumlah balon yang benar untuk menang. Balon yang salah mengurangi hitungan.
##
## Aset ada di res://assets/pop/ (dipotong dari gambar referensi oleh tools/make_pop_assets.py):
## bg_pop.jpg (latar + papan judul + bingkai, tanpa teks dinamis), balloon_*.png (balon tanpa
## teks), btn_tutup / btn_bicara / btn_close.png. Tombol Peta memakai res://assets/flash/btn_peta.png,
## panel hasil memakai title.png & banner.png dari res://assets/catch/.
## Teks dinamis (instruksi, angka Target, angka Pecah, soal di balon) digambar lewat kode.
## Semua koordinat memakai piksel gambar referensi (1672 x 941) lalu diskalakan ke layar
## 1280 x 720 oleh konstanta S.
## Dipakai oleh MiniGame (scripts/mini_game.gd) lewat setup(...).

signal won(popped: int)
signal closed

const VIEW := Vector2(1280, 720)
const S := 1280.0 / 1672.0

# Area bingkai tempat balon naik (piksel referensi). Balon dipotong di tepi area ini.
const FIELD := Rect2(195, 266, 1282, 492)
const BALLOON_FILES := [
	"res://assets/pop/balloon_green.png",
	"res://assets/pop/balloon_purple.png",
	"res://assets/pop/balloon_red.png",
	"res://assets/pop/balloon_blue.png",
]
const BALLOON_COLORS := [Color("2fa63a"), Color("7b3fc4"), Color("d3303c"), Color("1f6fe0")]
const SPRITE_SIZE := Vector2(240, 380)    # ukuran sprite balon (piksel referensi)
const SPRITE_ANCHOR := Vector2(120, 105)  # pusat badan balon di dalam sprite
const HIT_RADIUS := 92.0

# Posisi UI (piksel referensi)
const R_PETA := Rect2(26, 26, 217, 85)
const R_TUTUP := Rect2(649, 786, 374, 122)
const R_BICARA := Rect2(1394, 801, 244, 100)
const R_CLOSE := Rect2(1452, 110, 129, 129)
const BUTTONS := {"peta": R_PETA, "tutup": R_TUTUP, "bicara": R_BICARA, "close": R_CLOSE}
const BUTTON_FILES := {
	"peta": "res://assets/flash/btn_peta.png",
	"tutup": "res://assets/pop/btn_tutup.png",
	"bicara": "res://assets/pop/btn_bicara.png",
	"close": "res://assets/pop/btn_close.png",
}
const C_BANNER_1 := Vector2(836, 190)
const C_BANNER_2 := Vector2(836, 224)
const C_TARGET := Vector2(482, 194)
const C_POPPED := Vector2(1360, 194)

const BROWN_DARK := Color("5a2d0c")
const BROWN_TEXT := Color("4b2a10")
const CREAM := Color("fff7e6")
const NAVY := Color("0f3f6b")
const YELLOW := Color("ffd62e")

static var _tex_cache := {}

var level := 0
var region := 0
var op := "mul"

var state := "play"          # play, won
var target := 0
var need := 0
var got := 0
var balloons: Array = []     # Dictionary: p, v, ph, ok, text, ci, age
var bursts: Array = []       # Dictionary: p, t, col
var fx_text: Array = []      # Dictionary: p, t, s, c
var spawn_t := 0.0
var t := 0.0
var bump_target := 0.0
var bump_got := 0.0
var shake_t := 1.0
var result_t := 0.0
var pressed_btn := ""
var hover_btn := ""
var font: Font
var _field: Control


# ================= Siapkan =================
func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fp := "res://assets/fonts/Poppins-Bold.ttf"
	font = load(fp) if ResourceLoader.exists(fp) else UIKit.bold_font()
	# area balon: anak Control dengan pemotongan, supaya balon "muncul" dari bawah bingkai
	_field = Control.new()
	_field.position = FIELD.position * S
	_field.size = FIELD.size * S
	_field.clip_contents = true
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.draw.connect(_draw_field)
	add_child(_field)


## Dipanggil MiniGame setelah node ditambahkan. `lvl` = nomor teman (makin besar makin sulit).
func setup(lvl: int, region_idx: int) -> void:
	level = lvl
	region = region_idx
	var r: Dictionary = GameState.regions[region_idx]
	op = str(r["op"])
	_restart()


func _restart() -> void:
	state = "play"
	target = _pick_value()
	need = 5 + level / 2
	got = 0
	balloons = []
	bursts = []
	fx_text = []
	spawn_t = 0.2
	t = 0.0
	bump_target = 1.0
	bump_got = 0.0
	shake_t = 1.0
	result_t = 0.0
	pressed_btn = ""
	queue_redraw()


# ================= Soal =================
func _pick_value() -> int:
	match op:
		"add":
			return randi_range(5, 10 + level)
		"sub":
			return randi_range(2, 7 + level)
		"mul":
			var vs := [6, 8, 10, 12, 9, 15, 16]
			return int(vs[randi() % vs.size()])
	return randi_range(2, 7)


func _expr(v: int) -> String:
	match op:
		"add":
			var a := randi_range(1, v - 1)
			return "%d+%d" % [a, v - a]
		"sub":
			var b := randi_range(1, 6)
			return "%d-%d" % [v + b, b]
		"mul":
			var ds: Array = []
			for d in range(2, v):
				if v % d == 0 and v / d >= 2:
					ds.append(d)
			if ds.is_empty():
				return "%d×1" % v
			var pick: int = ds[randi() % ds.size()]
			return "%d×%d" % [pick, v / pick]
	var b2 := randi_range(2, 5)
	return "%d÷%d" % [v * b2, b2]


func _pick_wrong() -> int:
	for i in 30:
		var w := _pick_value()
		if w != target:
			return w
	return target + 1


func _line1() -> String:
	return "Ketuk balon yang hasilnya %d." % target


func _line2() -> String:
	return "Pecahkan %d balon yang benar!" % need


# ================= Memuat gambar =================
static func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tx: Texture2D = null
	if ResourceLoader.exists(path):
		tx = load(path)
	elif FileAccess.file_exists(path):
		# cadangan jika Godot belum selesai mengimpor gambar
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tx = ImageTexture.create_from_image(img)
	_tex_cache[path] = tx
	return tx


## Gambar sprite pada kotak berkoordinat gambar referensi.
func _spr(path: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	var tx := _tex(path)
	if tx != null:
		draw_texture_rect(tx, Rect2(r.position * S, r.size * S), false, mod)


# ================= Input =================
func _btn_at(p: Vector2) -> String:
	for key: String in BUTTONS:
		var r: Rect2 = BUTTONS[key]
		if r.has_point(p):
			return key
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var key := _btn_at((event as InputEventMouseMotion).position / S)
		if key != hover_btn and key != "" and state != "won":
			AudioManager.play_sfx("hover")
		hover_btn = key
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press(mb.position / S)
		else:
			_release(mb.position / S)


func _press(p: Vector2) -> void:
	if state == "won":
		return
	pressed_btn = _btn_at(p)
	if pressed_btn != "":
		return
	_tap_balloon(p)


func _release(p: Vector2) -> void:
	var key := pressed_btn
	pressed_btn = ""
	if state == "won" or key == "" or _btn_at(p) != key:
		return
	AudioManager.play_sfx("click")
	match key:
		"bicara":
			AudioManager.speak("%s %s" % [_line1(), _line2()])
		_:
			closed.emit()


# ================= Permainan =================
func _bpos(b: Dictionary) -> Vector2:
	var p: Vector2 = b["p"]
	return p + Vector2(sin(t * 2.0 + float(b["ph"])) * 14.0, 0.0)


func _spawn() -> void:
	var has_ok := false
	for b: Dictionary in balloons:
		if bool(b["ok"]):
			has_ok = true
	var ok := randf() < 0.45 or not has_ok
	var x := 0.0
	for _i in 12:
		x = randf_range(FIELD.position.x + 110.0, FIELD.end.x - 110.0)
		var clear := true
		for b: Dictionary in balloons:
			var bp: Vector2 = b["p"]
			if bp.y > FIELD.end.y - 170.0 and absf(bp.x - x) < 170.0:
				clear = false
		if clear:
			break
	balloons.append({
		"p": Vector2(x, FIELD.end.y + 115.0),
		"v": randf_range(70.0, 100.0) + float(level) * 8.0,
		"ph": randf() * TAU,
		"ok": ok,
		"text": _expr(target if ok else _pick_wrong()),
		"ci": randi() % BALLOON_FILES.size()})


func _tap_balloon(p: Vector2) -> void:
	var i := balloons.size() - 1
	while i >= 0:
		var b: Dictionary = balloons[i]
		var c := _bpos(b)
		if FIELD.has_point(p) and p.distance_to(c + Vector2(0, 4)) < HIT_RADIUS:
			_pop(i)
			return
		i -= 1


func _pop(i: int) -> void:
	var b: Dictionary = balloons[i]
	var c := _bpos(b)
	var col: Color = BALLOON_COLORS[int(b["ci"])]
	bursts.append({"p": c, "t": 0.0, "col": col, "seed": randf() * TAU})
	balloons.remove_at(i)
	if bool(b["ok"]):
		got += 1
		bump_got = 1.0
		AudioManager.play_sfx("pop", randf_range(0.9, 1.2))
		_float("+1", c, Color("fff176"))
		if got >= need:
			GameState.record_answer(true)
			AudioManager.play_sfx("correct")
			state = "won"
			result_t = 0.0
			balloons.clear()
			won.emit(got)
	else:
		got = maxi(0, got - 1)
		bump_got = 1.0
		shake_t = 0.0
		GameState.record_answer(false)
		AudioManager.play_sfx("wrong")
		_float("Bukan %d!" % target, c, Color("ff8a80"))


func _float(s: String, p: Vector2, c: Color) -> void:
	fx_text.append({"p": p, "t": 0.0, "s": s, "c": c})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	bump_target = maxf(0.0, bump_target - delta * 3.0)
	bump_got = maxf(0.0, bump_got - delta * 3.0)
	shake_t = minf(1.0, shake_t + delta * 2.2)
	if state == "won":
		result_t += delta
	for bu: Dictionary in bursts:
		bu["t"] = float(bu["t"]) + delta
	bursts = bursts.filter(func(bu: Dictionary) -> bool: return float(bu["t"]) < 0.5)
	for f: Dictionary in fx_text:
		f["t"] = float(f["t"]) + delta
	fx_text = fx_text.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.0)

	if state == "play":
		spawn_t -= delta
		if spawn_t <= 0.0 and balloons.size() < 7:
			spawn_t = maxf(0.6, 0.95 - float(level) * 0.05)
			_spawn()
		var i := balloons.size() - 1
		while i >= 0:
			var b: Dictionary = balloons[i]
			var p: Vector2 = b["p"]
			p.y -= float(b["v"]) * delta
			b["p"] = p
			if p.y < FIELD.position.y - 160.0:
				balloons.remove_at(i)
			i -= 1
	queue_redraw()
	if _field != null:
		_field.queue_redraw()


# ================= Gambar =================
## Teks berpusat di `c` pada CanvasItem `ci` (piksel layar).
func _text_on(ci: CanvasItem, s: String, c: Vector2, fs: float, fill: Color, outline: Color = Color.BLACK, osz: float = 0.0) -> void:
	var px := maxi(1, int(round(fs)))
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var y := c.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	var p := Vector2(c.x - w * 0.5, y)
	if osz > 0.0:
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(round(osz)), outline)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, fill)


## Teks berpusat di `c` (piksel gambar referensi); `fs` dan `osz` juga ukuran referensi.
func _text(s: String, c: Vector2, fs: float, fill: Color, outline: Color = Color.BLACK, osz: float = 0.0) -> void:
	_text_on(self, s, c * S, fs * S, fill, outline, osz * S)


## Ukuran huruf (referensi) agar teks muat dalam `max_w` piksel referensi.
func _fit(s: String, max_w: float, fs: float) -> float:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, int(round(fs * S)))).x
	var limit := max_w * S
	if w > limit:
		return fs * limit / w
	return fs


func _ease_out_back(x: float) -> float:
	var k := x - 1.0
	return 1.0 + 2.70158 * k * k * k + 1.70158 * k * k


func _draw() -> void:
	var bg := _tex("res://assets/pop/bg_pop.jpg")
	if bg != null:
		draw_texture_rect(bg, Rect2(Vector2.ZERO, VIEW), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color("6ec6ff"))
	_draw_texts()
	_draw_buttons()
	if state == "won":
		_draw_result()


func _draw_texts() -> void:
	var l1 := _line1()
	var l2 := _line2()
	var fs := minf(_fit(l1, 430.0, 27.0), _fit(l2, 430.0, 27.0))
	_text(l1, C_BANNER_1, fs, BROWN_TEXT)
	_text(l2, C_BANNER_2, fs, BROWN_TEXT)
	var ks := 1.0 + 0.3 * bump_target
	_text(str(target), C_TARGET, 46.0 * ks, YELLOW, NAVY, 8.0)
	var gs := 1.0 + 0.3 * bump_got
	var gl := "%d / %d" % [got, need]
	_text(gl, C_POPPED, _fit(gl, 100.0, 44.0 * gs), YELLOW, NAVY, 8.0)


func _draw_buttons() -> void:
	for key: String in BUTTONS:
		var r: Rect2 = BUTTONS[key]
		var down: bool = pressed_btn == key
		var hover: bool = hover_btn == key and not down
		var mod := Color.WHITE
		if down:
			mod = Color(0.82, 0.82, 0.82)
		elif hover and state != "won":
			mod = Color(1.1, 1.1, 1.1)
		var rr := Rect2(r.position + (Vector2(0, 5) if down else Vector2.ZERO), r.size)
		_spr(BUTTON_FILES[key], rr, mod)


## Balon + efek pecah digambar di dalam area bingkai (anak Control berpemotongan).
func _draw_field() -> void:
	var off := FIELD.position * S
	var off_x := 0.0
	if shake_t < 1.0:
		off_x = sin(t * 60.0) * 7.0 * (1.0 - shake_t)
	for b: Dictionary in balloons:
		var c := (_bpos(b) + Vector2(off_x, 0.0)) * S - off
		var tx := _tex(BALLOON_FILES[int(b["ci"])])
		var rot := sin(t * 1.6 + float(b["ph"])) * 0.05
		_field.draw_set_transform(c, rot, Vector2.ONE)
		if tx != null:
			_field.draw_texture_rect(tx, Rect2(-SPRITE_ANCHOR * S, SPRITE_SIZE * S), false)
		else:
			_field.draw_circle(Vector2.ZERO, 90.0 * S, BALLOON_COLORS[int(b["ci"])])
		var dark: Color = (BALLOON_COLORS[int(b["ci"])] as Color).darkened(0.3)
		dark.a = 0.75
		var label := str(b["text"])
		_text_on(_field, label, Vector2(0, 8.0 * S), _fit(label, 130.0, 56.0), Color.WHITE, dark, 5.0 * S)
		_field.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for bu: Dictionary in bursts:
		var k := float(bu["t"]) / 0.5
		var col: Color = bu["col"]
		var c2 := (bu["p"] as Vector2) * S - off
		var ring := col.lightened(0.25)
		ring.a = 1.0 - k
		_field.draw_arc(c2, (34.0 + k * 78.0) * S, 0.0, TAU, 32, ring, maxf(1.0, 9.0 * (1.0 - k)) * S)
		for j in 10:
			var ang := float(bu["seed"]) + float(j) * TAU / 10.0
			var dist := (26.0 + k * 120.0) * S
			var pc := c2 + Vector2(cos(ang), sin(ang)) * dist + Vector2(0, 40.0 * k * k) * S
			var sc := col.lightened(0.4 if j % 2 == 0 else 0.0)
			sc.a = 1.0 - k
			if j % 3 == 0:
				UIKit.draw_star(_field, pc, 13.0 * S * (1.0 - k * 0.5), Color(1, 0.9, 0.35, 1.0 - k), Color(0.8, 0.5, 0.1, 1.0 - k))
			else:
				_field.draw_circle(pc, 9.0 * S * (1.0 - k * 0.6), sc)
	for f: Dictionary in fx_text:
		var fk := float(f["t"]) / 1.0
		var fc: Color = f["c"]
		fc.a = 1.0 - fk * fk
		var fp: Vector2 = ((f["p"] as Vector2) + Vector2(0, -50.0 - 70.0 * fk)) * S - off
		_text_on(_field, str(f["s"]), fp, 46.0 * S, fc, Color(BROWN_DARK, fc.a), 10.0 * S)


func _draw_result() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.05, 0.1, 0.2, 0.5))
	var k := _ease_out_back(clampf(result_t / 0.4, 0.0, 1.0))
	var c := Vector2(640, 330)
	draw_set_transform(c, 0.0, Vector2(k, k))
	var title := _tex("res://assets/catch/title.png")
	if title != null:
		draw_texture_rect(title, Rect2(-320, -150, 640, 117), false)
	_text_on(self, "Hebat!", Vector2(0, -94), 58.0, CREAM, Color("8a4315"), 12.0)
	var banner := _tex("res://assets/catch/banner.png")
	if banner != null:
		draw_texture_rect(banner, Rect2(-280, -20, 560, 66), false)
	_text_on(self, "Semua balon yang benar sudah pecah!  +3 koin", Vector2(0, 13), 21.0, BROWN_TEXT)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
