extends Control
## Panel misi sampingan: dialog NPC (Terima Misi / Nanti) -> 3 soal -> popup Misi Berhasil.
## Satu panel dipakai semua wilayah; isi misi diambil dari SQDB.
## Latar permainan tetap terlihat (peredup tipis). Progres soal disimpan di GameState setiap jawaban benar.

const SQDB := preload("res://scripts/side_quest_db.gd")

signal completed(quest_id: String)  # hadiah baru saja diberikan (hanya sekali per misi)
signal closed                       # panel ditutup (apa pun alasannya)

const COL_CARD := Color("fff6dc")
const COL_BLUE := Color("3aa6ff")
const COL_GOLD := Color("f2b134")
const COL_WOOD := Color("a8672f")
const COL_WOOD_DARK := Color("6b3f1a")
const COL_TEXT := Color("5a3a1a")
const OPTION_COLORS := [Color("ff7043"), Color("29b6f6"), Color("ab47bc")]
const PRAISE := ["Benar sekali!", "Hebat!", "Pintar sekali!", "Keren!", "Tepat sekali!"]
const TRY_AGAIN := ["Ups, coba lagi ya!", "Belum tepat. Ayo coba lagi!", "Hampir benar! Coba lagi ya!"]

var quest: Dictionary = {}
var _view := 0            # naik setiap tampilan berganti / panel ditutup, agar timer lama diabaikan
var _dim: ColorRect
var _holder: CenterContainer
var _card: Control = null
var _question: Dictionary = {}
var _round := 0
var _misses := 0
var _locked := false      # jawaban benar sudah dipilih (cegah klik ganda)
var _claiming := false    # hadiah sedang / sudah diklaim pada pembukaan panel ini
var _ok_pressed := false
var _feedback: Label
var _amount_label: Label = null
var _items: ItemsDisplay


func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.08, 0.22, 0.38)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	UIKit.fill(_dim)
	_holder = CenterContainer.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	UIKit.fill(_holder)


# ================= Membuka / menutup =================
func open(q: Dictionary) -> void:
	quest = q
	_claiming = false
	_ok_pressed = false
	var st := GameState.side_state(str(q["id"]))
	if st == GameState.SQ_DONE:
		_show_done()
	elif st == GameState.SQ_ACTIVE:
		_show_offer(true)
	else:
		_show_offer(false)
	visible = true
	AudioManager.play_sfx("open")


func close() -> void:
	if not visible:
		return
	_view += 1
	AudioManager.stop_speech()
	AudioManager.play_sfx("close")
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# ================= Helper tampilan =================
func _qid() -> String:
	return str(quest["id"])


func _total() -> int:
	return (quest["questions"] as Array).size()


func _reward() -> int:
	return int(quest.get("reward", SQDB.REWARD))


func _item_color() -> Color:
	for r in GameState.regions:
		if str(r["id"]) == str(quest["region"]):
			return r["item_color"]
	return Color("ff4d4d")


func _tex_rect(n: String, px: float) -> TextureRect:
	var tr := TextureRect.new()
	var t := SQDB.tex(n)
	tr.texture = t
	var aspect := 1.0
	if t != null:
		aspect = float(t.get_width()) / float(t.get_height())
	tr.custom_minimum_size = Vector2(px * aspect, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _wrap_label(text: String, fs: int, color: Color, min_w: float) -> Label:
	var l := ModalPopup.lbl(text, fs, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(min_w, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _new_card(width: float, border: Color) -> Dictionary:
	var pc := PanelContainer.new()
	var sb := UIKit.box(COL_CARD, 40, border, 8)
	sb.shadow_color = Color(0.02, 0.06, 0.2, 0.35)
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(0, 10)
	pc.add_theme_stylebox_override("panel", sb)
	var m := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 22)
	pc.add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(width, 0)
	m.add_child(vb)
	return {"card": pc, "body": vb}


## Tampilkan kartu baru dengan animasi muncul sederhana.
func _swap(card: Control) -> void:
	_view += 1
	for ch in _holder.get_children():
		_holder.remove_child(ch)
		ch.queue_free()
	_card = card
	_holder.add_child(card)
	card.modulate.a = 0.0
	card.scale = Vector2(0.8, 0.8)
	var v := _view
	await get_tree().process_frame
	if v != _view or not is_instance_valid(card):
		return
	card.pivot_offset = card.size / 2.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.18)


## Baris judul: papan nama kayu di tengah + tombol X merah di kanan.
func _header(title: String, closable: bool) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var left := Control.new()
	left.custom_minimum_size = Vector2(52, 52)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(left)
	var mid := CenterContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mid)
	var tab := PanelContainer.new()
	var tsb := UIKit.box(COL_WOOD, 24, COL_WOOD_DARK, 4)
	tsb.content_margin_left = 34
	tsb.content_margin_right = 34
	tsb.content_margin_top = 6
	tsb.content_margin_bottom = 6
	tab.add_theme_stylebox_override("panel", tsb)
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := ModalPopup.lbl(title, 32, Color("fff0c2"))
	tl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	tl.add_theme_constant_override("shadow_offset_y", 3)
	tab.add_child(tl)
	mid.add_child(tab)
	var x := Button.new()
	x.custom_minimum_size = Vector2(52, 52)
	x.focus_mode = Control.FOCUS_NONE
	x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x.add_theme_stylebox_override("normal", UIKit.box(Color("e53935"), 26, Color.WHITE, 3))
	x.add_theme_stylebox_override("hover", UIKit.box(Color("ff5a55"), 26, Color.WHITE, 3))
	x.add_theme_stylebox_override("pressed", UIKit.box(Color("c62828"), 26, Color.WHITE, 3))
	x.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.add_child(g)
	UIKit.fill(g)
	g.draw.connect(func() -> void:
		var c := g.size / 2.0
		var r := minf(g.size.x, g.size.y) * 0.22
		g.draw_line(c + Vector2(-r, -r), c + Vector2(r, r), Color.WHITE, 5.0, true)
		g.draw_line(c + Vector2(r, -r), c + Vector2(-r, r), Color.WHITE, 5.0, true))
	x.mouse_entered.connect(func() -> void: AudioManager.play_sfx("hover"))
	x.pressed.connect(close)
	x.visible = closable
	hb.add_child(x)
	return hb


