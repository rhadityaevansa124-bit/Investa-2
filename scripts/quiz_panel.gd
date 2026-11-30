class_name QuizPanel
extends Control
## Panel kuis yang dipakai ulang di semua wilayah.

const PRAISE := ["Benar sekali!", "Hebat!", "Pintar sekali!", "Keren!", "Tepat sekali!"]
const TRY_AGAIN := ["Ups, coba lagi ya!", "Belum tepat. Ayo coba lagi!", "Hampir benar! Coba lagi ya!"]

signal solved
signal closed

var _question: Dictionary = {}
var _locked := false
var _region_idx := 0
var _npc_idx := 0
var _round := 0
var _misses := 0
var _struggled := false   # soal sebelumnya butuh beberapa kali coba -> soal berikutnya dibuat lebih mudah
const ROUND_KINDS := ["count", "op", "missing", "truefalse", "pattern", "compare", "word"]
var _used_kinds: Array = []   # jenis soal yang sudah keluar pada tantangan ini (agar tidak berulang)
var _panel: PanelContainer
var _title: Label
var _story: Label
var _question_label: Label
var _items: ItemsDisplay
var _options: HBoxContainer
var _feedback: Label
var _option_colors := [Color("ff7043"), Color("29b6f6"), Color("ab47bc")]


func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.22, 0.7)
	add_child(dim)
	UIKit.fill(dim)
	var center := CenterContainer.new()
	add_child(center)
	UIKit.fill(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIKit.box(Color("fff8e7"), 44, Color("ffb703"), 8))
	center.add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(880, 0)
	margin.add_child(box)
	_title = UIKit.label("", 30, Color("e08e00"))
	box.add_child(_title)
	_story = UIKit.label("", 28, UIKit.INK)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.custom_minimum_size = Vector2(0, 76)
	box.add_child(_story)
	_question_label = UIKit.label("", 84, UIKit.INK)
	box.add_child(_question_label)
	_items = ItemsDisplay.new()
	box.add_child(_items)
	_options = HBoxContainer.new()
	_options.alignment = BoxContainer.ALIGNMENT_CENTER
	_options.add_theme_constant_override("separation", 28)
	box.add_child(_options)
	_feedback = UIKit.label("", 32, UIKit.INK)
	box.add_child(_feedback)
	var close := UIKit.button("Tutup", Color("90a4ae"), Vector2(180, 56), 28)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close)
	box.add_child(close)


func open(region_idx: int, npc_idx: int) -> void:
	_region_idx = region_idx
	_npc_idx = npc_idx
	_round = 0
	_struggled = false
	_used_kinds = []
	_show_question()
	_panel.modulate.a = 0.0
	visible = true
	AudioManager.play_sfx("open")
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.7, 0.7)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.2)


## Pilih jenis soal berikutnya. Teman pertama selalu mulai dengan hitung benda (pemanasan);
## setelah itu jenis dipilih acak tanpa mengulang dalam satu tantangan.
func _pick_kind() -> String:
	if _round == 0 and _npc_idx == 0:
		return "count"
	var pool: Array = []
	for k in ROUND_KINDS:
		if _used_kinds.has(k):
			continue
		if k == "count" and _npc_idx > 1:
			continue   # menghitung benda terlalu mudah untuk teman-teman berikutnya
		pool.append(k)
	if pool.is_empty():
		pool = ["op", "word", "missing"]
	return str(pool.pick_random())


func _show_question() -> void:
	var r: Dictionary = GameState.regions[_region_idx]
	var kind := _pick_kind()
	_used_kinds.append(kind)
	# Level dasar = nomor teman; naik/turun mengikuti kemampuan anak pada operasi ini.
	var lvl := _npc_idx + GameState.level_bonus(str(r["op"]))
	if _struggled:
		lvl -= 1
	lvl = clampi(lvl, 0, 4)
	_question = QuizGenerator.make(r["op"], r["item"], lvl, kind)
	_locked = false
	_misses = 0
	_title.text = "%s - Tantangan %d  (Soal %d/%d)" % [r["name"], _npc_idx + 1, _round + 1, GameState.QUIZ_ROUNDS]
	_story.text = _question["story"]
	_question_label.text = _question["text"]
	_items.item_color = r["item_color"]
	_items.setup(_question["display"], _question["a"], _question["b"])
	for ch in _options.get_children():
		_options.remove_child(ch)
		ch.queue_free()
	var opts: Array = _question["options"]
	var labels: Array = _question.get("labels", [])   # soal Benar/Salah & Bandingkan memakai teks, bukan angka
	for i in opts.size():
		var txt := str(labels[i]) if i < labels.size() else str(opts[i])
		var fs := 60 if txt.length() <= 3 else 40
		var btn := UIKit.button(txt, _option_colors[i % _option_colors.size()], Vector2(210, 96), fs)
		btn.pressed.connect(_on_pick.bind(btn, int(opts[i])))
		_options.add_child(btn)
	_feedback.text = "Pilih jawaban yang benar ya!"
	_feedback.add_theme_font_size_override("font_size", 32)
	# Suara pemandu: ajakan + bacakan soalnya
	var intro := "Ayo selesaikan soal ini! " if _round == 0 else "Soal berikutnya! "
	AudioManager.speak(intro + String(_question["story"]), false)
	_feedback.add_theme_color_override("font_color", UIKit.INK)


