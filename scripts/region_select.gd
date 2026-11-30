extends Control
## Halaman Pilih Wilayah (beranimasi).
## Visual dasar berasal dari assets/region_select_modern.png (1672x941).
## Gambar itu dipotong per elemen (assets/regionselect/*.png) supaya tiap kartu,
## judul, tombol kembali, dan penghitung bintang bisa bergerak sendiri-sendiri.
## "plate.png" adalah latar tanpa elemen-elemen tadi; ia hanya dipasang selagi ada
## elemen yang bergerak jauh (masuk / keluar), saat diam yang tampil gambar asli.
##
## Animasi:
##  - Masuk : judul jatuh memantul, tombol kembali & bintang meluncur dari sisi,
##            kartu naik berurutan, bintang di kartu muncul satu per satu.
##  - Diam  : cahaya kartu berdenyut, tombol "Main" berkilau, judul bernapas,
##            percikan berkelip.
##  - Sorot : kartu terangkat + membesar + bayangan muncul.
##  - Pilih : kartu lain jatuh & memudar, kartu terpilih membesar lalu layar memutih.
##  - Terkunci: kartu bergoyang.

const ART_SIZE := Vector2(1672, 941)
const ART_PATH := "res://assets/region_select_modern.png"
const SLICE_DIR := "res://assets/regionselect/"
const SHINE_SHADER := preload("res://shaders/region_shine.gdshader")

# Potongan: posisi & ukuran pada gambar 1672x941.
const SLICES := {
	"card0": Rect2(24, 115, 486, 749),
	"card1": Rect2(475, 185, 369, 639),
	"card2": Rect2(845, 187, 368, 640),
	"card3": Rect2(1222, 154, 367, 674),
	"title": Rect2(457, 0, 758, 194),
	"back": Rect2(4, 0, 330, 156),
	"counter": Rect2(1367, 10, 299, 132),
	"spark_back": Rect2(292, 7, 76, 85),
	"spark_card": Rect2(60, 150, 100, 77),
}

# Semua koordinat di bawah ini dalam piksel gambar (1672x941).
# Batas luar tiap kartu (area sorot & tekan).
const CARD_RECTS := [
	Rect2(101, 203, 357, 612),
	Rect2(494, 224, 328, 586),
	Rect2(858, 224, 334, 586),
	Rect2(1238, 224, 330, 586),
]
# Tombol "Main" / "Terkunci" tiap kartu.
const BUTTON_RECTS := [
	Rect2(133, 693, 299, 92),
	Rect2(527, 702, 270, 83),
	Rect2(898, 702, 270, 83),
	Rect2(1273, 702, 270, 83),
]
# Area isi kartu (deskripsi, kunci, tombol) yang ditimpa saat wilayah terbuka.
const BODY_RECTS := [
	Rect2(130, 510, 306, 286),
	Rect2(517, 510, 284, 286),
	Rect2(887, 510, 284, 286),
	Rect2(1263, 510, 284, 286),
]
const BACK_RECT := Rect2(30, 22, 285, 106)
const COUNTER_AREA := Rect2(1495, 48, 137, 54)
const STAR_ROW_Y := 622.0
const STAR_SIZE := 52.0
const STAR_GAP := 6.0

const CARD_TOP := Color("fbf0e2")
const CARD_BOTTOM := Color("f7eee0")
const TEXT_COLOR := Color("1d4a7a")

# Waktu animasi masuk (detik).
const CARD_START := 0.5
const CARD_STEP := 0.13
const CARD_DUR := 0.6

var _scale := Vector2.ONE
var _plate: TextureRect
var _flash: ColorRect

var _cards: Array[Control] = []      # akar kartu (masuk / keluar / goyang)
var _bodies: Array[Control] = []     # isi kartu (sorot / tekan)
var _shadows: Array[Control] = []
var _glows: Dictionary = {}          # indeks kartu -> panel cahaya
var _stars: Array = [[], [], [], []] # TextureRect bintang per kartu
var _main_btns: Dictionary = {}      # indeks kartu -> overlay tombol "Main"
var _hover_tw: Array = [null, null, null, null]
var _plate_tw: Tween

