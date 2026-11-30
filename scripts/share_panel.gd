extends Control
## Puzzle BAGI ROTI SAMA RATA (Kastil Pembagian).
## Ada N roti dan P piring. Pemain menaruh roti ke tiap piring (tombol + / -) sampai semua piring
## mendapat jumlah sama dan tidak ada roti tersisa, lalu menekan Cek. Itu adalah pembagian N : P.
## Sinyal `completed(total, plates)` dikirim setelah berhasil.

signal completed(total: int, plates: int)

const BOX := Rect2(140, 50, 1000, 640)
const PLATE_Y := 380.0
const BREAD := Color("e0a458")
const BREAD_DARK := Color("a8692d")

var _total := 0
var _plates := 0
var _cnt: Array = []
var _locked := false
var _board: Control
var _plate_ui: Control
var _eq: Label
var _tray: Label
var _fb: Label


func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.22, 0.7)
	add_child(dim)
	UIKit.fill(dim)
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	UIKit.fill(_board)
	_board.draw.connect(_draw_board)
	var title := UIKit.label("Bagi Roti Sama Rata", 44, Color("e08e00"))
	title.position = Vector2(140, 60)
	title.size = Vector2(1000, 60)
	add_child(title)
	_eq = UIKit.label("", 34, UIKit.INK)
	_eq.position = Vector2(140, 128)
	_eq.size = Vector2(1000, 50)
	add_child(_eq)
	_tray = UIKit.label("", 30, UIKit.INK)
	_tray.position = Vector2(140, 190)
	_tray.size = Vector2(1000, 40)
	add_child(_tray)
	_plate_ui = Control.new()
	_plate_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate_ui)
	UIKit.fill(_plate_ui)
	_fb = UIKit.label("", 30, UIKit.INK)
	_fb.position = Vector2(140, 556)
	_fb.size = Vector2(1000, 40)
	add_child(_fb)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	row.position = Vector2(140, 604)
	row.size = Vector2(1000, 70)
	add_child(row)
	var b1 := UIKit.button("Ulangi", Color("ff7043"), Vector2(190, 64), 32)
	b1.pressed.connect(_reset)
	row.add_child(b1)
	var b2 := UIKit.button("Cek!", Color("3ddc84"), Vector2(220, 64), 32)
	b2.pressed.connect(_check)
	row.add_child(b2)
	var b3 := UIKit.button("Tutup", Color("90a4ae"), Vector2(160, 64), 32)
	b3.pressed.connect(_close)
	row.add_child(b3)


func open(total: int, plates: int) -> void:
	_total = total
	_plates = plates
	_cnt = []
	for i in plates:
		_cnt.append(0)
	_locked = false
	for ch in _plate_ui.get_children():
		_plate_ui.remove_child(ch)
		ch.queue_free()
	for i in plates:
		var cx := _plate_x(i)
		var minus := UIKit.button("-", Color("ff7043"), Vector2(70, 60), 36)
		minus.position = Vector2(cx - 80.0, 470.0)
		minus.pressed.connect(_add.bind(i, -1))
		_plate_ui.add_child(minus)
		var plus := UIKit.button("+", Color("3ddc84"), Vector2(70, 60), 36)
		plus.position = Vector2(cx + 10.0, 470.0)
		plus.pressed.connect(_add.bind(i, 1))
		_plate_ui.add_child(plus)
	_set_msg("Taruh roti ke piring sampai jumlahnya sama!", UIKit.INK)
	visible = true
	AudioManager.play_sfx("open")
	_refresh()


func _plate_x(i: int) -> float:
	var gap := minf(230.0, 820.0 / float(maxi(_plates, 1)))
	return BOX.position.x + BOX.size.x * 0.5 + (float(i) - (_plates - 1) * 0.5) * gap


func _remaining() -> int:
	var used := 0
	for c in _cnt:
		used += int(c)
	return _total - used


func _add(i: int, d: int) -> void:
	if _locked:
		return
	if d > 0 and _remaining() <= 0:
		_set_msg("Roti sudah habis! Kurangi dulu dari piring lain.", Color("e53935"))
		AudioManager.play_sfx("wrong")
		return
	if d < 0 and int(_cnt[i]) <= 0:
		return
	_cnt[i] = int(_cnt[i]) + d
	AudioManager.play_sfx("click")
	_set_msg("", UIKit.INK)
	_refresh()


func _reset() -> void:
	if _locked:
		return
	for i in _cnt.size():
		_cnt[i] = 0
	AudioManager.play_sfx("click")
	_set_msg("Mulai lagi. Bagi roti sama rata ya!", UIKit.INK)
	_refresh()


func _check() -> void:
	if _locked:
		return
	if _remaining() > 0:
		_set_msg("Masih ada %d roti di keranjang. Bagikan semuanya!" % _remaining(), Color("e53935"))
		AudioManager.play_sfx("wrong")
		return
	var first := int(_cnt[0])
	for c in _cnt:
		if int(c) != first:
			_set_msg("Belum sama rata. Ada piring yang lebih banyak!", Color("e53935"))
			AudioManager.play_sfx("wrong")
			return
	_locked = true
	AudioManager.play_sfx("correct")
	_set_msg("Hebat! %d : %d = %d roti untuk tiap piring!" % [_total, _plates, first], Color("2e9e5b"))
	await get_tree().create_timer(1.4).timeout
	visible = false
	completed.emit(_total, _plates)


func _close() -> void:
	if _locked:
		return
	visible = false
	AudioManager.play_sfx("close")


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _set_msg(t: String, col: Color) -> void:
	_fb.text = t
	_fb.add_theme_color_override("font_color", col)


func _refresh() -> void:
	_eq.text = "%d roti dibagi ke %d piring.   %d : %d = ?" % [_total, _plates, _total, _plates]
	_tray.text = "Roti di keranjang: %d" % _remaining()
	_board.queue_redraw()


# ---------- Gambar ----------
func _draw_loaf(c: Control, p: Vector2) -> void:
	c.draw_circle(p, 20.0, BREAD_DARK)
	c.draw_circle(p, 17.0, BREAD)
	c.draw_arc(p + Vector2(0, -2), 9.0, PI * 1.1, PI * 1.9, 10, BREAD_DARK, 2.0)


func _draw_board() -> void:
	var c := _board
	c.draw_style_box(UIKit.box(Color("fff8e7"), 40, UIKit.GOLD, 8), BOX)
	# keranjang roti (roti yang belum dibagikan)
	var rem := _remaining()
	for k in rem:
		_draw_loaf(c, Vector2(BOX.position.x + 90.0 + (k % 12) * 42.0, 276.0 + (k / 12) * 42.0))
	for i in _plates:
		var cx := _plate_x(i)
		c.draw_set_transform(Vector2(cx, PLATE_Y), 0.0, Vector2(1.0, 0.32))
		c.draw_circle(Vector2.ZERO, 104.0, Color(0, 0, 0, 0.12))
		c.draw_circle(Vector2.ZERO, 96.0, Color("ffffff"))
		c.draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 48, Color("b0bec5"), 4.0)
		c.draw_circle(Vector2.ZERO, 66.0, Color("eceff1"))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var n := int(_cnt[i])
		for k in n:
			_draw_loaf(c, Vector2(cx - 44.0 + (k % 3) * 44.0, PLATE_Y - 20.0 - (k / 3) * 30.0))
		c.draw_string(ThemeDB.fallback_font, Vector2(cx - 40.0, PLATE_Y + 68.0), str(n), HORIZONTAL_ALIGNMENT_CENTER, 80, 44, UIKit.INK)
