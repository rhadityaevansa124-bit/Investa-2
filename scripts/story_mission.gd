extends Node2D
## Kerangka MISI CERITA untuk wilayah selain Hutan (Desa, Pulau, Kastil). Tiap wilayah punya jenis misi sendiri:
##   Desa   -> mencari anak ayam yang kabur (pengurangan)      : story_desa.gd
##   Pulau  -> berburu harta karun, gali & buka peti (perkalian): story_pulau.gd
##   Kastil -> membagi roti sama rata untuk penjaga (pembagian) : story_kastil.gd
## Dipasang region.gd sebagai anak Region (koordinat sama dengan dunia), antarmukanya sama dengan story_hutan.gd:
##   attach(), busy(), action(px), interact(px), is_done(), pending_hint().
## Progres disimpan di GameState.mission(id_wilayah) (ikut tersimpan di file save).

const DialogScript := preload("res://scripts/story_dialog.gd")

const GROUND_Y := 560.0
const WORLD_END := 6340.0   # = WORLD_W (region.gd) - 60

var _player: Player = null
var _toast: Callable
var _refresh: Callable
var _terrain: Callable
var dialog = null  # story_dialog.gd
var _hud: Label = null
var _t := 0.0
var _hint_cd := 0.0
var _pops: Array = []   # efek lingkaran kecil saat menemukan sesuatu


# ---------- Diisi oleh subclass ----------
func _rid() -> String:
	return ""

func _ridx() -> int:
	return 0

func _block_x() -> float:   # posisi penghalang (x); < 0 = tanpa penghalang
	return -1.0

func _block_hint() -> String:
	return ""

func _spots() -> Array:     # [{x, range, button, prompt, call}]
	return []

func _hud_text() -> String:
	return ""

func _intro_title() -> String:
	return ""

func _intro_pages() -> Array:
	return []

func _setup(_layer: CanvasLayer) -> void:
	pass

func _extra_busy() -> bool:
	return false

func _tick(_delta: float) -> void:
	pass

func _draw_scene() -> void:
	pass


# ---------- Umum ----------
var st: Dictionary:
	get:
		return GameState.mission(_rid())


func _save() -> void:
	GameState.save_mission()


func is_done() -> bool:
	return bool(st.get("done", false)) or GameState.is_done(_ridx())


func pending_hint() -> String:
	return _block_hint()


func attach(layer: CanvasLayer, player_ref: Player, toast: Callable, refresh: Callable, terrain: Callable) -> void:
	_player = player_ref
	_terrain = terrain
	_toast = toast
	_refresh = refresh
	dialog = DialogScript.new()
	layer.add_child(dialog)
	_hud = UIKit.label("", 30, Color.WHITE, true)
	_hud.position = Vector2(24, 104)
	_hud.size = Vector2(420, 44)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)
	_setup(layer)
	_apply_block()
	_update_hud()
	if not bool(st.get("intro", false)) and not is_done():
		_play_intro()


func _ty(x: float) -> float:
	return float(_terrain.call(x)) if _terrain.is_valid() else GROUND_Y


func _px() -> float:
	return _player.position.x if _player != null else -9999.0


func busy() -> bool:
	return (dialog != null and dialog.visible) or _extra_busy()


func _say_toast(t: String) -> void:
	if _toast.is_valid():
		_toast.call(t)


func _play_intro() -> void:
	await get_tree().create_timer(1.2).timeout
	if dialog == null or busy() or is_done():
		return
	st["intro"] = true
	_save()
	dialog.say(_intro_title(), _intro_pages())


func _apply_block() -> void:
	if _player == null:
		return
	var bx := _block_x()
	_player.max_x = WORLD_END if (is_done() or bx < 0.0) else bx - 25.0


func _update_hud() -> void:
	if _hud != null:
		_hud.text = "" if is_done() else _hud_text()


## Misi selesai: hadiah koin + petunjuk kristal + buka penghalang.
func finish(coins: int, speaker: String, pages: Array) -> void:
	st["done"] = true
	_save()
	GameState.add_coins(coins)
	GameState.add_clue(_rid())
	AudioManager.play_sfx("win")
	_apply_block()
	_update_hud()
	if _refresh.is_valid():
		_refresh.call()
	dialog.say(speaker, pages)