var _title: Control
var _title_body: Control
var _back: Control
var _back_body: Control
var _counter: Control
var _counter_label: Label
var _sparks: Array[Control] = []

var _input_ready := false
var _busy := false


func _ready() -> void:
	_scale = Vector2(1280.0, 720.0) / ART_SIZE
	_build_plate()
	for i in GameState.regions.size():
		_build_card(i)
	_build_title()
	_build_counter()
	_build_back_button()
	_build_sparks()
	_build_flash()
	AudioManager.speak("Pilih wilayah petualanganmu!", false)
	_play_entrance()


# ---------- Konversi koordinat gambar -> viewport ----------
func _r(rect: Rect2) -> Rect2:
	return Rect2(rect.position * _scale, rect.size * _scale)


## Persegi (koordinat gambar) -> koordinat lokal di dalam sebuah potongan.
func _local(root: Control, art_rect: Rect2) -> Rect2:
	var vr := _r(art_rect)
	return Rect2(vr.position - root.position, vr.size)


func _gradient_rect(rect: Rect2, top: Color, bottom: Color) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, top)
	g.set_color(1, bottom)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 64
	var tr := TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = rect.position
	tr.size = rect.size
	return tr


# ---------- Potongan (akar -> isi -> gambar) ----------
## Akar: dipakai animasi masuk/keluar. Isi: dipakai animasi sorot/diam.
func _make_piece(slice_name: String) -> Control:
	var rect := _r(SLICES[slice_name])
	var root := Control.new()
	root.name = slice_name.to_pascal_case()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.position = rect.position
	root.size = rect.size
	root.pivot_offset = rect.size / 2.0
	root.set_meta("home", rect.position)
	add_child(root)
	return root


