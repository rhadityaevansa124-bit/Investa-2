class_name MiniGame
extends Control
## Mini game berhitung yang muncul saat pemain bertemu teman / objek.
## Jenis game dipilih dari nomor teman (GAMES), isinya mengikuti operasi wilayah:
##   flash  = Hitung Kilat   (layar penuh, lihat flash_game.gd: hitung benda sebelum waktu habis)
##   catch  = Tangkap Apel   (layar penuh, lihat catch_game.gd)
##   share  = Isi / Bagi Kotak (tambah, ambil, isi kotak, bagi rata)
##            - penjumlahan memakai tampilan layar penuh Isi Keranjang (basket_game.gd)
##   pop    = Pecah Balon    (pecahkan balon yang hasilnya sama dengan target)
## Setelah menang, sinyal `completed` dikirim lalu kuis dibuka oleh region.gd.

signal completed
signal closed

const ARENA := Rect2(160, 150, 960, 400)
const GAMES := ["flash", "catch", "share", "pop", "catch"]
const INK := Color("1d2b64")
const FlashScript := preload("res://scripts/flash_game.gd")
const CatchScript := preload("res://scripts/catch_game.gd")
const BasketScript := preload("res://scripts/basket_game.gd")
const PopScript := preload("res://scripts/pop_game.gd")

var _session := 0
var _region := 0
var _level := 0
var _op := "add"
var _item_name := "apel"
var _item_color := Color("ff4d4d")
var _kind := ""
var _state := "idle"  # idle, play, ask, won
var _t := 0.0
var _arena_style: StyleBoxFlat = null
var _font: Font = ThemeDB.fallback_font

var _title: Label
var _info: Label
var _feedback: Label
var _btn_row: HBoxContainer
var _opts_row: HBoxContainer

# hitung kilat (tampilan penuh ada di flash_game.gd)
var _flash: FlashScript = null

# catch (tampilan penuh ada di catch_game.gd)
var _catch: CatchScript = null

# isi keranjang (tampilan penuh ada di basket_game.gd)
var _basket: BasketScript = null

# pecah balon (tampilan penuh ada di pop_game.gd)
var _pop: PopScript = null

# share
var _have := 0
var _removed: Array = []
var _boxes: Array = []
var _pool := 0
var _share_k := 0
var _share_a := 0
var _share_b := 0


func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_title = UIKit.label("", 44, Color.WHITE, true)
	_title.position = Vector2(0, 16)
	_title.size = Vector2(1280, 60)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_info = UIKit.label("", 26, Color.WHITE, true)
	_info.position = Vector2(90, 78)
	_info.size = Vector2(1100, 64)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)

	_feedback = UIKit.label("", 32, Color.WHITE, true)
	_feedback.position = Vector2(0, 556)
	_feedback.size = Vector2(1280, 48)
	_feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feedback)

	_opts_row = HBoxContainer.new()
	_opts_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_opts_row.add_theme_constant_override("separation", 28)
	_opts_row.position = Vector2(160, 330)
	_opts_row.size = Vector2(960, 110)
	_opts_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_opts_row)

	_btn_row = HBoxContainer.new()
	_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_row.add_theme_constant_override("separation", 24)
	_btn_row.position = Vector2(0, 618)
	_btn_row.size = Vector2(1280, 80)
	_btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_btn_row)


# ================= Membuka / menutup =================
func open(region_idx: int, npc_idx: int) -> void:
	_session += 1
	_region = region_idx
	_level = npc_idx
	var r: Dictionary = GameState.regions[region_idx]
	_op = r["op"]
	_item_name = r["item"]
	_item_color = r["item_color"]
	_kind = GAMES[npc_idx % GAMES.size()]
	_arena_style = UIKit.box(Color(1, 0.97, 0.9, 0.96), 36, r["accent"], 8)
	_t = 0.0
	_feedback.text = ""
	_clear(_btn_row)
	_clear(_opts_row)
	_remove_flash()
	_remove_catch()
	_remove_basket()
	_remove_pop()
	visible = true
	AudioManager.play_sfx("open")
	AudioManager.speak(_instruction())
	match _kind:
		"flash":
			_setup_flash()
		"catch":
			_setup_catch()
		"share":
			if _op == "add":
				_setup_basket()
			else:
				_setup_share()
		_:
			_setup_pop()
	_add_btn("Tutup", Color("90a4ae"), _close, 160.0)
	queue_redraw()


