class_name FlashGame
extends Control
## Mini game "Hitung Kilat!" - tampilan layar penuh mengikuti desain referensi.
## Benda (kerang / apel / dll.) muncul di papan pasir dan waktu berjalan mundur. Ketuk tiap benda
## untuk memberi nomor supaya tidak lupa, lalu tekan "Sudah Hitung" (atau tunggu waktu habis)
## dan pilih jumlah yang benar. Selesaikan 2 ronde. Jawaban salah -> boleh menghitung lagi.
##
## Aset ada di res://assets/flash/ (dipotong dari gambar referensi oleh
## tools/make_flash_assets.py): bg_flash.jpg, shell.png, btn_peta/cek/tutup.png.
## Apel memakai res://assets/catch/apple.png, panel hasil memakai title.png & banner.png
## dari res://assets/catch/. Teks dinamis (instruksi, waktu, bintang, koin, ronde) digambar lewat kode.
## Semua koordinat di bawah memakai piksel gambar referensi (1672 x 941) lalu diskalakan
## ke layar 1280 x 720 oleh konstanta S.
## Dipakai oleh MiniGame (scripts/mini_game.gd) lewat setup(...).

signal won(rounds: int)
signal closed

const VIEW := Vector2(1280, 720)
const S := 1280.0 / 1672.0

const ROUNDS := 2
const MAX_ITEMS := 14
const ITEM_H := 88.0          # tinggi benda (piksel referensi)
const MIN_GAP := 128.0        # jarak minimum antar benda
const HIT_RADIUS := 58.0

# Posisi UI (piksel gambar referensi)
const R_PETA := Rect2(26, 26, 217, 85)
const R_CEK := Rect2(500, 784, 353, 113)
const R_TUTUP := Rect2(892, 784, 278, 113)
const BUTTONS := {"peta": R_PETA, "cek": R_CEK, "tutup": R_TUTUP}
const FIELD := Rect2(300, 335, 1090, 305)   # area tempat benda disebar
const C_BANNER := Vector2(836, 145)
const C_TIMER := Vector2(516, 237)
const C_STARS := Vector2(1419, 68)
const C_COINS := Vector2(1581, 69)
const C_ROUND := Vector2(836, 739)
const C_BOARD := Vector2(836, 470)

const BROWN_DARK := Color("5a2d0c")
const BROWN_TEXT := Color("4b2a10")
const CREAM := Color("fff7e6")
const NAVY := Color("0f3f6b")
const YELLOW := Color("ffd62e")
const CHOICE_COLORS := [Color("ff8a3d"), Color("3aa6ff"), Color("a66bff")]

static var _tex_cache := {}

var level := 0
var region := 0
var item_name := "kerang"
var item_color := Color("ff8fb1")

var state := "play"          # play, ask, next, won
var rnd := 0                 # ronde yang sudah selesai
var items: Array = []        # posisi benda (piksel referensi)
var counted: Array = []      # indeks benda yang sudah diketuk (urutan = nomor)
var total := 0
var time_left := 8.0
var round_age := 0.0
var ask_t := 0.0
var next_t := 0.0
var result_t := 0.0
var choices: Array = []

var fx_text: Array = []
var fx_part: Array = []

var t := 0.0
var bump := 0.0
var shake_t := 1.0
var pressed_btn := ""
var hover_btn := ""
var hover_choice := -1
var font: Font
var choice_boxes: Array = []
var choice_shine: StyleBoxFlat


# ================= Siapkan =================
func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fp := "res://assets/fonts/Poppins-Bold.ttf"
	font = load(fp) if ResourceLoader.exists(fp) else UIKit.bold_font()
	for c in CHOICE_COLORS:
		choice_boxes.append(_mk_box(c as Color))
	choice_shine = UIKit.box(Color(1, 1, 1, 0.22), 22)


func _mk_box(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(34)
	sb.border_width_bottom = 9
	sb.border_color = col.darkened(0.32)
	sb.shadow_color = Color(0, 0, 0, 0.2)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 6)
	return sb


## Dipanggil MiniGame setelah node ditambahkan. `lvl` = nomor teman (makin besar makin sulit).
func setup(lvl: int, region_idx: int, item: String, color: Color) -> void:
	level = lvl
	region = region_idx
	item_name = item
	item_color = color
	_restart()


func _restart() -> void:
	state = "play"
	rnd = 0
	fx_text = []
	fx_part = []
	t = 0.0
	bump = 0.0
	shake_t = 1.0
	result_t = 0.0
	pressed_btn = ""
	hover_choice = -1
	_begin_round()
	queue_redraw()


func _begin_round() -> void:
	items = _scatter(clampi(randi_range(4 + level, 7 + level * 2), 4, MAX_ITEMS))
	total = items.size()
	counted = []
	time_left = 8.0 + float(level)
	round_age = 0.0
	state = "play"


