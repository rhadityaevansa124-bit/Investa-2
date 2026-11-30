extends Control
## Puzzle menyusun jembatan (Hutan Angka).
## Tiap bagian jembatan punya soal penjumlahan "a + b". Pemain memasang kayu sebanyak hasilnya
## (tombol + Kayu / - Kayu), lalu menekan Pasang. Bagian terpasang tersimpan di GameState.
## Setelah semua bagian terpasang -> sinyal `completed`.

signal completed

const BOX := Rect2(140, 50, 1000, 640)
const GAP_X := 300.0
const SEG_W := 170.0
const DECK_Y := 330.0
const MAX_PER_SEGMENT := 4
const WOOD := Color("b5793d")
const WOOD_DARK := Color("6b4423")

var _cur := 0            # kayu yang sedang diletakkan di bagian aktif
var _finishing := false
var _board: Control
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
	_board.draw.connect(_draw_board.bind(_board))
	var title := UIKit.label("Susun Jembatan", 44, Color("e08e00"))
	title.position = Vector2(140, 60)
	title.size = Vector2(1000, 60)
	add_child(title)
	_eq = UIKit.label("", 36, UIKit.INK)
	_eq.position = Vector2(140, 128)
	_eq.size = Vector2(1000, 50)
	add_child(_eq)
	_tray = UIKit.label("", 28, UIKit.INK)
	_tray.position = Vector2(140, 490)
	_tray.size = Vector2(1000, 36)
	add_child(_tray)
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
	var b1 := UIKit.button("- Kayu", Color("ff7043"), Vector2(190, 64), 32)
	b1.pressed.connect(_less)
	row.add_child(b1)
	var b2 := UIKit.button("+ Kayu", Color("3ddc84"), Vector2(190, 64), 32)
	b2.pressed.connect(_more)
	row.add_child(b2)
	var b3 := UIKit.button("Pasang!", Color("3aa6ff"), Vector2(220, 64), 32)
	b3.pressed.connect(_place)
	row.add_child(b3)
	var b4 := UIKit.button("Tutup", Color("90a4ae"), Vector2(160, 64), 32)
	b4.pressed.connect(_close)
	row.add_child(b4)


func open() -> void:
	_cur = 0
	_finishing = false
	_set_msg("Hitung dulu, lalu pasang kayunya!", UIKit.INK)
	visible = true
	AudioManager.play_sfx("open")
	_refresh()


func _close() -> void:
	if _finishing:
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


func _active() -> int:
	return GameState.bridge_segments


func _more() -> void:
	if _finishing or _active() >= GameState.BRIDGE_SEGMENTS.size():
		return
	if _cur >= GameState.wood:
		_set_msg("Kayu di tanganmu sudah habis!", Color("e53935"))
		AudioManager.play_sfx("wrong")
	elif _cur >= MAX_PER_SEGMENT:
		_set_msg("Satu bagian muat paling banyak %d kayu." % MAX_PER_SEGMENT, Color("e53935"))
		AudioManager.play_sfx("wrong")
	else:
		_cur += 1
		AudioManager.play_sfx("drop")
		_set_msg("", UIKit.INK)
	_refresh()


func _less() -> void:
	if _finishing:
		return
	if _cur > 0:
		_cur -= 1
		AudioManager.play_sfx("tick")
	_set_msg("", UIKit.INK)
	_refresh()


func _place() -> void:
	var i := _active()
	if _finishing or i >= GameState.BRIDGE_SEGMENTS.size():
		return
	var a: int = GameState.BRIDGE_SEGMENTS[i][0]
	var b: int = GameState.BRIDGE_SEGMENTS[i][1]
	if _cur == a + b:
		GameState.place_bridge_segment()
		_cur = 0
		AudioManager.play_sfx("star")
		if GameState.bridge_segments >= GameState.BRIDGE_SEGMENTS.size():
			_set_msg("Hebat! Jembatan selesai!", Color("2e9e5b"))
			_finishing = true
			_refresh()
			await get_tree().create_timer(1.4).timeout
			visible = false
			_finishing = false
			completed.emit()
			return
		_set_msg("Pas! %d + %d = %d. Bagian berikutnya!" % [a, b, a + b], Color("2e9e5b"))
	elif _cur < a + b:
		AudioManager.play_sfx("wrong")
		_set_msg("Masih kurang. Hitung lagi: %d + %d = ?" % [a, b], Color("e53935"))
	else:
		AudioManager.play_sfx("wrong")
		_set_msg("Kebanyakan! Hitung lagi: %d + %d = ?" % [a, b], Color("e53935"))
	_refresh()


