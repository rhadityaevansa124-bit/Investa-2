class_name CatchGame
extends Control
## Mini game "Tangkap Apel!" - tampilan layar penuh mengikuti desain referensi.
## Tangkap 10 apel dalam 30 detik, hindari batu (batu mengurangi 1 apel).
## Aset ada di res://assets/catch/ (dipotong dari gambar referensi):
##   bg_catch.jpg, apple, rock1, rock2, basket, home, timer, score, title, banner,
##   left, right, spark_l, spark_r.
## Kontrol: tombol panah / A D, tombol panah di layar (tahan), atau geser di layar.
## Dipakai oleh MiniGame (scripts/mini_game.gd) lewat setup(level).

signal won(caught: int)
signal closed

const VIEW := Vector2(1280, 720)
const GOAL := 10
const TIME_LIMIT := 30.0

# Keranjang
const BASKET_SIZE := Vector2(272, 147)
const BASKET_TOP := 518.0
const RIM_Y := 552.0          # garis bibir keranjang: benda yang melewatinya dianggap masuk
const CATCH_HALF := 104.0     # setengah lebar mulut keranjang
const BASKET_MIN := 200.0
const BASKET_MAX := 1100.0
const BASKET_SPEED := 720.0
const SPAWN_MIN := 240.0
const SPAWN_MAX := 1120.0
const GROUND_Y := 640.0

# Benda jatuh
const APPLE_SIZE := Vector2(87, 91)
const ROCKS := {"rock1": Vector2(122, 80), "rock2": Vector2(140, 90)}

# Posisi UI (koordinat 1280x720)
const R_HOME := Rect2(25, 15, 93, 86)
const R_TIMER := Rect2(29, 116, 192, 96)
const R_TITLE := Rect2(360, 2, 560, 103)
const R_BANNER := Rect2(376, 98, 529, 63)
const R_SCORE := Rect2(1038, 17, 224, 79)
const R_LEFT := Rect2(31, 572, 120, 116)
const R_RIGHT := Rect2(166, 571, 122, 118)
const R_SPARK_L := Rect2(322, 110, 50, 54)
const R_SPARK_R := Rect2(909, 111, 50, 53)

const BROWN_DARK := Color("5a2d0c")
const BROWN_TEXT := Color("6b3a14")
const CREAM := Color("fff6dc")
const TITLE_OUTLINE := Color("8a4315")

static var _tex_cache := {}

var level := 0
var state := "play"           # play, won, lost
var time_left := TIME_LIMIT
var caught := 0
var basket_x := 640.0
var target_x := 640.0
var dragging := false
var hold_left := false
var hold_right := false

var items: Array = []
var fx_text: Array = []
var fx_part: Array = []
var spawn_t := 0.4
var last_spawn_x := -999.0
var rock_streak := 0

var t := 0.0
var result_t := 0.0
var squash_t := 1.0
var shake_t := 1.0
var hurt := 0.0
var bump := 0.0
var last_tick := -1

var font: Font
var retry_btn: Button


# ================= Siapkan =================
func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fp := "res://assets/fonts/Poppins-Bold.ttf"
	font = load(fp) if ResourceLoader.exists(fp) else UIKit.bold_font()
	retry_btn = UIKit.button("Coba Lagi", Color("ff9f1c"), Vector2(280, 76), 34)
	retry_btn.position = Vector2(500, 452)
	retry_btn.visible = false
	retry_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		_restart())
	add_child(retry_btn)


## Dipanggil MiniGame setelah node ditambahkan. `lvl` = nomor teman (makin besar makin cepat).
func setup(lvl: int) -> void:
	level = lvl
	_restart()


func _restart() -> void:
	state = "play"
	time_left = TIME_LIMIT
	caught = 0
	basket_x = 640.0
	target_x = 640.0
	dragging = false
	hold_left = false
	hold_right = false
	items = []
	fx_text = []
	fx_part = []
	spawn_t = 0.4
	last_spawn_x = -999.0
	rock_streak = 0
	t = 0.0
	result_t = 0.0
	squash_t = 1.0
	shake_t = 1.0
	hurt = 0.0
	bump = 0.0
	last_tick = -1
	if retry_btn != null:
		retry_btn.visible = false
	queue_redraw()