## Petunjuk lisan untuk tiap jenis mini game.
func _instruction() -> String:
	match _kind:
		"flash":
			return "Ayo hitung bendanya! Perhatikan baik-baik, benda akan muncul sebentar."
		"catch":
			return "Ayo tangkap apelnya! Geser keranjangmu, tapi hindari batu ya!"
		"share":
			match _op:
				"sub":
					return "Ayo selesaikan soal ini! Ketuk benda yang harus diambil."
				"mul":
					return "Ayo selesaikan soal ini! Isi setiap kotak dengan jumlah yang sama."
				"div":
					return "Ayo bagi rata! Bagikan bendanya ke semua kotak."
			return "Ayo selesaikan soal ini! Isi keranjang sesuai soal."
	return "Ayo pecahkan balon yang hasilnya sama dengan angka target!"


func _close() -> void:
	AudioManager.stop_speech()
	_session += 1
	_state = "idle"
	_remove_flash()
	_remove_catch()
	_remove_basket()
	_remove_pop()
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _win(msg: String) -> void:
	if _state == "won":
		return
	_state = "won"
	GameState.add_coins(3)
	AudioManager.play_sfx("win")
	AudioManager.speak("Hebat! Kamu berhasil! Kamu dapat tiga koin!")
	_feedback.text = msg + "  +3 koin"
	queue_redraw()
	var sess := _session
	await get_tree().create_timer(1.5).timeout
	if sess != _session or not visible:
		return
	visible = false
	completed.emit()


# ================= Helper UI =================
func _clear(box: Container) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


func _add_btn(text: String, color: Color, cb: Callable, w: float = 220.0) -> Button:
	var b := UIKit.button(text, color, Vector2(w, 70), 30)
	b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		cb.call())
	_btn_row.add_child(b)
	return b


func _set_header(title: String, info: String) -> void:
	_title.text = title
	_info.text = info


func _text(p: Vector2, s: String, fs: int, col: Color, w: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string_outline(_font, p, s, align, w, fs, 8, Color(1, 1, 1, 0.9))
	draw_string(_font, p, s, align, w, fs, col)


func _draw_item(p: Vector2, r: float, col: Color) -> void:
	if _region == 3:
		var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
		draw_colored_polygon(pts, col)
		draw_circle(p + Vector2(-r * 0.2, -r * 0.25), r * 0.2, Color(1, 1, 1, 0.7))
	else:
		draw_circle(p, r, col)
		draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.7))
		draw_rect(Rect2(p + Vector2(-2, -r - 5), Vector2(4, 8)), Color("6d4c41"))


func _draw_items_grid(origin: Vector2, count: int, cols: int, step: float, r: float) -> void:
	for i in count:
		_draw_item(origin + Vector2((i % cols) * step + step / 2.0, floorf(float(i) / cols) * step + step / 2.0), r, _item_color)


func _scatter(n: int, rad: float) -> Array:
	var pts: Array = []
	var tries := 0
	while pts.size() < n and tries < 800:
		tries += 1
		var p := Vector2(
			randf_range(ARENA.position.x + 50.0, ARENA.end.x - 50.0),
			randf_range(ARENA.position.y + 80.0, ARENA.end.y - 50.0))
		var ok := true
		for q in pts:
			if p.distance_to(q) < rad * 2.3:
				ok = false
				break
		if ok:
			pts.append(p)
	return pts


# ================= Gambar utama =================
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.22, 0.78))
	if _arena_style != null:
		draw_style_box(_arena_style, ARENA)
	match _kind:
		"share":
			_draw_share()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _state != "play":
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			match _kind:
				"share":
					_click_share(mb.position)


# ================= 1. Hitung Kilat =================
## Layar penuh "Hitung Kilat!" (flash_game.gd): hitung benda sebelum waktu habis, 2 ronde.
func _setup_flash() -> void:
	_set_header("", "")
	_state = "play"
	_flash = FlashScript.new()
	add_child(_flash)  # ditambahkan terakhir -> menutupi semua elemen lain
	_flash.setup(_level, _region, _item_name, _item_color)
	_flash.won.connect(_on_flash_won)
	_flash.closed.connect(_close)


func _on_flash_won(_n: int) -> void:
	_win("Hebat! Hitunganmu benar semua!")


func _remove_flash() -> void:
	if _flash != null and is_instance_valid(_flash):
		remove_child(_flash)
		_flash.queue_free()
	_flash = null