func _make_body(root: Control, slice_name: String) -> Control:
	var body := Control.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size = root.size
	body.pivot_offset = root.size / 2.0
	root.add_child(body)
	var art := TextureRect.new()
	art.name = "Art"
	art.texture = load(SLICE_DIR + slice_name + ".png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = root.size
	body.add_child(art)
	return body


## Bayangan / cahaya lembut berbentuk kartu (tanpa gambar tambahan).
func _soft_panel(rect: Rect2, color: Color, glow_size: int, offset: Vector2) -> Panel:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(int(46.0 * _scale.x))
	sb.shadow_color = color
	sb.shadow_size = glow_size
	sb.shadow_offset = offset
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = rect.position
	p.size = rect.size
	return p


# ---------- Latar bersih & kilatan putih ----------
func _build_plate() -> void:
	_plate = TextureRect.new()
	_plate.name = "Plate"
	_plate.texture = load(SLICE_DIR + "plate.png")
	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.stretch_mode = TextureRect.STRETCH_SCALE
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.anchor_right = 1.0
	_plate.anchor_bottom = 1.0
	_plate.modulate.a = 1.0
	add_child(_plate)


func _set_plate(on: bool, dur: float) -> void:
	if _plate_tw != null and _plate_tw.is_valid():
		_plate_tw.kill()
	_plate_tw = create_tween()
	_plate_tw.tween_property(_plate, "modulate:a", 1.0 if on else 0.0, dur)


func _build_flash() -> void:
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color.WHITE
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.anchor_right = 1.0
	_flash.anchor_bottom = 1.0
	_flash.modulate.a = 1.0
	add_child(_flash)


# ---------- Judul ----------
func _build_title() -> void:
	_title = _make_piece("title")
	_title_body = _make_body(_title, "title")


# ---------- Penghitung bintang (kanan atas) ----------
func _build_counter() -> void:
	_counter = _make_piece("counter")
	var body := _make_body(_counter, "counter")
	var patch := _gradient_rect(_local(_counter, COUNTER_AREA), Color("0a69c0"), Color("0660b5"))
	body.add_child(patch)
	_counter_label = Label.new()
	_counter_label.text = "0/%d" % GameState.max_stars()
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_counter_label.add_theme_font_size_override("font_size", 34)
	_counter_label.add_theme_color_override("font_color", Color.WHITE)
	_counter_label.add_theme_color_override("font_outline_color", Color("063a7a"))
	_counter_label.add_theme_constant_override("outline_size", 6)
	_counter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lr := _local(_counter, COUNTER_AREA)
	_counter_label.position = lr.position
	_counter_label.size = lr.size
	body.add_child(_counter_label)


# ---------- Percikan ----------
func _build_sparks() -> void:
	for n in ["spark_card", "spark_back"]:
		var root := _make_piece(n)
		_make_body(root, n)
		root.modulate.a = 0.0
		_sparks.append(root)


# ---------- Kartu wilayah ----------
func _build_card(i: int) -> void:
	var unlocked: bool = GameState.is_unlocked(i)
	var slice_name := "card%d" % i
	var root := _make_piece(slice_name)
	var body := _make_body(root, slice_name)
	_cards.append(root)
	_bodies.append(body)
	var card_local := _local(root, CARD_RECTS[i])

	# Bayangan (muncul saat disorot) dan cahaya (kartu terbuka) di belakang gambar kartu.
	var shadow := _soft_panel(card_local, Color(0.02, 0.12, 0.3, 0.4), 26, Vector2(0, 16))
	shadow.modulate.a = 0.0
	body.add_child(shadow)
	body.move_child(shadow, 0)
	_shadows.append(shadow)
	if unlocked:
		var glow := _soft_panel(card_local, Color(0.75, 1.0, 0.3, 0.85), 28, Vector2.ZERO)
		glow.modulate.a = 0.0
		body.add_child(glow)
		body.move_child(glow, 0)
		_glows[i] = glow

	# Kartu pertama sudah tergambar sebagai "terbuka"; hanya bintangnya yang diperbarui.
	# Kartu lain ditimpa hanya jika sudah terbuka.
	if i == 0:
		_stars[i] = _draw_stars(root, body, i, BODY_RECTS[i])
	elif unlocked:
		_draw_unlocked_body(root, body, i)
	if unlocked:
		_add_main_button(root, body, i)

	var hit := _add_hit_button(body, "RegionHit%d" % i, card_local, func() -> void: _on_region_pressed(i))
	hit.mouse_entered.connect(func() -> void: _hover(i, true))
	hit.mouse_exited.connect(func() -> void: _hover(i, false))
	hit.button_down.connect(func() -> void: _press(i))


func _draw_unlocked_body(root: Control, body: Control, i: int) -> void:
	var rect: Rect2 = BODY_RECTS[i]
	body.add_child(_gradient_rect(_local(root, rect), CARD_TOP, CARD_BOTTOM))

	# Deskripsi wilayah
	var desc := Label.new()
	desc.text = GameState.regions[i]["desc"]
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 17)
	desc.add_theme_color_override("font_color", TEXT_COLOR)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dr := _local(root, Rect2(rect.position.x + 14, 505, rect.size.x - 28, 120))
	desc.position = dr.position
	desc.size = dr.size
	body.add_child(desc)

	# Bintang
	_stars[i] = _draw_stars(root, body, i, rect)


## Tombol "Main": potongan tombol hijau dari gambar kartu pertama + kilau + denyut.
func _add_main_button(root: Control, body: Control, i: int) -> void:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(ART_PATH)
	atlas.region = BUTTON_RECTS[0]
	var btn := TextureRect.new()
	btn.name = "MainButton"
	btn.texture = atlas
	btn.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	btn.stretch_mode = TextureRect.STRETCH_SCALE
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var br := _local(root, BUTTON_RECTS[i])
	btn.position = br.position
	btn.size = br.size
	btn.pivot_offset = br.size / 2.0
	var mat := ShaderMaterial.new()
	mat.shader = SHINE_SHADER
	var art_tex: Texture2D = atlas.atlas
	var tex_size := Vector2(art_tex.get_width(), art_tex.get_height())
	var reg: Rect2 = BUTTON_RECTS[0]
	mat.set_shader_parameter("uv_region", Vector4(reg.position.x / tex_size.x, reg.position.y / tex_size.y, reg.size.x / tex_size.x, reg.size.y / tex_size.y))
	btn.material = mat
	body.add_child(btn)
	_main_btns[i] = btn


