class_name BasketGame
extends Control
## Mini game "Isi Keranjang" - tampilan layar penuh mengikuti desain referensi.
## Soal penjumlahan (a + b = ?): isi keranjang dengan apel memakai tombol Tambah / Kurang,
## lalu tekan Cek. Selesaikan 5 soal (bintang 5/5). Tiap soal punya timer 30 detik;
## kalau habis, waktu diulang (tidak ada hukuman).
##
## Aset ada di res://assets/basket/ (dipotong dari gambar referensi oleh
## tools/make_basket_assets.py): bg_basket.jpg, cloth.png, btn_peta/tambah/kurang/cek/tutup.png.
## Apel memakai res://assets/catch/apple.png, panel hasil memakai title.png & banner.png
## dari res://assets/catch/. Teks dinamis (soal, target, skor, timer) digambar lewat kode.
## Semua koordinat di bawah memakai piksel gambar referensi (1672 x 941) lalu diskalakan
## ke layar 1280 x 720 oleh konstanta S.
## Dipakai oleh MiniGame (scripts/mini_game.gd) lewat setup(level).

signal won(rounds: int)
signal closed

const VIEW := Vector2(1280, 720)
const S := 1280.0 / 1672.0

const ROUNDS := 5
const ROUND_TIME := 30.0
const MAX_APPLES := 20
const DROP_TIME := 0.45

# Posisi UI (piksel gambar referensi)
const R_PETA := Rect2(25, 27, 243, 95)
const R_TAMBAH := Rect2(175, 742, 337, 126)
const R_KURANG := Rect2(538, 742, 322, 126)
const R_CEK := Rect2(888, 742, 300, 126)
const R_TUTUP := Rect2(1218, 742, 314, 126)
const BUTTONS := {
	"peta": R_PETA, "tambah": R_TAMBAH, "kurang": R_KURANG, "cek": R_CEK, "tutup": R_TUTUP,
}
const C_QUESTION := Vector2(836, 194)
const C_TARGET := Vector2(537, 538)
const C_STARS := Vector2(1399, 74)
const C_TIMER := Vector2(1598, 71)
const CLOTH_POS := Vector2(700, 340)

# Tumpukan apel di keranjang: baris bawah 6 apel, lalu 5, 4, 3, 2 (total 20)
const ROW_COUNTS := [6, 5, 4, 3, 2]
const PILE_CX := 1000.0
const PILE_Y0 := 434.0
const PILE_DX := 58.0
const PILE_DY := 44.0
const APPLE_SIZE := Vector2(76, 80)

const BROWN_DARK := Color("5a2d0c")
const BROWN_TEXT := Color("4b2a10")
const CREAM := Color("fff7e6")
const NAVY := Color("0f3f6b")
const TITLE_OUTLINE := Color("8a4315")

static var _tex_cache := {}

var level := 0
var state := "play"          # play, next, won
var stars := 0
var a := 0
var b := 0
var answer := 0
var time_left := ROUND_TIME
var next_t := 0.0
var result_t := 0.0

var apples: Array = []       # {k: nomor slot, age}
var gone: Array = []         # apel yang baru diambil (animasi terbang)
var fx_text: Array = []
var fx_part: Array = []

var t := 0.0
var bump := 0.0
var shake_t := 1.0
var pressed_btn := ""
var hover_btn := ""
var hold_t := 0.0
var rep_t := 0.0
var font: Font


# ================= Siapkan =================
func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fp := "res://assets/fonts/Poppins-Bold.ttf"
	font = load(fp) if ResourceLoader.exists(fp) else UIKit.bold_font()


## Dipanggil MiniGame setelah node ditambahkan. `lvl` = nomor teman (makin besar makin sulit).
func setup(lvl: int) -> void:
	level = lvl
	_restart()


func _restart() -> void:
	state = "play"
	stars = 0
	answer = 0
	apples = []
	gone = []
	fx_text = []
	fx_part = []
	t = 0.0
	bump = 0.0
	shake_t = 1.0
	result_t = 0.0
	next_t = 0.0
	pressed_btn = ""
	_new_problem()
	queue_redraw()


func _new_problem() -> void:
	var hi := 5 + mini(level, 5)
	for i in 12:
		a = randi_range(2, hi)
		b = randi_range(2, hi)
		if a + b != answer:
			break
	answer = a + b
	time_left = ROUND_TIME


func _question() -> String:
	return "Masukkan %d + %d = berapa apel ke keranjang? Tekan Tambah / Kurang, lalu Cek." % [a, b]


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
	for key in BUTTONS:
		var r: Rect2 = BUTTONS[key]
		if r.has_point(p):
			return key
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var key := _btn_at((event as InputEventMouseMotion).position / S)
		if key != hover_btn:
			hover_btn = key
			if key != "" and state == "play":
				AudioManager.play_sfx("hover")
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
	hold_t = 0.0
	rep_t = 0.0
	match pressed_btn:
		"tambah":
			_add_apple()
		"kurang":
			_remove_apple()