func _scatter(n: int) -> Array:
	var pts: Array = []
	var tries := 0
	while pts.size() < n and tries < 1500:
		tries += 1
		var p := Vector2(
			randf_range(FIELD.position.x, FIELD.end.x),
			randf_range(FIELD.position.y, FIELD.end.y))
		var ok := true
		for q in pts:
			if p.distance_to(q as Vector2) < MIN_GAP:
				ok = false
				break
		if ok:
			pts.append(p)
	return pts


func _instruction() -> String:
	match state:
		"ask":
			return "Pilih jumlah %s yang kamu hitung tadi!" % item_name
		"next":
			return "Hebat! Bersiap untuk ronde berikutnya..."
	return "Hitung semua %s sebelum waktu habis! Ketuk tiap benda supaya tidak lupa." % item_name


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


func _item_tex() -> Texture2D:
	match item_name:
		"kerang":
			return _tex("res://assets/flash/shell.png")
		"apel":
			return _tex("res://assets/catch/apple.png")
	return null


# ================= Input =================
func _btn_at(p: Vector2) -> String:
	for key in BUTTONS:
		if key == "cek" and state != "play":
			continue
		var r: Rect2 = BUTTONS[key]
		if r.has_point(p):
			return key
	return ""


func _choice_rect(i: int) -> Rect2:
	var n := choices.size()
	var w := 210.0
	var gap := 30.0
	var x0 := C_BOARD.x - (float(n) * w + float(n - 1) * gap) / 2.0
	return Rect2(x0 + float(i) * (w + gap), 450.0, w, 130.0)


func _choice_at(p: Vector2) -> int:
	if state != "ask":
		return -1
	for i in choices.size():
		if _choice_rect(i).has_point(p):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var p := (event as InputEventMouseMotion).position / S
		var key := _btn_at(p)
		var ci := _choice_at(p)
		if (key != hover_btn and key != "") or (ci != hover_choice and ci >= 0):
			if state != "won":
				AudioManager.play_sfx("hover")
		hover_btn = key
		hover_choice = ci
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
	if state == "play":
		_tap_item(p)
	elif state == "ask":
		var ci := _choice_at(p)
		if ci >= 0:
			_pick(ci)


func _release(p: Vector2) -> void:
	var key := pressed_btn
	pressed_btn = ""
	if state == "won" or key == "" or _btn_at(p) != key:
		return
	match key:
		"cek":
			AudioManager.play_sfx("click")
			_to_ask()
		"peta", "tutup":
			AudioManager.play_sfx("click")
			closed.emit()


# ================= Permainan =================
func _tap_item(p: Vector2) -> void:
	for i in items.size():
		if counted.has(i):
			continue
		if p.distance_to(items[i] as Vector2) < HIT_RADIUS:
			counted.append(i)
			# makin banyak dihitung, makin tinggi nadanya
			AudioManager.play_sfx("tick", 0.8 + 0.06 * float(counted.size()))
			return


func _to_ask() -> void:
	if state != "play":
		return
	state = "ask"
	pressed_btn = ""
	ask_t = 0.0
	choices = [total]
	var tries := 0
	while choices.size() < 3 and tries < 60:
		tries += 1
		var d := total + randi_range(-3, 3)
		if d >= 1 and not choices.has(d):
			choices.append(d)
	choices.shuffle()


func _pick(i: int) -> void:
	if state != "ask":
		return
	var v: int = choices[i]
	if v == total:
		GameState.record_answer(true)
		AudioManager.play_sfx("correct")
		rnd += 1
		bump = 1.0
		_burst()
		pressed_btn = ""
		if rnd >= ROUNDS:
			state = "won"
			result_t = 0.0
			won.emit(rnd)
		else:
			state = "next"
			next_t = 1.3
			_float("Benar! Satu ronde lagi.", Vector2(C_BOARD.x, 400.0), Color("fff176"))
	else:
		GameState.record_answer(false)
		AudioManager.play_sfx("wrong")
		shake_t = 0.0
		counted = []
		time_left = 6.0
		round_age = 0.0
		state = "play"
		_float("Belum tepat. Hitung lagi ya!", Vector2(C_BOARD.x, 400.0), Color("ff8a80"))


func _float(s: String, p: Vector2, c: Color) -> void:
	fx_text.append({"p": p, "t": 0.0, "s": s, "c": c})


