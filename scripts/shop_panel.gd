extends Control
## Toko Koin: beli dan pakai karakter baru serta aksesoris dengan koin yang dikumpulkan.
## Data barang ada di character_art.gd (ITEMS); kepemilikan & pilihan disimpan di GameState.

const CharArt := preload("res://scripts/character_art.gd")

signal changed   # koin/pilihan berubah -> HUD perlu diperbarui

var _tab := "skin"
var _list: VBoxContainer
var _coin_lbl: Label
var _name_lbl: Label
var _msg: Label
var _preview: Control
var _tab_skin: Button
var _tab_acc: Button
var _t := 0.0


func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.22, 0.65)
	add_child(dim)
	UIKit.fill(dim)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UIKit.box(Color("fff8e7"), 40, UIKit.GOLD, 8))
	pc.position = Vector2(80, 34)
	pc.custom_minimum_size = Vector2(1120, 640)
	add_child(pc)
	var m := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	pc.add_child(m)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	m.add_child(hb)

	# --- kiri: pratinjau karakter ---
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 10)
	hb.add_child(left)
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(300, 390)
	_preview.draw.connect(_draw_preview)
	left.add_child(_preview)
	_name_lbl = UIKit.label("", 30, UIKit.INK)
	left.add_child(_name_lbl)
	_coin_lbl = UIKit.label("", 34, Color("e08e00"))
	left.add_child(_coin_lbl)
	var close := UIKit.button("Tutup", Color("90a4ae"), Vector2(300, 70), 32)
	close.pressed.connect(_close)
	left.add_child(close)

	# --- kanan: daftar barang ---
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	hb.add_child(right)
	right.add_child(UIKit.label("Toko Koin", 44, Color("e08e00")))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	right.add_child(tabs)
	_tab_skin = UIKit.button("Karakter", Color("ff7043"), Vector2(210, 58), 30)
	_tab_skin.pressed.connect(_set_tab.bind("skin"))
	tabs.add_child(_tab_skin)
	_tab_acc = UIKit.button("Aksesoris", Color("3aa6ff"), Vector2(210, 58), 30)
	_tab_acc.pressed.connect(_set_tab.bind("acc"))
	tabs.add_child(_tab_acc)
	_msg = UIKit.label("", 26, UIKit.INK)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right.add_child(_msg)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(720, 400)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)


func _process(delta: float) -> void:
	_t += delta
	if visible and _preview != null:
		_preview.queue_redraw()


func open() -> void:
	_msg.text = "Belanjakan koinmu di sini!"
	visible = true
	AudioManager.play_sfx("open")
	_set_tab("skin")


func _close() -> void:
	visible = false
	AudioManager.play_sfx("close")


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _set_tab(tab: String) -> void:
	_tab = tab
	_tab_skin.modulate = Color.WHITE if tab == "skin" else Color(1, 1, 1, 0.6)
	_tab_acc.modulate = Color.WHITE if tab == "acc" else Color(1, 1, 1, 0.6)
	_rebuild()


func _rebuild() -> void:
	for ch in _list.get_children():
		_list.remove_child(ch)
		ch.queue_free()
	_coin_lbl.text = "Koin: %d" % GameState.coins
	var sk: Dictionary = CharArt.SKINS.get(GameState.shop_skin, CharArt.SKINS["boy"])
	_name_lbl.text = str(sk["name"])
	for it in CharArt.ITEMS:
		var is_skin := str(it["kind"]) == "skin"
		if (_tab == "skin") == is_skin:
			_list.add_child(_make_row(it))


func _make_row(it: Dictionary) -> Control:
	var id := str(it["id"])
	var price: int = it["price"]
	var is_skin := str(it["kind"]) == "skin"
	var owned := GameState.owns_item(id)
	var is_active := false
	var label := ""
	var col := Color("3ddc84")
	if is_skin:
		is_active = GameState.shop_skin == str(it["skin"])
	else:
		is_active = str(GameState.shop_equipped.get(str(it["slot"]), "")) == id
	if not owned:
		label = "Beli %d" % price
		col = Color("ffb703") if GameState.coins >= price else Color("b0b3c7")
	elif is_skin:
		label = "Dipakai" if is_active else "Pakai"
		col = Color("90a4ae") if is_active else Color("3ddc84")
	else:
		label = "Lepas" if is_active else "Pakai"
		col = Color("ff7043") if is_active else Color("3ddc84")
	var pc := PanelContainer.new()
	var sb := UIKit.box(Color("fff3d6"), 24, Color("f0d9a8"), 3)
	sb.set_content_margin_all(10.0)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(690, 112)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	pc.add_child(h)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(110, 100)
	ic.draw.connect(_draw_icon.bind(ic, id))
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var nl := UIKit.label(str(it["name"]), 30, UIKit.INK)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(nl)
	var dl := UIKit.label(str(it["desc"]), 22, Color("6d4c41"))
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(dl)
	var btn := UIKit.button(label, col, Vector2(190, 70), 30)
	btn.disabled = owned and is_skin and is_active
	btn.pressed.connect(_on_action.bind(id))
	h.add_child(btn)
	return pc


func _on_action(id: String) -> void:
	var it := CharArt.find_item(id)
	if it.is_empty():
		return
	var price: int = it["price"]
	var is_skin := str(it["kind"]) == "skin"
	if not GameState.owns_item(id):
		if GameState.coins < price:
			AudioManager.play_sfx("wrong")
			_msg.text = "Koinmu belum cukup. Kumpulkan %d koin lagi!" % (price - GameState.coins)
			return
		GameState.buy_item(id, price)
		AudioManager.play_sfx("star")
		_msg.text = "Berhasil membeli %s!" % str(it["name"])
		_apply(it, true)
	else:
		AudioManager.play_sfx("click")
		_apply(it, false)
	changed.emit()
	_rebuild()


## Pakai barang. Untuk aksesoris yang sedang dipakai dan diklik lagi -> dilepas (kecuali baru dibeli).
func _apply(it: Dictionary, just_bought: bool) -> void:
	if str(it["kind"]) == "skin":
		GameState.set_skin(str(it["skin"]))
		return
	var slot := str(it["slot"])
	var id := str(it["id"])
	if not just_bought and str(GameState.shop_equipped.get(slot, "")) == id:
		GameState.equip_item(slot, "")
	else:
		GameState.equip_item(slot, id)


func _draw_icon(c: Control, id: String) -> void:
	c.draw_style_box(UIKit.box(Color("e9f6ff"), 18, Color("c5e3f5"), 3), Rect2(Vector2.ZERO, c.size))
	CharArt.draw_icon(c, id, c.size * 0.5, 88.0, 0.0)


func _draw_preview() -> void:
	var sz := _preview.size
	_preview.draw_style_box(UIKit.box(Color("dff3ff"), 28, Color("9bd3f0"), 4), Rect2(Vector2.ZERO, sz))
	var base := Vector2(sz.x * 0.5, sz.y - 36.0)
	_preview.draw_set_transform(base, 0.0, Vector2(1.0, 0.25))
	_preview.draw_circle(Vector2.ZERO, 95.0, Color(0, 0, 0, 0.12))
	_preview.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	CharArt.draw_preview(_preview, GameState.shop_skin, GameState.shop_equipped, base, 300.0, _t)