func _refresh() -> void:
	var n: int = GameState.BRIDGE_SEGMENTS.size()
	var i := _active()
	if i < n:
		_eq.text = "Bagian %d dari %d:  %d + %d = ?  kayu" % [i + 1, n, GameState.BRIDGE_SEGMENTS[i][0], GameState.BRIDGE_SEGMENTS[i][1]]
	else:
		_eq.text = "Jembatan sudah selesai!"
	_tray.text = "Kayu di tangan: %d" % (GameState.wood - _cur)
	_board.queue_redraw()


# ---------- Gambar ----------
func _draw_log(c: Control, r: Rect2) -> void:
	c.draw_rect(r, WOOD)
	c.draw_rect(r, WOOD_DARK, false, 3.0)
	c.draw_line(r.position + Vector2(4, r.size.y * 0.35), r.position + Vector2(r.size.x - 4, r.size.y * 0.35), WOOD_DARK, 2.0)
	c.draw_line(r.position + Vector2(4, r.size.y * 0.7), r.position + Vector2(r.size.x - 4, r.size.y * 0.7), WOOD_DARK, 2.0)


func _draw_planks(c: Control, r: Rect2) -> void:
	c.draw_rect(r, WOOD)
	c.draw_rect(r, WOOD_DARK, false, 3.0)
	for k in range(1, 4):
		var x := r.position.x + r.size.x * k / 4.0
		c.draw_line(Vector2(x, r.position.y + 2), Vector2(x, r.end.y - 2), WOOD_DARK, 2.0)


func _draw_board(c: Control) -> void:
	c.draw_style_box(UIKit.box(Color("fff8e7"), 40, UIKit.GOLD, 8), BOX)
	var n: int = GameState.BRIDGE_SEGMENTS.size()
	var done: int = GameState.bridge_segments
	var gap_w := SEG_W * n
	# air sungai di bawah jembatan
	c.draw_rect(Rect2(GAP_X, DECK_Y + 30.0, gap_w, 120.0), Color("4db8f0"))
	for k in 6:
		var wx := GAP_X + 40.0 + k * 120.0
		c.draw_line(Vector2(wx, DECK_Y + 70.0), Vector2(wx + 50.0, DECK_Y + 70.0), Color(1, 1, 1, 0.6), 4.0)
	# tebing kiri dan kanan
	for bx in [GAP_X - 130.0, GAP_X + gap_w]:
		c.draw_rect(Rect2(bx, DECK_Y, 130.0, 150.0), Color("8a6a43"))
		c.draw_rect(Rect2(bx, DECK_Y, 130.0, 24.0), Color("6bbf3b"))
	# bagian-bagian jembatan
	for i in n:
		var a: int = GameState.BRIDGE_SEGMENTS[i][0]
		var b: int = GameState.BRIDGE_SEGMENTS[i][1]
		var x := GAP_X + SEG_W * i
		var r := Rect2(x + 3.0, DECK_Y - 4.0, SEG_W - 6.0, 34.0)
		var eq := "%d + %d = ?" % [a, b]
		if i < done:
			_draw_planks(c, r)
			eq = "%d + %d = %d" % [a, b, a + b]
		elif i == done:
			c.draw_rect(r, Color(1, 0.85, 0.3, 0.3))
			c.draw_rect(r, Color("ffb703"), false, 4.0)
			for k in _cur:
				_draw_log(c, Rect2(r.position.x + 6.0 + k * 40.0, r.position.y + 2.0, 34.0, 30.0))
		else:
			c.draw_rect(r, Color(0, 0, 0, 0.08))
			c.draw_rect(r, Color(0.4, 0.3, 0.2, 0.45), false, 2.0)
		c.draw_string(UIKit.bold_font(), Vector2(x, DECK_Y - 16.0), eq, HORIZONTAL_ALIGNMENT_CENTER, SEG_W, 26, UIKit.INK)
	# kayu yang masih di tangan
	var avail := mini(GameState.wood - _cur, 15)
	for k in avail:
		_draw_log(c, Rect2(190.0 + k * 58.0, 528.0, 52.0, 24.0))
