extends Control
## Dialog cerita sederhana (INVESTAKIDZ - The Lost Kingdom).
## say(pembicara, [halaman...])  -> tampilkan beberapa halaman teks, sinyal `finished` di akhir.
## ask(pembicara, soal, [pilihan], indeks_benar, teks_benar) -> pertanyaan pilihan ganda, `finished` saat benar.
## Dipakai oleh story_hutan.gd. Tidak mengubah sistem kuis lama (QuizPanel).

signal finished

const OPT_COLORS := [Color("ff7043"), Color("29b6f6"), Color("ab47bc")]

var _name_lbl: Label
var _text_lbl: Label
var _next_btn: Button
var _opts_row: HBoxContainer
var _pages: Array = []
var _page := 0
var _ask_correct := -1
var _ask_ok := ""


func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.22, 0.55)
	add_child(dim)
	UIKit.fill(dim)
	var center := CenterContainer.new()
	add_child(center)
	UIKit.fill(center)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UIKit.box(Color("fff8e7"), 40, UIKit.GOLD, 8))
	center.add_child(pc)
	var m := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 26)
	pc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(900, 0)
	m.add_child(v)
	_name_lbl = UIKit.label("", 32, Color("e08e00"))
	v.add_child(_name_lbl)
	_text_lbl = UIKit.label("", 32, UIKit.INK)
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.custom_minimum_size = Vector2(0, 130)
	v.add_child(_text_lbl)
	_opts_row = HBoxContainer.new()
	_opts_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_opts_row.add_theme_constant_override("separation", 28)
	v.add_child(_opts_row)
	_next_btn = UIKit.button("Lanjut", Color("3ddc84"), Vector2(220, 70), 34)
	_next_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_next_btn.pressed.connect(_on_next)
	v.add_child(_next_btn)


func say(speaker: String, pages: Array) -> void:
	_ask_correct = -1
	_pages = pages
	_page = 0
	_name_lbl.text = speaker
	_clear_opts()
	visible = true
	AudioManager.play_sfx("open")
	_show_page()


func ask(speaker: String, question: String, options: Array, correct: int, ok_text: String) -> void:
	_pages = []
	_page = 0
	_name_lbl.text = speaker
	_text_lbl.text = question
	_ask_correct = correct
	_ask_ok = ok_text
	_clear_opts()
	_next_btn.visible = false
	for i in options.size():
		var b := UIKit.button(str(options[i]), OPT_COLORS[i % OPT_COLORS.size()], Vector2(200, 80), 40)
		b.pressed.connect(_on_option.bind(i))
		_opts_row.add_child(b)
	visible = true
	AudioManager.play_sfx("open")


func _show_page() -> void:
	_text_lbl.text = str(_pages[_page])
	_next_btn.visible = true
	_next_btn.text = "Lanjut" if _page < _pages.size() - 1 else "Oke!"


func _on_next() -> void:
	AudioManager.play_sfx("click")
	if _page < _pages.size() - 1:
		_page += 1
		_show_page()
	else:
		visible = false
		finished.emit()


func _on_option(i: int) -> void:
	if _ask_correct < 0:
		return
	if i == _ask_correct:
		AudioManager.play_sfx("correct")
		_ask_correct = -1
		_clear_opts()
		_pages = [_ask_ok]
		_page = 0
		_show_page()
	else:
		AudioManager.play_sfx("wrong")
		_text_lbl.text = "Ups, belum tepat. Coba hitung lagi ya!"


func _clear_opts() -> void:
	for ch in _opts_row.get_children():
		_opts_row.remove_child(ch)
		ch.queue_free()
