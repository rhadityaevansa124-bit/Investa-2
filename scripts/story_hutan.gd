extends Node2D
## Cerita & misi Hutan Angka: PERBAIKI JEMBATAN (penjumlahan).
## Dipasang oleh region.gd hanya di Hutan Angka (anak dari Region, koordinat sama dengan dunia).
##
## Alur:
##  1. Intro Mathland + kristal (sekali).
##  2. Paman Jelajah (dekat jembatan) menjelaskan: jembatan butuh kayu.
##  3. Pemain berjalan menjelajah, mengambil tumpukan kayu (tombol AMBIL). Tiap ambil tampil "a + b = c kayu".
##  4. Temui Paman: soal "kayu_di_tangan + ? = kayu_dibutuhkan". Jika kayu cukup -> Susun Jembatan (build_panel.gd).
##  5. Jembatan selesai -> lingkungan berubah, penghalang hilang, +5 koin, petunjuk kristal.
## Jembatan menghalangi jalan ke NPC terakhir dan gerbang sampai selesai (kecuali wilayah sudah pernah tamat).

const DialogScript := preload("res://scripts/story_dialog.gd")
const BuildScript := preload("res://scripts/build_panel.gd")

const GROUND_Y := 560.0
const WORLD_END := 6340.0   # = WORLD_W (region.gd) - 60
const BRIDGE_L := 4200.0
const BRIDGE_R := 4500.0
const PAMAN_X := 4120.0
const PAMAN_RANGE := 80.0
const WOOD_RANGE := 60.0
const WOOD_REWARD_COINS := 5
# Tumpukan kayu di hutan (jumlah total 14, jembatan butuh 12)
const BUNDLES := [
	{"id": 0, "x": 400.0, "n": 3},
	{"id": 1, "x": 1250.0, "n": 2},
	{"id": 2, "x": 2200.0, "n": 4},
	{"id": 3, "x": 3000.0, "n": 2},
	{"id": 4, "x": 3500.0, "n": 3},
]
const FLAT_ZONES := [[4350.0, 220.0, 30.0]]  # tanah rata di sekitar jembatan (dibaca region.gd)
const WOOD := Color("b5793d")
const WOOD_DARK := Color("6b4423")

var _player: Player = null
var _toast: Callable
var _refresh: Callable
var _terrain: Callable
var dialog = null  # story_dialog.gd
var build = null   # build_panel.gd
var _hud_wood: Label = null
var _hint_cd := 0.0
var _t := 0.0


func attach(layer: CanvasLayer, player_ref: Player, toast: Callable, refresh: Callable, terrain: Callable) -> void:
	_player = player_ref
	_terrain = terrain
	_toast = toast
	_refresh = refresh
	dialog = DialogScript.new()
	layer.add_child(dialog)
	build = BuildScript.new()
	layer.add_child(build)
	build.completed.connect(_on_bridge_built)
	_hud_wood = UIKit.label("", 30, Color.WHITE, true)
	_hud_wood.position = Vector2(24, 104)
	_hud_wood.size = Vector2(300, 44)
	_hud_wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud_wood)
	_apply_block()
	_update_hud()
	if not GameState.story_intro_seen and not GameState.bridge_ok():
		_play_intro()


func _ty(x: float) -> float:
	return float(_terrain.call(x)) if _terrain.is_valid() else GROUND_Y


## Antarmuka umum misi (dipakai region.gd untuk semua wilayah).
func is_done() -> bool:
	return GameState.bridge_ok()


func pending_hint() -> String:
	return "Semua teman terbantu! Perbaiki jembatan dulu!"


func busy() -> bool:
	return (dialog != null and dialog.visible) or (build != null and build.visible)


# ---------- Cerita ----------
func _play_intro() -> void:
	await get_tree().create_timer(1.0).timeout
	if dialog == null or busy():
		return
	GameState.mark_intro_seen()
	dialog.say("Cerita Mathland", [
		"Dahulu ada sebuah negeri bernama Mathland, dengan empat wilayah yang indah.",
		"Tiap wilayah dijaga oleh sebuah Kristal Pengetahuan. Tapi kini keempat kristal kehilangan kekuatannya!",
		"Di Hutan Angka, jembatan menuju kristal rusak. Temui Paman Jelajah di dekat jembatan untuk membantu.",
	])


func _on_bridge_built() -> void:
	GameState.add_coins(WOOD_REWARD_COINS)
	GameState.add_clue("hutan")
	AudioManager.play_sfx("win")
	_apply_block()
	_update_hud()
	if _refresh.is_valid():
		_refresh.call()
	dialog.say("Paman Jelajah", [
		"Hebat! Jembatannya sudah selesai! Kamu mendapat %d koin." % WOOD_REWARD_COINS,
		"Lihat, ada serpihan kristal berwarna ungu di sini. Ada sesuatu yang membuat kristal kehilangan kekuatannya...",
		"Sekarang kamu bisa menyeberang. Bantu teman-teman yang lain ya!",
	])