## Satu titik progres: 0 = belum, 1 = sedang, 2 = selesai.
func _dot(st: int, num: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(46, 46)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var ctr := c.size / 2.0
		if st == 2:
			c.draw_circle(ctr, 22.0, Color("2e9e4f"))
			c.draw_circle(ctr, 18.0, Color("5fd36f"))
			c.draw_polyline(PackedVector2Array([ctr + Vector2(-9, 1), ctr + Vector2(-3, 8), ctr + Vector2(10, -8)]), Color.WHITE, 5.0, true)
		elif st == 1:
			c.draw_circle(ctr, 22.0, Color("e08e00"))
			c.draw_circle(ctr, 18.0, Color("ffc928"))
			c.draw_string(ModalPopup.ui_font(), Vector2(0, ctr.y + 9.0), str(num), HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 26, Color("5a3a1a"))
		else:
			c.draw_circle(ctr, 22.0, Color("8d96ad"))
			c.draw_circle(ctr, 18.0, Color("c9cfdc"))
			c.draw_string(ModalPopup.ui_font(), Vector2(0, ctr.y + 9.0), str(num), HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 26, Color("6b7388")))
	return c


## Baris progres "● — ● — ○   2 / 3".
func _progress_row(done_n: int, total: int) -> Control:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 0)
	for i in total:
		var st := 2 if i < done_n else (1 if i == done_n else 0)
		hb.add_child(_dot(st, i + 1))
		if i < total - 1:
			var bar := ColorRect.new()
			bar.custom_minimum_size = Vector2(40, 8)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.color = Color("5fd36f") if i < done_n else Color("c9cfdc")
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(bar)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(16, 0)
	hb.add_child(gap)
	hb.add_child(ModalPopup.lbl("%d / %d" % [mini(done_n, total), total], 28, COL_TEXT))
	return hb


# ================= Tampilan 1: tawaran misi =================
func _show_offer(active: bool) -> void:
	var total := _total()
	var c := _new_card(780.0, COL_BLUE)
	var card: PanelContainer = c["card"]
	var body: VBoxContainer = c["body"]
	body.add_child(_header(str(quest["npc_name"]), true))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	body.add_child(row)
	var por := _tex_rect(str(quest["portrait"]), 170.0)
	por.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(por)
	var dlg_text := str(quest["dialog"])
	if active:
		var left := total - GameState.side_round(_qid())
		dlg_text = "Kamu sudah menerima misiku. Tinggal %d soal lagi. Ayo lanjutkan!" % left
	row.add_child(_wrap_label(dlg_text, 28, COL_TEXT, 500.0))

	# Kotak misi
	var mb := ModalPopup.card_panel(Color("ffe9a8"), 22, 16, 10)
	body.add_child(mb)
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 14)
	mb.add_child(mh)
	mh.add_child(_tex_rect("scroll", 64.0))
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 0)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(mv)
	mv.add_child(ModalPopup.lbl("Misi:", 26, Color("a8672f")))
	mv.add_child(_wrap_label(str(quest["mission"]), 26, COL_TEXT, 560.0))

	if active:
		body.add_child(_progress_row(GameState.side_round(_qid()), total))
	else:
		var rr := HBoxContainer.new()
		rr.alignment = BoxContainer.ALIGNMENT_CENTER
		rr.add_theme_constant_override("separation", 10)
		rr.add_child(_tex_rect("coin", 40.0))
		rr.add_child(ModalPopup.lbl("Hadiah: %d koin" % _reward(), 26, COL_TEXT))
		body.add_child(rr)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 24)
	body.add_child(btns)
	var yes := UIKit.button("Lanjutkan" if active else "Terima Misi", Color("3ddc84"), Vector2(300, 80), 34)
	yes.pressed.connect(_on_accept)
	btns.add_child(yes)
	var later := UIKit.button("Nanti", Color("7b8fb3"), Vector2(200, 80), 34)
	later.pressed.connect(close)
	btns.add_child(later)

	_swap(card)
	AudioManager.speak(dlg_text, false)