## Tiga pilihan jawaban: yang benar + dua pengecoh.
func _opts(correct: int) -> Array:
	var o: Array = [correct]
	var c: Array = [correct - 1, correct + 1, correct + 2, correct - 2, correct + 3]
	c.shuffle()
	for v in c:
		if int(v) >= 0 and not o.has(int(v)) and o.size() < 3:
			o.append(int(v))
	o.shuffle()
	return o


func _ask_number(speaker: String, question: String, correct: int, ok_text: String) -> void:
	var o := _opts(correct)
	dialog.ask(speaker, question, o, o.find(correct), ok_text)


func _pop(x: float, y: float) -> void:
	_pops.append({"x": x, "y": y, "t": 0.0})


# ---------- Interaksi (dipanggil region.gd) ----------
func action(px: float) -> Dictionary:
	if busy():
		return {}
	for s in _spots():
		if absf(px - float(s["x"])) < float(s["range"]):
			return {"button": s["button"], "prompt": s["prompt"]}
	return {}


func interact(px: float) -> void:
	if busy():
		return
	for s in _spots():
		if absf(px - float(s["x"])) < float(s["range"]):
			var c: Callable = s["call"]
			c.call()
			return


func _process(delta: float) -> void:
	_t += delta
	if _hint_cd > 0.0:
		_hint_cd -= delta
	var bx := _block_x()
	if _player != null and bx >= 0.0 and not is_done() and _player.position.x >= bx - 30.0 and _hint_cd <= 0.0:
		_hint_cd = 6.0
		_say_toast(_block_hint())
	for p in _pops:
		p["t"] += delta
	_pops = _pops.filter(func(p): return float(p["t"]) < 0.5)
	_tick(delta)
	queue_redraw()


# ---------- Gambar ----------
func _draw() -> void:
	_draw_scene()
	for p in _pops:
		var u: float = float(p["t"]) / 0.5
		draw_arc(Vector2(float(p["x"]), float(p["y"])), 14.0 + u * 40.0, 0.0, TAU, 28, Color(1, 0.9, 0.3, 1.0 - u), 5.0, true)


func _ring(x: float, r: float = 62.0) -> void:
	draw_arc(Vector2(x, _ty(x)), r, 0.0, TAU, 48, Color(1, 0.85, 0.3, 0.9), 6.0, true)


func _bang(x: float, h: float, sym: String = "!", col: Color = Color("e53935")) -> void:
	var top := _ty(x) - h - 14.0 + sin(_t * 3.0) * 3.0
	draw_style_box(UIKit.box(Color.WHITE, 20, UIKit.GOLD, 4), Rect2(x - 26.0, top - 52.0, 52.0, 52.0))
	draw_string(ThemeDB.fallback_font, Vector2(x - 26.0, top - 12.0), sym, HORIZONTAL_ALIGNMENT_CENTER, 52, 42, col)


## Gambar orang/sprite yang menghadap pemain, lengkap dengan bayangan.
func _person(tex: String, x: float, h: float, tint: Color = Color.WHITE) -> void:
	var py := _ty(x)
	var fxs := 1.0 if _px() > x else -1.0
	draw_set_transform(Vector2(x, py), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 50.0 * h / 175.0, Color(0, 0, 0, 0.16))
	draw_set_transform(Vector2(x, py), 0.0, Vector2(fxs, 1.0))
	Art.draw_fit(self, tex, Vector2.ZERO, h, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _chick(p: Vector2, s: float, face: float, bob: float = 0.0) -> void:
	var q := p + Vector2(0.0, bob)
	draw_line(q + Vector2(-4.0 * s, 0.0), q + Vector2(-4.0 * s, 9.0 * s), Color("ff9800"), 2.0)
	draw_line(q + Vector2(4.0 * s, 0.0), q + Vector2(4.0 * s, 9.0 * s), Color("ff9800"), 2.0)
	draw_circle(q + Vector2(0.0, -8.0 * s), 12.0 * s, Color("ffe14d"))
	draw_circle(q + Vector2(face * 9.0 * s, -18.0 * s), 8.0 * s, Color("ffe14d"))
	draw_colored_polygon(PackedVector2Array([q + Vector2(face * 15.0 * s, -19.0 * s), q + Vector2(face * 22.0 * s, -16.0 * s), q + Vector2(face * 15.0 * s, -14.0 * s)]), Color("ff9800"))
	draw_circle(q + Vector2(face * 11.0 * s, -21.0 * s), 1.8 * s, Color("3e2723"))