func _on_pick(btn: Button, value: int) -> void:
	if _locked:
		return
	if value == int(_question["answer"]):
		_locked = true
		GameState.record_answer(true)
		GameState.record_attempt(str(GameState.regions[_region_idx]["op"]), _misses == 0)
		_struggled = _misses > 0
		var explain_pause := 0.0
		GameState.add_coins(2 if _misses == 0 else 1)
		AudioManager.play_sfx("correct" if _round < GameState.QUIZ_ROUNDS - 1 else "win")
		if _round < GameState.QUIZ_ROUNDS - 1:
			AudioManager.speak(PRAISE.pick_random())
		else:
			AudioManager.speak("Hebat! Kamu mendapat satu bintang!")
		UIKit.style_button(btn, Color("43a047"))
		_feedback.add_theme_color_override("font_color", Color("2e7d32"))
		if _misses > 0:
			# Tadi sempat salah: tampilkan pembahasannya supaya anak paham, bukan sekadar menebak.
			explain_pause = 2.2
			_feedback.add_theme_font_size_override("font_size", 28)
		if _round < GameState.QUIZ_ROUNDS - 1:
			_feedback.text = "Benar! Lanjut..." if _misses == 0 else "Benar! " + QuizGenerator.explain(_question)
			await get_tree().create_timer(1.6 + explain_pause).timeout
			if not visible:
				return
			_round += 1
			_show_question()
		else:
			_feedback.text = "Hebat! Kamu mendapat 1 bintang!" if _misses == 0 else QuizGenerator.explain(_question)
			_star_burst()
			await get_tree().create_timer(1.5 + explain_pause).timeout
			visible = false
			solved.emit()
	else:
		_misses += 1
		GameState.record_answer(false)
		AudioManager.play_sfx("wrong")
		btn.disabled = true
		# Salah pertama: petunjuk cara berpikir. Salah kedua: pembahasan lengkap.
		var tip := QuizGenerator.hint(_question) if _misses == 1 else QuizGenerator.explain(_question)
		AudioManager.speak(String(TRY_AGAIN.pick_random()) + " " + tip)
		_feedback.add_theme_font_size_override("font_size", 28)
		_feedback.text = tip
		_feedback.add_theme_color_override("font_color", Color("e65100"))
		var tw := create_tween()
		tw.tween_property(_panel, "rotation_degrees", 2.5, 0.06)
		tw.tween_property(_panel, "rotation_degrees", -2.5, 0.08)
		tw.tween_property(_panel, "rotation_degrees", 0.0, 0.06)


func _star_burst() -> void:
	var c := size / 2.0
	for i in 9:
		var sz := 150.0 if i == 0 else 56.0
		var st := Icon.new()
		st.kind = "star"
		st.size = Vector2(sz, sz)
		st.pivot_offset = Vector2(sz, sz) / 2.0
		st.position = c - Vector2(sz, sz) / 2.0
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(st)
		var tw := create_tween().set_parallel(true)
		if i == 0:
			st.scale = Vector2.ZERO
			tw.tween_property(st, "scale", Vector2(1.4, 1.4), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			var ang := TAU * float(i - 1) / 8.0
			tw.tween_property(st, "position", st.position + Vector2(cos(ang), sin(ang)) * 330.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(st, "rotation", 3.0, 0.9)
		tw.tween_property(st, "modulate:a", 0.0, 0.5).set_delay(0.9)
		tw.chain().tween_callback(st.queue_free)


func _close() -> void:
	AudioManager.stop_speech()
	AudioManager.play_sfx("close")
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