# ================= 2. Tangkap Apel =================
## Layar penuh "Tangkap Apel!" (catch_game.gd): tangkap 10 apel dalam 30 detik, hindari batu.
func _setup_catch() -> void:
	_set_header("", "")
	_state = "play"
	_catch = CatchScript.new()
	add_child(_catch)  # ditambahkan terakhir -> menutupi semua elemen lain
	_catch.setup(_level)
	_catch.won.connect(_on_catch_won)
	_catch.closed.connect(_close)


func _on_catch_won(n: int) -> void:
	_win("Hebat! Kamu menangkap %d apel!" % n)


func _remove_catch() -> void:
	if _catch != null and is_instance_valid(_catch):
		remove_child(_catch)
		_catch.queue_free()
	_catch = null


# ================= 3a. Isi Keranjang (penjumlahan, layar penuh) =================
## Layar penuh "Isi Keranjang" (basket_game.gd): 5 soal a + b, isi keranjang lalu Cek.
func _setup_basket() -> void:
	_set_header("", "")
	_state = "play"
	_basket = BasketScript.new()
	add_child(_basket)  # ditambahkan terakhir -> menutupi semua elemen lain
	_basket.setup(_level)
	_basket.won.connect(_on_basket_won)
	_basket.closed.connect(_close)


func _on_basket_won(n: int) -> void:
	_win("Hebat! %d keranjang terisi dengan benar!" % n)


func _remove_basket() -> void:
	if _basket != null and is_instance_valid(_basket):
		remove_child(_basket)
		_basket.queue_free()
	_basket = null


# ================= 3b. Isi / Bagi Kotak =================
func _setup_share() -> void:
	_have = 0
	_boxes = []
	_removed = []
	_pool = 0
	match _op:
		"add":
			_share_a = randi_range(2, 5 + _level)
			_share_b = randi_range(2, 5 + _level)
			_set_header("Isi Keranjang", "Masukkan %d + %d = berapa %s ke keranjang? Tekan Tambah / Kurang, lalu Cek." % [_share_a, _share_b, _item_name])
			_add_btn("+ Tambah", Color("3ddc84"), _basket_more, 220.0)
			_add_btn("- Kurang", Color("ff9f1c"), _basket_less, 220.0)
		"sub":
			_share_a = randi_range(6, 10 + _level)
			_share_b = randi_range(2, mini(_share_a - 2, 4 + _level))
			for i in _share_a:
				_removed.append(false)
			_set_header("Ambil Beberapa", "Ada %d %s. Ketuk %d %s untuk diambil, lalu tekan Cek." % [_share_a, _item_name, _share_b, _item_name])
		"mul":
			var n := randi_range(2, 5)
			_share_k = randi_range(2, 3 + mini(_level, 2))
			for i in n:
				_boxes.append(0)
			_set_header("Isi Kotak", "Isi %d kotak, masing-masing %d %s. Ketuk kotak untuk menambah 1, lalu Cek." % [n, _share_k, _item_name])
			_add_btn("Hapus", Color("ff9f1c"), _share_reset, 200.0)
		_:
			var n2 := randi_range(2, 4)
			_share_k = randi_range(2, 3 + mini(_level, 2))
			for i in n2:
				_boxes.append(0)
			_pool = n2 * _share_k
			_set_header("Bagi Rata", "Bagi %d %s sama rata ke %d kotak. Ketuk kotak untuk memasukkan 1, lalu Cek." % [_pool, _item_name, n2])
			_add_btn("Hapus", Color("ff9f1c"), _share_reset, 200.0)
	_add_btn("Cek", Color("3aa6ff"), _share_check, 200.0)
	_state = "play"


func _basket_more() -> void:
	if _state == "play":
		_have = mini(_have + 1, 20)


func _basket_less() -> void:
	if _state == "play":
		_have = maxi(_have - 1, 0)


func _share_reset() -> void:
	if _state != "play":
		return
	for i in _boxes.size():
		_boxes[i] = 0
	if _op == "div":
		_pool = _boxes.size() * _share_k
	_feedback.text = ""


func _share_check() -> void:
	if _state != "play":
		return
	var ok := false
	match _op:
		"add":
			ok = _have == _share_a + _share_b
		"sub":
			var c := 0
			for v in _removed:
				if v:
					c += 1
			ok = c == _share_b
		_:
			ok = true
			for v in _boxes:
				if int(v) != _share_k:
					ok = false
	if ok:
		GameState.record_answer(true)
		_win("Hebat! Hitunganmu tepat!")
	else:
		GameState.record_answer(false)
		AudioManager.play_sfx("wrong")
		_feedback.text = "Belum tepat. Hitung lagi ya!"