func _on_accept() -> void:
	AudioManager.play_sfx("click")
	if GameState.side_state(_qid()) == GameState.SQ_NEW:
		GameState.accept_side_quest(_qid())
	_show_quiz()


# ================= Tampilan 2: soal =================
func _show_quiz() -> void:
	var total := _total()
	_round = GameState.side_round(_qid())
	if _round >= total:
		# semua soal sudah benar (misalnya panel ditutup tepat sebelum hadiah) -> langsung selesaikan
		_finish_quest()
		return
	_misses = 0
	_locked = false
	_question = SQDB.make_question(quest, _round, 1 + GameState.level_bonus(str(quest["op"])))
	var c := _new_card(880.0, COL_BLUE)
	var card: PanelContainer = c["card"]
	var body: VBoxContainer = c["body"]
	body.add_theme_constant_override("separation", 8)
	body.add_child(_header("%s - Misi" % str(quest["npc_name"]), true))
	body.add_child(_progress_row(_round, total))
	var story := _wrap_label(str(_question["story"]), 26, COL_TEXT, 780.0)
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.custom_minimum_size = Vector2(780, 64)
	body.add_child(story)
	var ql := ModalPopup.lbl(str(_question["text"]), 64, COL_TEXT)
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(ql)
	_items = ItemsDisplay.new()
	_items.item_color = _item_color()
	body.add_child(_items)
	_items.setup(str(_question["display"]), int(_question["a"]), int(_question["b"]))
	var opts_box := HBoxContainer.new()
	opts_box.alignment = BoxContainer.ALIGNMENT_CENTER
	opts_box.add_theme_constant_override("separation", 28)
	body.add_child(opts_box)
	var opts: Array = _question["options"]
	var labels: Array = _question.get("labels", [])
	for i in opts.size():
		var txt := str(labels[i]) if i < labels.size() else str(opts[i])
		var fs := 56 if txt.length() <= 3 else 38
		var btn := UIKit.button(txt, OPTION_COLORS[i % OPTION_COLORS.size()], Vector2(190, 90), fs)
		btn.pressed.connect(_on_pick.bind(btn, int(opts[i])))
		opts_box.add_child(btn)
	_feedback = _wrap_label("Pilih jawaban yang benar ya!", 26, COL_TEXT, 780.0)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.custom_minimum_size = Vector2(780, 40)
	body.add_child(_feedback)
	_swap(card)
	AudioManager.speak(str(_question["story"]), false)


func _on_pick(btn: Button, value: int) -> void:
	if _locked:
		return
	var v := _view
	if value == int(_question["answer"]):
		_locked = true
		UIKit.style_button(btn, Color("43a047"))
		AudioManager.play_sfx("correct")
		var total := _total()
		_round += 1
		GameState.set_side_round(_qid(), _round)  # simpan progres
		_feedback.add_theme_color_override("font_color", Color("2e7d32"))
		var extra := 0.0
		var msg := "Benar! Lanjut..."
		if _misses > 0:
			extra = 1.8
			msg = "Benar! " + QuizGenerator.explain(_question)
		if _round < total:
			_feedback.text = msg
			AudioManager.speak(str(PRAISE.pick_random()), false)
			await get_tree().create_timer(1.3 + extra).timeout
			if v != _view or not visible:
				return
			_show_quiz()
		else:
			_feedback.text = "Hebat! Semua soal selesai!" if _misses == 0 else msg
			await get_tree().create_timer(1.1 + extra).timeout
			if v != _view or not visible:
				return
			_finish_quest()
	else:
		_misses += 1
		AudioManager.play_sfx("wrong")
		btn.disabled = true
		# Salah pertama: petunjuk cara berpikir. Salah kedua: pembahasan.
		var tip := QuizGenerator.hint(_question) if _misses == 1 else QuizGenerator.explain(_question)
		AudioManager.speak(str(TRY_AGAIN.pick_random()) + " " + tip, false)
		_feedback.text = tip
		_feedback.add_theme_color_override("font_color", Color("e65100"))
		if _card != null:
			var tw := create_tween()
			tw.tween_property(_card, "rotation_degrees", 2.0, 0.06)
			tw.tween_property(_card, "rotation_degrees", -2.0, 0.08)
			tw.tween_property(_card, "rotation_degrees", 0.0, 0.06)