func _burst() -> void:
	var cols := [Color("fff176"), Color("ffd54f"), Color("ff8a65"), Color("81d4fa"), Color("a5d6a7")]
	for i in 20:
		var ang := randf() * TAU
		var sp := randf_range(200.0, 520.0)
		fx_part.append({
			"p": C_BOARD, "t": 0.0,
			"v": Vector2(cos(ang), sin(ang)) * sp + Vector2(0, -140.0),
			"c": cols[randi() % cols.size()], "r": randf_range(10.0, 18.0)})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	bump = maxf(0.0, bump - delta * 3.0)
	shake_t = minf(1.0, shake_t + delta * 2.2)
	round_age += delta
	ask_t += delta
	if state == "won":
		result_t += delta
	_update_fx(delta)

	if state == "play":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			AudioManager.play_sfx("tick", 0.7)
			_float("Waktu habis!", Vector2(C_BOARD.x, 400.0), Color("ffcc80"))
			_to_ask()
	elif state == "next":
		next_t -= delta
		if next_t <= 0.0:
			_begin_round()
	queue_redraw()


func _update_fx(delta: float) -> void:
	for f in fx_text:
		f["t"] = float(f["t"]) + delta
	fx_text = fx_text.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.1)
	for f in fx_part:
		f["t"] = float(f["t"]) + delta
		var v: Vector2 = f["v"]
		v.y += 900.0 * delta
		f["v"] = v
		f["p"] = (f["p"] as Vector2) + v * delta
	fx_part = fx_part.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 0.8)


# ================= Gambar =================
## Teks berpusat di `c` (piksel layar 1280x720).
func _text_g(s: String, c: Vector2, fs: float, fill: Color, outline: Color = Color.BLACK, osz: float = 0.0) -> void:
	var px := maxi(1, int(round(fs)))
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var y := c.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	var p := Vector2(c.x - w * 0.5, y)
	if osz > 0.0:
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(round(osz)), outline)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, fill)


## Teks berpusat di `c` (piksel gambar referensi); `fs` dan `osz` juga ukuran referensi.
func _text(s: String, c: Vector2, fs: float, fill: Color, outline: Color = Color.BLACK, osz: float = 0.0) -> void:
	_text_g(s, c * S, fs * S, fill, outline, osz * S)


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
	var bg := _tex("res://assets/flash/bg_flash.jpg")
	if bg != null:
		draw_texture_rect(bg, Rect2(Vector2.ZERO, VIEW), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color("6ec6ff"))

	_draw_texts()
	match state:
		"play":
			_draw_items()
		"ask":
			_draw_ask()
	_draw_buttons()
	_draw_fx()
	if state == "won":
		_draw_result()


func _draw_texts() -> void:
	# instruksi
	var q := _instruction()
	_text(q, C_BANNER, _fit(q, 980.0, 29.0), BROWN_TEXT)
	# bintang wilayah & koin
	var stars := GameState.stars_in_region(region)
	_text("%d/%d" % [stars, GameState.CHALLENGES_PER_REGION], C_STARS, 44.0, BROWN_DARK)
	var coins := str(GameState.coins)   # ikon koin sudah ada di gambar latar
	_text(coins, C_COINS, _fit(coins, 84.0, 40.0), BROWN_DARK)
	# ronde
	_text("Ronde %d dari %d" % [mini(rnd + 1, ROUNDS), ROUNDS], C_ROUND, 31.0, CREAM, Color("6b3410"), 7.0)
	# waktu
	var secs := ceili(maxf(time_left, 0.0)) if state == "play" else 0
	var low := state == "play" and time_left <= 3.0
	var tsc := 1.0 + (0.14 * absf(sin(t * 7.0)) if low else 0.0)
	_text(str(secs), C_TIMER, 50.0 * tsc, Color("ff9a9a") if low else YELLOW, NAVY, 8.0)


func _draw_items() -> void:
	var tx := _item_tex()
	var sz := Vector2(ITEM_H, ITEM_H)
	if tx != null:
		sz = Vector2(ITEM_H * float(tx.get_width()) / float(tx.get_height()), ITEM_H)
	var off_x := 0.0
	if shake_t < 1.0:
		off_x = sin(t * 60.0) * 9.0 * (1.0 - shake_t)
	for i in items.size():
		var p: Vector2 = items[i]
		var age := round_age - 0.04 * float(i)
		if age <= 0.0:
			continue
		var k := _ease_out_back(clampf(age / 0.35, 0.0, 1.0))
		var bob := sin(t * 2.2 + float(i) * 1.7) * 3.0
		var idx := counted.find(i)
		var mod := Color(0.86, 0.86, 0.9) if idx >= 0 else Color.WHITE
		var c := (p + Vector2(off_x, bob)) * S
		draw_set_transform(c, 0.0, Vector2(k, k))
		_draw_item_origin(sz * S, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if idx >= 0:
			var bc := (p + Vector2(off_x, bob + 4.0)) * S
			draw_circle(bc, 27.0 * S, Color(1, 1, 1, 0.9))
			draw_circle(bc, 23.0 * S, Color(NAVY.r, NAVY.g, NAVY.b, 0.92))
			_text_g(str(idx + 1), bc, 30.0 * S, Color.WHITE)


## Gambar satu benda berpusat di titik asal (0,0) pada ukuran layar `sz`.
func _draw_item_origin(sz: Vector2, mod: Color) -> void:
	var tx := _item_tex()
	if tx != null:
		draw_texture_rect(tx, Rect2(-sz / 2.0, sz), false, mod)
		return
	# benda tanpa gambar (kue, permata): bentuk sederhana berwarna wilayah
	var r := minf(sz.x, sz.y) * 0.42
	var col := item_color * mod
	if item_name == "permata":
		var pts := PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])
		draw_colored_polygon(pts, col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), col.darkened(0.3), 3.0, true)
		draw_circle(Vector2(-r * 0.2, -r * 0.25), r * 0.2, Color(1, 1, 1, 0.75))
	else:
		draw_circle(Vector2(0, 3), r + 3.0, col.darkened(0.3))
		draw_circle(Vector2.ZERO, r, col)
		draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.7))