func _basket_rect() -> Rect2:
	return Rect2(ARENA.position.x + 330.0, ARENA.position.y + 110.0, 420.0, 250.0)


func _sub_origin() -> Vector2:
	return Vector2(ARENA.position.x + (ARENA.size.x - 7.0 * 96.0) / 2.0, ARENA.position.y + 110.0)


func _box_rect(i: int) -> Rect2:
	var n := _boxes.size()
	var total := n * 180.0 + (n - 1) * 30.0
	var x0 := ARENA.position.x + (ARENA.size.x - total) / 2.0
	return Rect2(x0 + i * 210.0, ARENA.position.y + 190.0, 180.0, 170.0)


func _click_share(pos: Vector2) -> void:
	match _op:
		"sub":
			var o := _sub_origin()
			for i in _removed.size():
				var c := o + Vector2((i % 7) * 96.0 + 48.0, floorf(float(i) / 7.0) * 96.0 + 48.0)
				if pos.distance_to(c) < 42.0:
					_removed[i] = not _removed[i]
					AudioManager.play_sfx("pop")
					return
		"mul", "div":
			for i in _boxes.size():
				if _box_rect(i).has_point(pos):
					if _op == "div":
						if _pool > 0:
							_pool -= 1
							_boxes[i] = int(_boxes[i]) + 1
							AudioManager.play_sfx("drop")
					elif int(_boxes[i]) < 9:
						_boxes[i] = int(_boxes[i]) + 1
						AudioManager.play_sfx("drop")
					return


func _draw_share() -> void:
	match _op:
		"add":
			_text(Vector2(ARENA.position.x + 30, ARENA.position.y + 200), "Target", 34, INK)
			_text(Vector2(ARENA.position.x + 30, ARENA.position.y + 300), "%d" % (_share_a + _share_b), 100, Color("e08e00"))
			var br := _basket_rect()
			draw_style_box(UIKit.box(Color("d9a066"), 28, Color("8d5a2b"), 8), br)
			_draw_items_grid(br.position + Vector2(20, 20), _have, 7, 54.0, 21.0)
		"sub":
			var o := _sub_origin()
			var taken := 0
			for i in _removed.size():
				var c := o + Vector2((i % 7) * 96.0 + 48.0, floorf(float(i) / 7.0) * 96.0 + 48.0)
				_draw_item(c, 30.0, _item_color)
				if _removed[i]:
					taken += 1
					draw_line(c + Vector2(-34, -34), c + Vector2(34, 34), Color("e53935"), 7.0)
					draw_line(c + Vector2(34, -34), c + Vector2(-34, 34), Color("e53935"), 7.0)
			_text(Vector2(ARENA.position.x + 24, ARENA.position.y + 46), "Diambil: %d" % taken, 36, INK)
		_:
			if _op == "div":
				_text(Vector2(ARENA.position.x + 24, ARENA.position.y + 46), "Sisa: %d" % _pool, 36, INK)
				_draw_items_grid(Vector2(ARENA.position.x + 200, ARENA.position.y + 56), _pool, 12, 44.0, 17.0)
			else:
				_text(Vector2(ARENA.position.x + 24, ARENA.position.y + 46), "Tiap kotak: %d" % _share_k, 36, INK)
			for i in _boxes.size():
				var r := _box_rect(i)
				draw_style_box(UIKit.box(Color("fff1c9"), 22, Color("e08e00"), 6), r)
				_draw_items_grid(r.position + Vector2(14, 14), int(_boxes[i]), 3, 50.0, 19.0)


# ================= 4. Pecah Balon =================
## Layar penuh "Pecah Balon!" (pop_game.gd): pecahkan balon yang hasilnya sama dengan target.
func _setup_pop() -> void:
	_set_header("", "")
	_state = "play"
	_pop = PopScript.new()
	add_child(_pop)  # ditambahkan terakhir -> menutupi semua elemen lain
	_pop.setup(_level, _region)
	_pop.won.connect(_on_pop_won)
	_pop.closed.connect(_close)


func _on_pop_won(n: int) -> void:
	_win("Hebat! %d balon yang benar sudah pecah!" % n)


func _remove_pop() -> void:
	if _pop != null and is_instance_valid(_pop):
		remove_child(_pop)
		_pop.queue_free()
	_pop = null