# ================= Tampilan 3: misi berhasil =================
## Hadiah hanya diberikan oleh GameState.complete_side_quest() sekali; _claiming mencegah panggilan ganda.
func _finish_quest() -> void:
	if _claiming:
		return
	_claiming = true
	var granted := GameState.complete_side_quest(_qid(), _reward())
	_show_success(granted)
	if granted:
		completed.emit(_qid())


func _show_success(granted: bool) -> void:
	var c := _new_card(660.0, COL_GOLD)
	var card: PanelContainer = c["card"]
	var body: VBoxContainer = c["body"]
	# Pita merah
	var rib := PanelContainer.new()
	var rsb := UIKit.box(Color("e53935"), 20, Color("a51d1d"), 4)
	rsb.content_margin_top = 6
	rsb.content_margin_bottom = 6
	rib.add_theme_stylebox_override("panel", rsb)
	var rl := ModalPopup.lbl("Misi Berhasil!", 46, Color.WHITE)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	rl.add_theme_constant_override("shadow_offset_y", 3)
	rib.add_child(rl)
	body.add_child(rib)
	# Ucapan selamat dari NPC
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var por := _tex_rect(str(quest["portrait"]), 130.0)
	por.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(por)
	row.add_child(_wrap_label(str(quest["thanks"]), 26, COL_TEXT, 440.0))
	var amount: Label = null
	if granted:
		var cap := ModalPopup.lbl("Kamu mendapatkan:", 28, COL_TEXT)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(cap)
		var rr := HBoxContainer.new()
		rr.alignment = BoxContainer.ALIGNMENT_CENTER
		rr.add_theme_constant_override("separation", 12)
		rr.add_child(_tex_rect("coin", 72.0))
		amount = ModalPopup.lbl("+0", 60, COL_TEXT)
		rr.add_child(amount)
		body.add_child(rr)
	else:
		var cap2 := ModalPopup.lbl("Hadiah misi ini sudah kamu terima.", 26, COL_TEXT)
		cap2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(cap2)
	var ok := UIKit.button("OK", Color("3ddc84"), Vector2(240, 80), 40)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(_on_ok)
	body.add_child(ok)
	_swap(card)
	AudioManager.speak(str(quest["thanks"]), false)
	if granted:
		AudioManager.play_sfx("win")
		_coin_burst()
		_amount_label = amount
		if amount != null:
			var tw := create_tween()
			tw.tween_method(_set_amount, 0.0, float(_reward()), 0.8).set_delay(0.3)
			tw.tween_callback(_play_coin_sfx)


func _set_amount(val: float) -> void:
	if is_instance_valid(_amount_label):
		_amount_label.text = "+%d" % int(round(val))


func _play_coin_sfx() -> void:
	AudioManager.play_sfx("coin")


func _on_ok() -> void:
	if _ok_pressed:
		return
	_ok_pressed = true
	AudioManager.play_sfx("click")
	close()


## Koin beterbangan dari tengah layar.
func _coin_burst() -> void:
	var ctr := size / 2.0
	var t := SQDB.tex("coin")
	if t == null:
		return
	for i in 10:
		var s := 52.0
		var cn := TextureRect.new()
		cn.texture = t
		cn.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cn.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cn.size = Vector2(s, s)
		cn.pivot_offset = Vector2(s, s) / 2.0
		cn.position = ctr - Vector2(s, s) / 2.0
		cn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cn)
		var ang := TAU * float(i) / 10.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(cn, "position", cn.position + Vector2(cos(ang), sin(ang)) * 340.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(cn, "rotation", 3.0, 0.9)
		tw.tween_property(cn, "modulate:a", 0.0, 0.5).set_delay(0.7)
		tw.chain().tween_callback(cn.queue_free)


# ================= Tampilan 4: misi sudah selesai =================
func _show_done() -> void:
	var c := _new_card(640.0, COL_BLUE)
	var card: PanelContainer = c["card"]
	var body: VBoxContainer = c["body"]
	body.add_child(_header(str(quest["npc_name"]), true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var por := _tex_rect(str(quest["portrait"]), 140.0)
	por.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(por)
	row.add_child(_wrap_label(str(quest["done_text"]), 28, COL_TEXT, 420.0))
	var pill := _tex_rect("pill_done", 56.0)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(pill)
	var ok := UIKit.button("OK", Color("3ddc84"), Vector2(240, 80), 40)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(_on_ok)
	body.add_child(ok)
	_swap(card)
	AudioManager.speak(str(quest["done_text"]), false)