# ================= Memuat gambar =================
static func _tex(n: String) -> Texture2D:
	if _tex_cache.has(n):
		return _tex_cache[n]
	var ext := "" if n.contains(".") else ".png"
	var p := "res://assets/catch/%s%s" % [n, ext]
	var tx: Texture2D = null
	if ResourceLoader.exists(p):
		tx = load(p)
	elif FileAccess.file_exists(p):
		# cadangan jika Godot belum selesai mengimpor gambar
		var img := Image.load_from_file(ProjectSettings.globalize_path(p))
		if img != null and not img.is_empty():
			tx = ImageTexture.create_from_image(img)
	_tex_cache[n] = tx
	return tx


func _spr(n: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	var tx := _tex(n)
	if tx != null:
		draw_texture_rect(tx, r, false, mod)


# ================= Input =================
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press(mb.position)
		else:
			_release()
	elif event is InputEventMouseMotion and dragging:
		target_x = clampf((event as InputEventMouseMotion).position.x, BASKET_MIN, BASKET_MAX)


func _press(pos: Vector2) -> void:
	if R_HOME.has_point(pos):
		if state != "won":
			AudioManager.play_sfx("click")
			closed.emit()
		return
	if state != "play":
		return
	if R_LEFT.has_point(pos):
		hold_left = true
	elif R_RIGHT.has_point(pos):
		hold_right = true
	else:
		dragging = true
		target_x = clampf(pos.x, BASKET_MIN, BASKET_MAX)


func _release() -> void:
	hold_left = false
	hold_right = false
	dragging = false


# ================= Permainan =================
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	squash_t = minf(1.0, squash_t + delta * 5.0)
	shake_t = minf(1.0, shake_t + delta * 2.2)
	hurt = maxf(0.0, hurt - delta)
	bump = maxf(0.0, bump - delta * 4.0)
	_update_fx(delta)
	if state == "play":
		_update_play(delta)
	else:
		result_t += delta
	queue_redraw()


func _update_play(delta: float) -> void:
	time_left -= delta
	var secs := ceili(maxf(time_left, 0.0))
	if secs <= 5 and secs > 0 and secs != last_tick:
		last_tick = secs
		AudioManager.play_sfx("tick", 1.3)

	# gerakkan keranjang
	var axis := Input.get_axis("move_left", "move_right")
	if hold_left:
		axis -= 1.0
	if hold_right:
		axis += 1.0
	axis = clampf(axis, -1.0, 1.0)
	if absf(axis) > 0.0:
		basket_x += axis * BASKET_SPEED * delta
		target_x = basket_x
	elif dragging:
		basket_x = move_toward(basket_x, target_x, 1500.0 * delta)
	basket_x = clampf(basket_x, BASKET_MIN, BASKET_MAX)

	# munculkan benda
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(0.5, 0.88 - level * 0.05) * randf_range(0.85, 1.15)
		_spawn()

	# gerakkan benda
	var i := items.size() - 1
	while i >= 0:
		var it: Dictionary = items[i]
		var p: Vector2 = it["p"]
		var prev_y := p.y
		p.y += float(it["v"]) * delta
		it["p"] = p
		it["age"] = float(it["age"]) + delta
		it["rot"] = float(it["rot"]) + float(it["spin"]) * delta
		var gone := false
		if prev_y < RIM_Y and p.y >= RIM_Y and absf(p.x - basket_x) < CATCH_HALF:
			gone = true
			_on_hit(it)
			if state != "play":
				return
		elif p.y > GROUND_Y + 60.0:
			gone = true
		if gone:
			items.remove_at(i)
		i -= 1

	if time_left <= 0.0:
		_lose()


func _spawn() -> void:
	var bad := randf() < 0.24 and rock_streak < 2
	rock_streak = rock_streak + 1 if bad else 0
	var x := randf_range(SPAWN_MIN, SPAWN_MAX)
	for k in 6:
		if absf(x - last_spawn_x) >= 110.0:
			break
		x = randf_range(SPAWN_MIN, SPAWN_MAX)
	last_spawn_x = x
	var kind := "apple"
	var sz := APPLE_SIZE
	var spin := randf_range(-0.25, 0.25)
	if bad:
		var keys: Array = ROCKS.keys()
		kind = keys[randi() % keys.size()]
		sz = ROCKS[kind]
		spin = 0.0
	items.append({
		"p": Vector2(x, 140.0),
		"v": randf_range(200.0, 255.0) + level * 18.0 + (15.0 if bad else 0.0),
		"bad": bad, "kind": kind, "size": sz,
		"rot": randf_range(-0.1, 0.1), "spin": spin, "age": 0.0})


func _on_hit(it: Dictionary) -> void:
	var p: Vector2 = it["p"]
	if it["bad"]:
		var had := caught > 0
		caught = maxi(0, caught - 1)
		shake_t = 0.0
		hurt = 0.5
		AudioManager.play_sfx("wrong")
		fx_text.append({"p": Vector2(basket_x, RIM_Y - 40.0), "t": 0.0,
			"s": "-1" if had else "Aduh!", "c": Color("ff6b6b")})
		for k in 6:
			fx_part.append({"p": Vector2(basket_x, RIM_Y), "t": 0.0, "c": Color("b0bec5"),
				"v": Vector2(randf_range(-160.0, 160.0), randf_range(-260.0, -80.0))})
	else:
		caught += 1
		squash_t = 0.0
		bump = 1.0
		AudioManager.play_sfx("catch", randf_range(0.95, 1.15))
		fx_text.append({"p": Vector2(p.x, RIM_Y - 40.0), "t": 0.0, "s": "+1", "c": Color("fff176")})
		for k in 9:
			fx_part.append({"p": Vector2(p.x, RIM_Y), "t": 0.0, "c": Color("ffd54f"),
				"v": Vector2(randf_range(-190.0, 190.0), randf_range(-300.0, -100.0))})
		if caught >= GOAL:
			state = "won"
			result_t = 0.0
			won.emit(caught)


func _lose() -> void:
	time_left = 0.0
	state = "lost"
	result_t = 0.0
	_release()
	retry_btn.visible = true
	AudioManager.play_sfx("wrong")
	AudioManager.speak("Waktu habis! Ayo coba lagi!")


func _update_fx(delta: float) -> void:
	for f in fx_text:
		f["t"] = float(f["t"]) + delta
	fx_text = fx_text.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 0.8)
	for f in fx_part:
		f["t"] = float(f["t"]) + delta
		var v: Vector2 = f["v"]
		v.y += 700.0 * delta
		f["v"] = v
		f["p"] = (f["p"] as Vector2) + v * delta
	fx_part = fx_part.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 0.55)