func _release(p: Vector2) -> void:
	var key := pressed_btn
	pressed_btn = ""
	if state == "won" or key == "" or _btn_at(p) != key:
		return
	match key:
		"cek":
			_check()
		"peta", "tutup":
			AudioManager.play_sfx("click")
			closed.emit()


# ================= Permainan =================
func _slot_pos(k: int) -> Vector2:
	var row := 0
	var i := k
	for n in ROW_COUNTS:
		var cnt: int = n
		if i < cnt:
			break
		i -= cnt
		row += 1
	row = mini(row, ROW_COUNTS.size() - 1)
	var in_row: int = ROW_COUNTS[row]
	return Vector2(PILE_CX + (float(i) - (in_row - 1) * 0.5) * PILE_DX, PILE_Y0 - row * PILE_DY)


func _add_apple() -> void:
	if state != "play":
		return
	if apples.size() >= MAX_APPLES:
		_float("Penuh!", Vector2(PILE_CX, 330.0), Color("ffd54f"))
		return
	apples.append({"k": apples.size(), "age": 0.0})
	AudioManager.play_sfx("drop", randf_range(0.95, 1.12))


func _remove_apple() -> void:
	if state != "play" or apples.is_empty():
		return
	var ap: Dictionary = apples.pop_back()
	gone.append({"k": ap["k"], "age": 0.0})
	AudioManager.play_sfx("pop", randf_range(0.85, 1.0))


func _check() -> void:
	if state != "play":
		return
	var have := apples.size()
	if have == answer:
		GameState.record_answer(true)
		AudioManager.play_sfx("correct")
		stars += 1
		bump = 1.0
		_burst()
		if stars >= ROUNDS:
			state = "won"
			result_t = 0.0
			pressed_btn = ""
			won.emit(stars)
		else:
			state = "next"
			next_t = 1.4
			pressed_btn = ""
			_float("Benar!", Vector2(PILE_CX, 300.0), Color("fff176"))
	else:
		GameState.record_answer(false)
		AudioManager.play_sfx("wrong")
		shake_t = 0.0
		var msg := "Masih kurang!" if have < answer else "Kebanyakan!"
		_float(msg, Vector2(PILE_CX, 300.0), Color("ff8a80"))


func _next_round() -> void:
	for ap in apples:
		gone.append({"k": ap["k"], "age": 0.0})
	apples = []
	_new_problem()
	state = "play"
	AudioManager.speak(_question())


func _float(s: String, p: Vector2, c: Color) -> void:
	fx_text.append({"p": p, "t": 0.0, "s": s, "c": c})


func _burst() -> void:
	var cols := [Color("fff176"), Color("ffd54f"), Color("ff8a65"), Color("81d4fa"), Color("a5d6a7")]
	for i in 18:
		var ang := randf() * TAU
		var sp := randf_range(180.0, 460.0)
		fx_part.append({
			"p": Vector2(PILE_CX, 380.0), "t": 0.0,
			"v": Vector2(cos(ang), sin(ang)) * sp + Vector2(0, -120.0),
			"c": cols[randi() % cols.size()], "r": randf_range(9.0, 17.0)})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	bump = maxf(0.0, bump - delta * 3.0)
	shake_t = minf(1.0, shake_t + delta * 2.2)
	if state == "won":
		result_t += delta
	for ap in apples:
		ap["age"] = float(ap["age"]) + delta
	for g in gone:
		g["age"] = float(g["age"]) + delta
	gone = gone.filter(func(g: Dictionary) -> bool: return float(g["age"]) < 0.3)
	_update_fx(delta)

	if state == "play":
		# timer soal: kalau habis, diulang tanpa hukuman
		time_left -= delta
		if time_left <= 0.0:
			time_left = ROUND_TIME
			AudioManager.play_sfx("wrong", 0.8)
			_float("Waktu habis, ayo lagi!", Vector2(PILE_CX, 300.0), Color("ffcc80"))
		# tahan Tambah / Kurang untuk mengulang
		if pressed_btn == "tambah" or pressed_btn == "kurang":
			hold_t += delta
			if hold_t > 0.45:
				rep_t -= delta
				if rep_t <= 0.0:
					rep_t = 0.11
					if pressed_btn == "tambah":
						_add_apple()
					else:
						_remove_apple()
	elif state == "next":
		next_t -= delta
		if next_t <= 0.0:
			_next_round()
	queue_redraw()


func _update_fx(delta: float) -> void:
	for f in fx_text:
		f["t"] = float(f["t"]) + delta
	fx_text = fx_text.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.0)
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


func _bounce(x: float) -> float:
	var n1 := 7.5625
	var d1 := 2.75
	if x < 1.0 / d1:
		return n1 * x * x
	elif x < 2.0 / d1:
		x -= 1.5 / d1
		return n1 * x * x + 0.75
	elif x < 2.5 / d1:
		x -= 2.25 / d1
		return n1 * x * x + 0.9375
	x -= 2.625 / d1
	return n1 * x * x + 0.984375


func _ease_out_back(x: float) -> float:
	var k := x - 1.0
	return 1.0 + 2.70158 * k * k * k + 1.70158 * k * k