## Menggambar ulang deretan bintang. Mengembalikan daftar bintangnya (untuk animasi muncul).
func _draw_stars(root: Control, body: Control, i: int, rect: Rect2) -> Array:
	var earned: int = GameState.stars_in_region(i)
	var total: int = GameState.CHALLENGES_PER_REGION
	var out: Array = []

	# Kartu pertama: hapus baris bintang bawaan gambar sebelum digambar ulang.
	if i == 0:
		var row := Rect2(rect.position.x + 14, STAR_ROW_Y - 6, rect.size.x - 28, STAR_SIZE + 12)
		body.add_child(_gradient_rect(_local(root, row), Color("faf2de"), Color("faf2de")))

	var star_tex: Texture2D = load("res://assets/sprites/star.png")
	var row_w := total * STAR_SIZE + (total - 1) * STAR_GAP
	var start_x := rect.position.x + rect.size.x / 2.0 - row_w / 2.0
	for k in total:
		var star := TextureRect.new()
		star.texture = star_tex
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if k >= earned:
			star.self_modulate = Color(0.55, 0.5, 0.45)
		var sr := _local(root, Rect2(start_x + k * (STAR_SIZE + STAR_GAP), STAR_ROW_Y, STAR_SIZE, STAR_SIZE))
		star.position = sr.position
		star.size = sr.size
		star.pivot_offset = sr.size / 2.0
		star.scale = Vector2.ZERO
		body.add_child(star)
		out.append(star)
	return out


# ---------- Tombol Kembali ----------
func _build_back_button() -> void:
	_back = _make_piece("back")
	_back_body = _make_body(_back, "back")
	var hit := _add_hit_button(_back_body, "BackHit", _local(_back, BACK_RECT), _on_back_pressed)
	hit.mouse_entered.connect(func() -> void: _hover_back(true))
	hit.mouse_exited.connect(func() -> void: _hover_back(false))
	hit.button_down.connect(func() -> void:
		if _input_ready and not _busy:
			_tween_to(_back_body, Vector2(1.1, 1.1), Vector2.ZERO, 0.08))


func _add_hit_button(parent: Control, node_name: String, rect: Rect2, action: Callable) -> Button:
	var hit := Button.new()
	hit.name = node_name
	hit.text = ""
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.position = rect.position
	hit.size = rect.size
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		hit.add_theme_stylebox_override(state, empty)
	hit.pressed.connect(action)
	parent.add_child(hit)
	return hit