func _draw_ask() -> void:
	var qk := _ease_out_back(clampf(ask_t / 0.35, 0.0, 1.0))
	var qs := "Ada berapa %s tadi?" % item_name
	var c := C_BOARD * S + Vector2(0, -150.0 * S)
	draw_set_transform(c, 0.0, Vector2(qk, qk))
	_text_g(qs, Vector2.ZERO, _fit(qs, 900.0, 62.0) * S, BROWN_TEXT, Color(1, 0.97, 0.88), 10.0 * S)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in choices.size():
		_draw_choice(i)


func _draw_choice(i: int) -> void:
	var r := _choice_rect(i)
	var pop := _ease_out_back(clampf((ask_t - 0.1 - 0.08 * float(i)) / 0.3, 0.0, 1.0))
	var sc := pop * (1.07 if hover_choice == i else 1.0)
	var c := (r.position + r.size / 2.0) * S
	var sz := r.size * S
	var rect := Rect2(-sz / 2.0, sz)
	draw_set_transform(c, 0.0, Vector2(sc, sc))
	draw_style_box(choice_boxes[i % choice_boxes.size()], rect)
	draw_style_box(choice_shine, Rect2(rect.position + Vector2(18, 8) * S, Vector2(sz.x - 36.0 * S, sz.y * 0.3)))
	_text_g(str(choices[i]), Vector2(0, -4.0 * S), 78.0 * S, Color.WHITE, (CHOICE_COLORS[i % CHOICE_COLORS.size()] as Color).darkened(0.5), 9.0 * S)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_buttons() -> void:
	for key in BUTTONS:
		var r: Rect2 = BUTTONS[key]
		var active: bool = not (key == "cek" and state != "play")
		var down: bool = pressed_btn == key
		var hover: bool = hover_btn == key and not down
		var mod := Color.WHITE
		if not active:
			mod = Color(0.62, 0.62, 0.66, 0.85)   # tombol "Sudah Hitung" mati saat memilih jawaban
		elif down:
			mod = Color(0.82, 0.82, 0.82)
		elif hover and state != "won":
			mod = Color(1.1, 1.1, 1.1)
		var rr := Rect2(r.position + (Vector2(0, 5) if down else Vector2.ZERO), r.size)
		_spr("res://assets/flash/btn_%s.png" % key, rr, mod)


func _draw_fx() -> void:
	for f in fx_part:
		var k := float(f["t"]) / 0.8
		var c: Color = f["c"]
		c.a = 1.0 - k
		UIKit.draw_star(self, (f["p"] as Vector2) * S, float(f["r"]) * S * (1.0 - k * 0.6), c, Color(c.r * 0.7, c.g * 0.6, 0.1, c.a))
	for f in fx_text:
		var k := float(f["t"]) / 1.1
		var c: Color = f["c"]
		c.a = 1.0 - k * k
		var p: Vector2 = (f["p"] as Vector2) + Vector2(0, -70.0 * k)
		_text(str(f["s"]), p, _fit(str(f["s"]), 900.0, 46.0), c, Color(BROWN_DARK, c.a), 10.0)


func _draw_result() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.05, 0.1, 0.2, 0.5))
	var k := _ease_out_back(clampf(result_t / 0.4, 0.0, 1.0))
	var c := Vector2(640, 330)
	draw_set_transform(c, 0.0, Vector2(k, k))
	var title := _tex("res://assets/catch/title.png")
	if title != null:
		draw_texture_rect(title, Rect2(-320, -150, 640, 117), false)
	_text_g("Hebat!", Vector2(0, -94), 58.0, CREAM, Color("8a4315"), 12.0)
	var banner := _tex("res://assets/catch/banner.png")
	if banner != null:
		draw_texture_rect(banner, Rect2(-280, -20, 560, 66), false)
	_text_g("Hitunganmu benar semua!  +3 koin", Vector2(0, 13), 24.0, BROWN_TEXT)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