func _draw() -> void:
	var bg := _tex("res://assets/basket/bg_basket.jpg")
	if bg != null:
		draw_texture_rect(bg, Rect2(Vector2.ZERO, VIEW), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color("6ec6ff"))

	_draw_texts()
	_draw_apples()
	# kain keranjang menutupi bagian bawah apel
	var cloth := _tex("res://assets/basket/cloth.png")
	if cloth != null:
		draw_texture_rect(cloth, Rect2(CLOTH_POS * S, cloth.get_size() * S), false)
	_draw_buttons()
	_draw_fx()
	if state == "won":
		_draw_result()


func _draw_texts() -> void:
	# soal
	var q := _question()
	_text(q, C_QUESTION, _fit(q, 1080.0, 31.0), BROWN_TEXT)
	# target
	var tg := str(answer)
	var fs := _fit(tg, 168.0, 150.0)
	_text(tg, C_TARGET + Vector2(0, 7), fs, Color(0.35, 0.18, 0.05, 0.35), Color(0.35, 0.18, 0.05, 0.35), 16.0)
	_text(tg, C_TARGET, fs, CREAM, Color("6b3410"), 16.0)
	# bintang (membal saat jawaban benar)
	_text("%d/%d" % [stars, ROUNDS], C_STARS, 50.0 * (1.0 + bump * 0.2), Color.WHITE, NAVY, 9.0)
	# timer
	var secs := ceili(maxf(time_left, 0.0))
	var low := state == "play" and time_left <= 10.0
	var tsc := 1.0 + (0.12 * absf(sin(t * 6.0)) if low else 0.0)
	_text(str(secs), C_TIMER, 54.0 * tsc, Color("ffb3b3") if low else Color.WHITE, BROWN_DARK, 9.0)


func _draw_apples() -> void:
	var off_x := 0.0
	if shake_t < 1.0:
		off_x = sin(t * 60.0) * 9.0 * (1.0 - shake_t)
	# apel dengan nomor slot tinggi digambar lebih dulu (di belakang)
	var i := apples.size() - 1
	while i >= 0:
		var ap: Dictionary = apples[i]
		var p := _slot_pos(int(ap["k"]))
		var age := float(ap["age"])
		var alpha := 1.0
		if age < DROP_TIME:
			p.y -= 260.0 * (1.0 - _bounce(age / DROP_TIME))
			alpha = clampf(age / 0.1, 0.0, 1.0)
		_spr("res://assets/catch/apple.png", Rect2(p + Vector2(off_x, 0) - APPLE_SIZE / 2.0, APPLE_SIZE), Color(1, 1, 1, alpha))
		i -= 1
	# apel yang diambil: terbang ke atas sambil memudar
	for g in gone:
		var k := float(g["age"]) / 0.3
		var p2 := _slot_pos(int(g["k"])) + Vector2(off_x, -70.0 * k)
		_spr("res://assets/catch/apple.png", Rect2(p2 - APPLE_SIZE / 2.0, APPLE_SIZE), Color(1, 1, 1, 1.0 - k))


func _draw_buttons() -> void:
	for key in BUTTONS:
		var r: Rect2 = BUTTONS[key]
		var down: bool = pressed_btn == key
		var hover: bool = hover_btn == key and not down
		var mod := Color.WHITE
		if down:
			mod = Color(0.82, 0.82, 0.82)
		elif hover and state == "play":
			mod = Color(1.1, 1.1, 1.1)
		var rr := Rect2(r.position + (Vector2(0, 5) if down else Vector2.ZERO), r.size)
		_spr("res://assets/basket/btn_%s.png" % key, rr, mod)


func _draw_fx() -> void:
	for f in fx_part:
		var k := float(f["t"]) / 0.8
		var c: Color = f["c"]
		c.a = 1.0 - k
		UIKit.draw_star(self, (f["p"] as Vector2) * S, float(f["r"]) * S * (1.0 - k * 0.6), c, Color(c.r * 0.7, c.g * 0.6, 0.1, c.a))
	for f in fx_text:
		var k := float(f["t"])
		var c: Color = f["c"]
		c.a = 1.0 - k * k
		var p: Vector2 = f["p"] + Vector2(0, -80.0 * k)
		_text(str(f["s"]), p, 46.0, c, Color(BROWN_DARK, c.a), 10.0)


func _draw_result() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.05, 0.1, 0.2, 0.5))
	var k := _ease_out_back(clampf(result_t / 0.4, 0.0, 1.0))
	var c := Vector2(640, 330)
	draw_set_transform(c, 0.0, Vector2(k, k))
	var title := _tex("res://assets/catch/title.png")
	if title != null:
		draw_texture_rect(title, Rect2(-320, -150, 640, 117), false)
	_text_g("Hebat!", Vector2(0, -94), 58.0, CREAM, TITLE_OUTLINE, 12.0)
	var banner := _tex("res://assets/catch/banner.png")
	if banner != null:
		draw_texture_rect(banner, Rect2(-280, -20, 560, 66), false)
	_text_g("Kamu mengisi %d keranjang dengan benar!  +3 koin" % ROUNDS, Vector2(0, 13), 21.0, BROWN_TEXT)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