# =====================================================================
#  ANIMASI MASUK
# =====================================================================
func _fly_in(piece: Control, from_offset: Vector2, delay: float, dur: float, from_scale: float,
		pos_trans: Tween.TransitionType = Tween.TRANS_BACK) -> void:
	var home: Vector2 = piece.get_meta("home")
	piece.position = home + from_offset
	piece.scale = Vector2.ONE * from_scale
	piece.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(piece, "position", home, dur).set_delay(delay).set_trans(pos_trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(piece, "scale", Vector2.ONE, dur).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(piece, "modulate:a", 1.0, dur * 0.4).set_delay(delay)


func _play_entrance() -> void:
	# Layar putih memudar (selaras dengan transisi dari menu utama).
	create_tween().tween_property(_flash, "modulate:a", 0.0, 0.45)

	_fly_in(_title, Vector2(0, -220), 0.15, 0.9, 0.8, Tween.TRANS_BOUNCE)
	_fly_in(_back, Vector2(-300, 0), 0.3, 0.55, 0.9)
	_fly_in(_counter, Vector2(300, 0), 0.4, 0.55, 0.9)

	# Hitung naik pada penghitung bintang.
	var total_stars: int = GameState.total_stars()
	var max_stars: int = GameState.max_stars()
	var tc := create_tween()
	tc.tween_interval(0.85)
	tc.tween_method(func(v: float) -> void:
		_counter_label.text = "%d/%d" % [int(round(v)), max_stars], 0.0, float(total_stars), 0.7)

	for i in _cards.size():
		var d := CARD_START + i * CARD_STEP
		_fly_in(_cards[i], Vector2(0, 170), d, CARD_DUR, 0.8)
		var ts := create_tween()
		ts.tween_interval(d + 0.1)
		ts.tween_callback(func() -> void: AudioManager.play_sfx("pop", 0.95 + 0.1 * i, -3.0))

	var landed := CARD_START + (_cards.size() - 1) * CARD_STEP + CARD_DUR
	_pop_stars(landed - 0.25)

	var master := create_tween()
	master.tween_interval(landed)
	master.tween_callback(_entrance_done)


func _pop_stars(start: float) -> void:
	for i in _stars.size():
		var arr: Array = _stars[i]
		if arr.is_empty():
			continue
		var earned: int = GameState.stars_in_region(i)
		for k in arr.size():
			var star: Control = arr[k]
			var delay := start + i * 0.05 + k * 0.08
			var tw := create_tween()
			tw.tween_property(star, "scale", Vector2.ONE, 0.35).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if k < earned:
				var tsfx := create_tween()
				tsfx.tween_interval(delay)
				tsfx.tween_callback(func() -> void: AudioManager.play_sfx("star", 1.0 + 0.12 * k, -4.0))


func _entrance_done() -> void:
	_set_plate(false, 0.3)
	_input_ready = true
	for s in _sparks:
		create_tween().tween_property(s, "modulate:a", 1.0, 0.25)
	_start_idle()


# =====================================================================
#  ANIMASI DIAM (berulang)
# =====================================================================
func _start_idle() -> void:
	# Judul "bernapas" (hanya membesar, supaya tidak membuka bayangan gambar asli).
	var tt := create_tween().set_loops()
	tt.tween_property(_title_body, "scale", Vector2(1.025, 1.025), 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tt.tween_property(_title_body, "scale", Vector2.ONE, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Penghitung bintang berdenyut sesekali.
	var tcn := create_tween().set_loops()
	tcn.tween_interval(2.6)
	tcn.tween_property(_counter, "scale", Vector2(1.09, 1.09), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tcn.tween_property(_counter, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_SINE)

	# Percikan berkedip.
	for k in _sparks.size():
		var sp: Control = _sparks[k]
		var body: Control = sp.get_child(0)
		var ts := create_tween().set_loops()
		ts.tween_interval(0.2 + 0.35 * k)
		ts.tween_property(body, "scale", Vector2(1.4, 1.4), 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		ts.tween_property(body, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		ts.tween_interval(0.5)

	# Cahaya kartu terbuka berdenyut.
	for i in _glows:
		var glow: Control = _glows[i]
		var tg := create_tween().set_loops()
		tg.tween_property(glow, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tg.tween_property(glow, "modulate:a", 0.3, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Tombol "Main": denyut + kilau.
	var n := 0
	for i in _main_btns:
		var btn: TextureRect = _main_btns[i]
		var mat := btn.material as ShaderMaterial
		var tp := create_tween().set_loops()
		tp.tween_interval(0.25 * n)
		tp.tween_property(btn, "scale", Vector2(1.035, 1.035), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tp.tween_property(btn, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var tsh := create_tween().set_loops()
		tsh.tween_interval(0.5 + 0.4 * n)
		tsh.tween_method(func(v: float) -> void: mat.set_shader_parameter("progress", v), -0.3, 1.4, 0.9)
		tsh.tween_interval(2.2)
		n += 1


# =====================================================================
#  SOROT / TEKAN
# =====================================================================
func _tween_to(node: Control, to_scale: Vector2, to_pos: Vector2, dur: float) -> Tween:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(node, "scale", to_scale, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "position", to_pos, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw


func _hover(i: int, on: bool) -> void:
	if not _input_ready or _busy:
		return
	var unlocked: bool = GameState.is_unlocked(i)
	var s := 1.0
	var lift := 0.0
	if on:
		s = 1.05 if unlocked else 1.025
		lift = -7.0 if unlocked else -3.0
		AudioManager.play_sfx("hover")
	if _hover_tw[i] != null and (_hover_tw[i] as Tween).is_valid():
		(_hover_tw[i] as Tween).kill()
	var tw := _tween_to(_bodies[i], Vector2(s, s), Vector2(0, lift), 0.25)
	tw.tween_property(_shadows[i], "modulate:a", 1.0 if on else 0.0, 0.2)
	_hover_tw[i] = tw


func _press(i: int) -> void:
	if not _input_ready or _busy:
		return
	if _hover_tw[i] != null and (_hover_tw[i] as Tween).is_valid():
		(_hover_tw[i] as Tween).kill()
	var tw := _tween_to(_bodies[i], Vector2(1.08, 1.08), Vector2(0, -8), 0.08)
	_hover_tw[i] = tw


func _hover_back(on: bool) -> void:
	if not _input_ready or _busy:
		return
	if on:
		AudioManager.play_sfx("hover")
	var s := 1.07 if on else 1.0
	_tween_to(_back_body, Vector2(s, s), Vector2.ZERO, 0.2)


# =====================================================================
#  AKSI
# =====================================================================
func _on_region_pressed(i: int) -> void:
	if not _input_ready or _busy:
		return
	if not GameState.is_unlocked(i):
		_shake_locked(i)
		return
	_busy = true
	GameState.current_region = i
	AudioManager.play_sfx("whoosh")
	_launch(i)


func _shake_locked(i: int) -> void:
	AudioManager.play_sfx("wrong")
	var card: Control = _cards[i]
	var home: Vector2 = card.get_meta("home")
	var tw := create_tween()
	for k in 6:
		var amp := 10.0 * (1.0 - float(k) / 6.0)
		tw.tween_property(card, "position:x", home.x + (amp if k % 2 == 0 else -amp), 0.05)
	tw.tween_property(card, "position:x", home.x, 0.05)
	var tr := create_tween()
	for k in 6:
		var ang := 0.045 * (1.0 - float(k) / 6.0)
		tr.tween_property(card, "rotation", ang if k % 2 == 0 else -ang, 0.05)
	tr.tween_property(card, "rotation", 0.0, 0.05)


## Kartu terpilih membesar, yang lain jatuh & memudar, lalu layar memutih -> pindah scene.
func _launch(i: int) -> void:
	_set_plate(true, 0.12)
	var tw := create_tween().set_parallel(true)

	var n := 0
	for j in _cards.size():
		if j == i:
			continue
		var c: Control = _cards[j]
		var home: Vector2 = c.get_meta("home")
		var d := 0.03 * n
		tw.tween_property(c, "position:y", home.y + 110.0, 0.35).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "scale", Vector2(0.88, 0.88), 0.35).set_delay(d).set_trans(Tween.TRANS_SINE)
		tw.tween_property(c, "modulate:a", 0.0, 0.3).set_delay(d)
		n += 1

	var t_home: Vector2 = _title.get_meta("home")
	tw.tween_property(_title, "position:y", t_home.y - 200.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_title, "modulate:a", 0.0, 0.3)
	var b_home: Vector2 = _back.get_meta("home")
	tw.tween_property(_back, "position:x", b_home.x - 300.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_back, "modulate:a", 0.0, 0.3)
	var c_home: Vector2 = _counter.get_meta("home")
	tw.tween_property(_counter, "position:x", c_home.x + 300.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_counter, "modulate:a", 0.0, 0.3)
	for s in _sparks:
		tw.tween_property(s, "modulate:a", 0.0, 0.2)

	# Kartu terpilih: loncat kecil, lalu zoom ke arah pemain.
	var chosen: Control = _cards[i]
	tw.tween_property(chosen, "scale", Vector2(1.1, 1.1), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(chosen, "scale", Vector2(1.55, 1.55), 0.42).set_delay(0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(chosen, "modulate:a", 0.0, 0.18).set_delay(0.55)
	tw.tween_property(_flash, "modulate:a", 1.0, 0.28).set_delay(0.45)
	tw.chain().tween_callback(func() -> void:
		get_tree().change_scene_to_file("res://scenes/region.tscn"))


func _on_back_pressed() -> void:
	if not _input_ready or _busy:
		return
	_busy = true
	AudioManager.play_sfx("back")
	var tw := create_tween().set_parallel(true)
	for c in _cards:
		var home: Vector2 = c.get_meta("home")
		tw.tween_property(c, "position:y", home.y + 90.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "modulate:a", 0.0, 0.25)
	_set_plate(true, 0.1)
	tw.tween_property(_flash, "modulate:a", 1.0, 0.25).set_delay(0.1)
	tw.chain().tween_callback(func() -> void:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