# ---------- Interaksi (dipanggil region.gd) ----------
## Kembalikan {"button": ..., "prompt": ...} jika ada yang bisa dilakukan di posisi px, atau {} jika tidak ada.
func action(px: float) -> Dictionary:
	if busy():
		return {}
	if absf(px - PAMAN_X) < PAMAN_RANGE:
		return {"button": "BICARA", "prompt": "Tekan E untuk bicara dengan Paman Jelajah"}
	for b in BUNDLES:
		if not GameState.is_wood_taken(int(b["id"])) and absf(px - float(b["x"])) < WOOD_RANGE:
			return {"button": "AMBIL", "prompt": "Tekan E untuk mengambil kayu"}
	return {}


func interact(px: float) -> void:
	if busy():
		return
	if absf(px - PAMAN_X) < PAMAN_RANGE:
		AudioManager.play_sfx("talk")
		_talk_paman()
		return
	for b in BUNDLES:
		if not GameState.is_wood_taken(int(b["id"])) and absf(px - float(b["x"])) < WOOD_RANGE:
			var before := GameState.wood
			var n := int(b["n"])
			GameState.take_wood(int(b["id"]), n)
			AudioManager.play_sfx("coin", randf_range(0.95, 1.1))
			if _toast.is_valid():
				_toast.call("%d + %d = %d kayu" % [before, n, GameState.wood])
			_update_hud()
			return


func _talk_paman() -> void:
	if GameState.bridge_ok():
		dialog.say("Paman Jelajah", ["Terima kasih, jembatannya kokoh sekali! Kamu memang hebat berhitung."])
		return
	if not GameState.bridge_quest:
		GameState.start_bridge_quest()
		dialog.say("Paman Jelajah", [
			"Halo! Aku Paman Jelajah. Jembatan ini rusak, padahal jalan ke kristal ada di seberang.",
			"Untuk memperbaikinya, kita butuh %d kayu." % GameState.bridge_total_wood(),
			"Jelajahi hutan dan ambil tumpukan kayu. Dekati kayunya, lalu tekan AMBIL. Setelah itu temui aku lagi!",
		])
		return
	var need := GameState.bridge_remaining_wood()
	var have := GameState.wood
	if have >= need:
		dialog.say("Paman Jelajah", ["Kayunya sudah cukup! Ayo kita susun jembatannya bersama."])
		await dialog.finished
		build.open()
		return
	if have == 0:
		dialog.say("Paman Jelajah", ["Kamu belum punya kayu. Jembatan butuh %d kayu. Cari di sepanjang hutan ya!" % need])
		return
	var correct := need - have
	var opts: Array = [correct]
	var cands: Array = [correct - 1, correct + 1, correct + 2, correct - 2]
	cands.shuffle()
	for c in cands:
		if int(c) >= 1 and int(c) != correct and opts.size() < 3:
			opts.append(int(c))
	opts.shuffle()
	var q := "Kamu punya %d kayu. Jembatan butuh %d kayu.\n%d + ? = %d" % [have, need, have, need]
	var ok := "Benar! %d + %d = %d. Carilah %d kayu lagi ya!" % [have, correct, need, correct]
	dialog.ask("Paman Jelajah", q, opts, opts.find(correct), ok)


# ---------- Halangan & HUD ----------
func _apply_block() -> void:
	if _player == null:
		return
	_player.max_x = WORLD_END if GameState.bridge_ok() else BRIDGE_L - 25.0


func _update_hud() -> void:
	if _hud_wood == null:
		return
	if GameState.bridge_ok() or not GameState.bridge_quest:
		_hud_wood.text = ""
	else:
		_hud_wood.text = "Kayu: %d / %d" % [GameState.wood, GameState.bridge_remaining_wood()]


func _process(delta: float) -> void:
	_t += delta
	if _hint_cd > 0.0:
		_hint_cd -= delta
	if _player != null and not GameState.bridge_ok() and _player.position.x >= BRIDGE_L - 30.0 and _hint_cd <= 0.0:
		_hint_cd = 6.0
		if _toast.is_valid():
			_toast.call("Jembatan rusak! Bicara dengan Paman Jelajah.")
	queue_redraw()