# ================= Gambar =================
func _text(s: String, c: Vector2, fs: int, fill: Color, outline: Color = Color.BLACK, osz: int = 0) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
	var p := Vector2(c.x - w * 0.5, y)
	if osz > 0:
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, osz, outline)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fill)


func _ease_out_back(x: float) -> float:
	var k := x - 1.0
	return 1.0 + 2.70158 * k * k * k + 1.70158 * k * k


func _draw() -> void:
	var bg := _tex("bg_catch.jpg")
	if bg != null:
		draw_texture_rect(bg, Rect2(Vector2.ZERO, VIEW), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color("6ec6ff"))

	# percikan di sisi banner
	var pulse := 1.0 + sin(t * 6.0) * 0.07
	for pair in [["spark_l", R_SPARK_L], ["spark_r", R_SPARK_R]]:
		var r: Rect2 = pair[1]
		var c := r.get_center()
		draw_set_transform(c, 0.0, Vector2(pulse, pulse))
		_spr(pair[0], Rect2(-r.size / 2.0, r.size))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for it in items:
		_draw_item(it)
	_draw_basket()
	_draw_fx()
	_draw_ui()
	if state != "play":
		_draw_result()


func _draw_item(it: Dictionary) -> void:
	var p: Vector2 = it["p"]
	var sz: Vector2 = it["size"]
	var a := clampf(float(it["age"]) / 0.25, 0.0, 1.0) * clampf(1.0 - (p.y - GROUND_Y) / 50.0, 0.0, 1.0)
	if a <= 0.0:
		return
	if p.y < RIM_Y:
		var col := Color(1, 1, 1, 0.4 * a)
		var top := p.y - sz.y * 0.5 - 8.0
		for k in 3:
			var l := 36.0 - absf(k - 1) * 12.0
			var ox := (k - 1) * 16.0
			draw_line(Vector2(p.x + ox, top - l), Vector2(p.x + ox, top), col, 2.5, true)
	draw_set_transform(p, float(it["rot"]), Vector2.ONE)
	_spr(it["kind"], Rect2(-sz / 2.0, sz), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_basket() -> void:
	var k := sin(squash_t * PI) if squash_t < 1.0 else 0.0
	var off := sin(t * 60.0) * 9.0 * (1.0 - shake_t) if shake_t < 1.0 else 0.0
	var pos := Vector2(basket_x + off, BASKET_TOP + BASKET_SIZE.y)
	draw_set_transform(pos, 0.0, Vector2(1.0 + k * 0.07, 1.0 - k * 0.09))
	var mod := Color.WHITE.lerp(Color(1.0, 0.5, 0.5), clampf(hurt / 0.5, 0.0, 1.0))
	_spr("basket", Rect2(-BASKET_SIZE.x / 2.0, -BASKET_SIZE.y, BASKET_SIZE.x, BASKET_SIZE.y), mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fx() -> void:
	for f in fx_part:
		var k := float(f["t"]) / 0.55
		var c: Color = f["c"]
		c.a = 1.0 - k
		draw_circle(f["p"], 6.0 * (1.0 - k) + 1.5, c)
	for f in fx_text:
		var k := float(f["t"]) / 0.8
		var c: Color = f["c"]
		c.a = 1.0 - k * k
		var p: Vector2 = f["p"] + Vector2(0, -70.0 * k)
		_text(str(f["s"]), p, 40, c, Color(BROWN_DARK, c.a), 8)


func _draw_ui() -> void:
	var slide := 1.0 - clampf(t / 0.6, 0.0, 1.0)
	slide = slide * slide

	# tombol rumah
	_spr("home", R_HOME)

	# timer
	_spr("timer", R_TIMER)
	var low := state == "play" and time_left <= 10.0
	var secs := ceili(maxf(time_left, 0.0))
	var tsc := 1.0 + (0.14 * absf(sin(t * 6.0)) if low else 0.0)
	_text(str(secs), Vector2(157, 168), int(46 * tsc), Color("ff9e9e") if low else Color.WHITE, BROWN_DARK, 8)

	# judul + petunjuk (meluncur turun saat mulai)
	var dy := -slide * 140.0
	_spr("title", Rect2(R_TITLE.position + Vector2(0, dy), R_TITLE.size))
	_text("Tangkap Apel!", Vector2(640, 52 + dy), 50, CREAM, TITLE_OUTLINE, 11)
	_spr("banner", Rect2(R_BANNER.position + Vector2(0, dy), R_BANNER.size))
	_text("Tangkap %d apel, hindari batu!" % GOAL, Vector2(640, 127 + dy), 24, BROWN_TEXT)

	# skor (membal saat apel masuk)
	var sc := 1.0 + bump * 0.1
	var sc_c := R_SCORE.get_center()
	draw_set_transform(sc_c, 0.0, Vector2(sc, sc))
	_spr("score", Rect2(-R_SCORE.size / 2.0, R_SCORE.size))
	_text("%d / %d" % [caught, GOAL], Vector2(1189, 56) - sc_c, 40, Color.WHITE, BROWN_DARK, 7)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# tombol panah (mengecil saat ditahan)
	for pair in [["left", R_LEFT, hold_left], ["right", R_RIGHT, hold_right]]:
		var r: Rect2 = pair[1]
		var held: bool = pair[2]
		var s := 0.92 if held else 1.0
		draw_set_transform(r.get_center(), 0.0, Vector2(s, s))
		_spr(pair[0], Rect2(-r.size / 2.0, r.size), Color(0.85, 0.85, 0.85) if held else Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_result() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.05, 0.1, 0.2, 0.5))
	var win := state == "won"
	var k := _ease_out_back(clampf(result_t / 0.4, 0.0, 1.0))
	var c := Vector2(640, 330)
	draw_set_transform(c, 0.0, Vector2(k, k))
	_spr("title", Rect2(-320, -150, 640, 117))
	_text("Hebat!" if win else "Waktu Habis!", Vector2(0, -150 + 56), 58, CREAM, TITLE_OUTLINE, 12)
	_spr("banner", Rect2(-280, -20, 560, 66))
	var msg := "Kamu menangkap %d apel!  +3 koin" % GOAL if win else "Baru dapat %d / %d apel. Ayo coba lagi!" % [caught, GOAL]
	_text(msg, Vector2(0, 13), 23, BROWN_TEXT)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