# ---------- Gambar ----------
func _draw() -> void:
	var by := _ty(BRIDGE_L)
	var built := GameState.bridge_ok()
	var seg_n: int = GameState.BRIDGE_SEGMENTS.size()
	var seg_w := (BRIDGE_R - BRIDGE_L) / float(seg_n)
	# sungai
	draw_rect(Rect2(BRIDGE_L, by + 6.0, BRIDGE_R - BRIDGE_L, 260.0), Color("4db8f0"))
	draw_rect(Rect2(BRIDGE_L, by + 6.0, BRIDGE_R - BRIDGE_L, 8.0), Color("8fdcff"))
	for k in 5:
		var wx := BRIDGE_L + 14.0 + k * 55.0 + sin(_t * 2.0 + k) * 6.0
		draw_line(Vector2(wx, by + 40.0), Vector2(wx + 24.0, by + 40.0), Color(1, 1, 1, 0.55), 3.0)
	draw_line(Vector2(BRIDGE_L, by + 6.0), Vector2(BRIDGE_L, by + 266.0), WOOD_DARK, 4.0)
	draw_line(Vector2(BRIDGE_R, by + 6.0), Vector2(BRIDGE_R, by + 266.0), WOOD_DARK, 4.0)
	# bagian jembatan yang sudah terpasang
	var done := seg_n if built else GameState.bridge_segments
	for i in seg_n:
		var r := Rect2(BRIDGE_L + seg_w * i, by - 4.0, seg_w, 16.0)
		if i < done:
			draw_rect(r, WOOD)
			draw_rect(r, WOOD_DARK, false, 2.0)
			draw_line(Vector2(r.position.x + seg_w * 0.5, r.position.y), Vector2(r.position.x + seg_w * 0.5, r.end.y), WOOD_DARK, 2.0)
		else:
			# serpihan papan patah mengambang
			var fx := r.position.x + seg_w * 0.5 - 14.0 + sin(_t * 1.5 + i) * 3.0
			draw_set_transform(Vector2(fx + 14.0, by + 22.0), 0.35 * (1.0 if i % 2 == 0 else -1.0), Vector2.ONE)
			draw_rect(Rect2(-14, -4, 28, 8), WOOD)
			draw_rect(Rect2(-14, -4, 28, 8), WOOD_DARK, false, 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# tiang & pagar
	for px in [BRIDGE_L, BRIDGE_R]:
		draw_rect(Rect2(px - 6.0, by - 48.0, 12.0, 60.0), WOOD)
		draw_rect(Rect2(px - 6.0, by - 48.0, 12.0, 60.0), WOOD_DARK, false, 2.0)
	if built:
		draw_line(Vector2(BRIDGE_L, by - 40.0), Vector2(BRIDGE_R, by - 40.0), WOOD_DARK, 5.0)
		for i in range(1, seg_n):
			var x := BRIDGE_L + seg_w * i
			draw_rect(Rect2(x - 4.0, by - 40.0, 8.0, 44.0), WOOD)
	else:
		# pita peringatan di sisi kiri
		draw_line(Vector2(BRIDGE_L, by - 30.0), Vector2(BRIDGE_L - 40.0, by - 30.0), Color("e53935"), 5.0)
	var px_player := _player.position.x if _player != null else -9999.0
	# tumpukan kayu
	for b in BUNDLES:
		if GameState.is_wood_taken(int(b["id"])):
			continue
		var bx := float(b["x"])
		_draw_bundle(bx, int(b["n"]))
		if absf(px_player - bx) < WOOD_RANGE:
			draw_arc(Vector2(bx, _ty(bx) - 14.0), 56.0, 0.0, TAU, 40, Color(1, 0.85, 0.3, 0.9), 5.0, true)
	# Paman Jelajah
	var py := _ty(PAMAN_X)
	var fxs := 1.0 if px_player > PAMAN_X else -1.0
	draw_set_transform(Vector2(PAMAN_X, py), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 50.0, Color(0, 0, 0, 0.16))
	draw_set_transform(Vector2(PAMAN_X, py), 0.0, Vector2(fxs, 1.0))
	Art.draw_fit(self, "explorer", Vector2.ZERO, 185.0, Color(1.0, 0.92, 0.78))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if absf(px_player - PAMAN_X) < PAMAN_RANGE + 80.0:
		draw_arc(Vector2(PAMAN_X, py), 62.0, 0.0, TAU, 48, Color(1, 0.85, 0.3, 0.9), 6.0, true)
	if not built:
		var top := -185.0 - 14.0 + py
		draw_style_box(UIKit.box(Color.WHITE, 20, UIKit.GOLD, 4), Rect2(PAMAN_X - 26.0, top - 52.0, 52.0, 52.0))
		draw_string(ThemeDB.fallback_font, Vector2(PAMAN_X - 26.0, top - 12.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 52, 42, Color("e53935"))


func _draw_bundle(x: float, n: int) -> void:
	var gy := _ty(x)
	var rows: Array = [[1], [2], [2, 1], [3, 1]][clampi(n, 1, 4) - 1]
	for ri in rows.size():
		var cnt: int = rows[ri]
		for k in cnt:
			var cx := x + (k - (cnt - 1) * 0.5) * 62.0
			var r := Rect2(cx - 30.0, gy + 2.0 - (ri + 1) * 22.0, 60.0, 22.0)
			draw_rect(r, WOOD)
			draw_rect(r, WOOD_DARK, false, 3.0)
			draw_circle(Vector2(r.position.x + 8.0, r.position.y + 11.0), 8.0, Color("e0b078"))
			draw_arc(Vector2(r.position.x + 8.0, r.position.y + 11.0), 5.0, 0.0, TAU, 14, WOOD_DARK, 2.0)
