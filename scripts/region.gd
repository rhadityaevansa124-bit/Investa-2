extends Node2D
## Satu scene wilayah yang dipakai untuk keempat wilayah. Tampilan diambil dari GameState.regions.

const WORLD_W := 6400.0   # lebar dunia (awal 2400)
const GROUND_Y := 560.0
const PORTAL_X := 6270.0
const NPC_XS := [700.0, 1650.0, 2650.0, 3750.0, 4900.0]
const PlayerScene := preload("res://scenes/player.tscn")
const NpcScene := preload("res://scenes/npc.tscn")
const QuizScene := preload("res://scenes/quiz_panel.tscn")
const MiniScene := preload("res://scenes/mini_game.tscn")
const COIN_GROUPS := [1100.0, 2150.0, 3200.0, 5600.0]  # tiap kelompok berisi 3 koin
const FX := preload("res://scripts/region_fx.gd")         # animasi latar per wilayah
const BgLayerScript := preload("res://scripts/bg_layer.gd")  # latar bergambar (shader goyang/riak)
const HutanStoryScript := preload("res://scripts/story_hutan.gd")  # misi jembatan Hutan Angka
const DesaStoryScript := preload("res://scripts/story_desa.gd")      # misi cari anak ayam (Desa Pengurangan)
const PulauStoryScript := preload("res://scripts/story_pulau.gd")    # misi harta karun (Pulau Perkalian)
const KastilStoryScript := preload("res://scripts/story_kastil.gd")  # misi bagi roti penjaga (Kastil Pembagian)
const ShopScript := preload("res://scripts/shop_panel.gd")  # Toko Koin (karakter & aksesoris)

var idx := 0
var data: Dictionary = {}
var player: Player
var camera: Camera2D
var npcs: Array = []
var quiz: QuizPanel
var minigame: MiniGame
var coin_list: Array = []  # {"id": int, "pos": Vector2}
var _layer: CanvasLayer
var _hud := {}
var _near_npc: Npc = null
var _near_portal := false
var _current_npc: Npc = null
var _overlay: Control = null
var _bg: Texture2D = null
var fx_on := true      # animasi latar (Pengaturan > Animasi Latar)
var _t := 0.0          # waktu animasi (detik)
var _bg_layer = null   # BgLayer
var story = null       # misi cerita wilayah ini: story_hutan / story_desa / story_pulau / story_kastil
var shop_panel = null        # shop_panel.gd
var flat_zones: Array = []   # [pusat, setengah_lebar, tinggi]: bagian tanah yang dibuat rata
var blockers: Array = []     # Rect2 rintangan untuk Player


func _ready() -> void:
	idx = GameState.current_region
	fx_on = GameState.fx_on
	data = GameState.regions[idx]
	flat_zones = [[PORTAL_X, 160.0, 30.0]]
	var story_script = _story_script(str(data["id"]))
	if story_script != null:
		for z in story_script.FLAT_ZONES:  # tanah rata di sekitar benda misi (jembatan, gerbang, pintu)
			flat_zones.append(z)
	var welcome := "Selamat datang di %s! Ayo bantu teman-temanmu. Dekati teman yang bertanda seru, lalu ajak bicara." % str(data["name"])
	if str(data["id"]) in ["hutan", "desa", "pulau", "kastil"]:
		# Rekaman suara pemandu khusus Hutan, Desa, Pulau, dan Kastil Pembagian
		# (TTS jadi cadangan jika file belum terimpor): assets/voice/vo_welcome_<id>.mp3
		AudioManager.play_voice("res://assets/voice/vo_welcome_%s.mp3" % str(data["id"]), welcome)
	else:
		AudioManager.speak(welcome, false)
	var bg_path: String = data.get("bg", "")
	if bg_path != "" and ResourceLoader.exists(bg_path):
		_bg = load(bg_path)
	for i in NPC_XS.size():
		var n := NpcScene.instantiate() as Npc
		n.position = Vector2(NPC_XS[i], terrain_y(NPC_XS[i]))
		n.setup(idx, i, _npc_color(i))
		add_child(n)
		npcs.append(n)
	for g in COIN_GROUPS.size():
		for k in 3:
			var cid: int = g * 3 + k
			if not GameState.is_coin_taken(idx, cid):
				var cx2 := float(COIN_GROUPS[g]) + (k - 1) * 55.0
				var cy := terrain_y(cx2) - 70.0 - (24.0 if k == 1 else 0.0)
				coin_list.append({"id": cid, "pos": Vector2(cx2, cy)})
	if story_script != null:
		story = story_script.new()
		add_child(story)
	player = PlayerScene.instantiate() as Player
	player.position = Vector2(120, terrain_y(120.0))
	player.max_x = WORLD_W - 60.0
	player.terrain = terrain_y
	blockers.clear()
	for o in OBSTACLES:
		var ow: float = o["w"]
		var oh: float = o["h"]
		var ox: float = o["x"]
		blockers.append(Rect2(ox - ow * 0.5, terrain_y(ox) - oh, ow, oh))
	player.blockers = blockers
	add_child(player)
	camera = Camera2D.new()
	camera.position = Vector2(0, -200)
	camera.limit_left = 0
	camera.limit_right = int(WORLD_W)
	camera.limit_top = 0
	camera.limit_bottom = 720
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	player.add_child(camera)
	camera.reset_smoothing()
	if _bg != null:
		_bg_layer = BgLayerScript.new()
		add_child(_bg_layer)
		move_child(_bg_layer, 0)
		_bg_layer.setup(_bg, camera, FX.bg_params(idx), fx_on)
	_build_hud()
	_refresh_hud()


func _npc_color(i: int) -> Color:
	var cols := [Color("ff8a65"), Color("ba68c8"), Color("4dd0e1"), Color("ffd54f"), Color("81c784")]
	return cols[i % cols.size()]


# ================= HUD =================
func _build_hud() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	UIKit.fill(root)

	# Semua tombol HUD memakai jarak tepi yang sama (M) supaya rapi dan sejajar
	var m := 24.0
	var back := UIKit.button("Peta", Color("ff9f1c"), Vector2(150, 70), 32)
	back.position = Vector2(m, m)
	back.pressed.connect(func():
		AudioManager.play_sfx("back")
		get_tree().change_scene_to_file("res://scenes/region_select.tscn"))
	root.add_child(back)

	var title := UIKit.label(data["name"], 44, Color.WHITE, true)
	title.position = Vector2(340, m)
	title.size = Vector2(600, 70)
	root.add_child(title)

	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.9), 26, UIKit.GOLD, 4))
	root.add_child(sp)
	# rata kanan dengan jarak m dan sejajar tengah dengan tombol Peta
	sp.resized.connect(func() -> void:
		sp.position = Vector2(1280.0 - m - sp.size.x, m + 35.0 - sp.size.y * 0.5))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	sp.add_child(hb)
	var ic := Icon.new()
	ic.custom_minimum_size = Vector2(48, 48)
	hb.add_child(ic)
	var sl := UIKit.label("0/5", 40)
	sl.custom_minimum_size = Vector2(80, 0)
	hb.add_child(sl)
	var tl := UIKit.label("Koin 0", 26, Color("6d4c41"))
	tl.custom_minimum_size = Vector2(130, 0)
	hb.add_child(tl)
	_hud["stars"] = sl
	_hud["total"] = tl

	var prompt := UIKit.label("", 32, Color.WHITE, true)
	prompt.position = Vector2(290, 92)
	prompt.size = Vector2(700, 50)
	prompt.visible = false
	root.add_child(prompt)
	_hud["prompt"] = prompt

	var toast := UIKit.label("", 34, Color.WHITE, true)
	toast.position = Vector2(190, 150)
	toast.size = Vector2(900, 60)
	toast.modulate.a = 0.0
	root.add_child(toast)
	_hud["toast"] = toast

	var bl := UIKit.icon_button("arrow_left", Color("3aa6ff"), Vector2(110, 100))
	bl.position = Vector2(m, 720.0 - m - 100.0)
	bl.button_down.connect(func(): player.touch_left = true)
	bl.button_up.connect(func(): player.touch_left = false)
	root.add_child(bl)
	var br := UIKit.icon_button("arrow_right", Color("3aa6ff"), Vector2(110, 100))
	br.position = Vector2(m + 110.0 + 16.0, 720.0 - m - 100.0)
	br.button_down.connect(func(): player.touch_right = true)
	br.button_up.connect(func(): player.touch_right = false)
	root.add_child(br)
	var act := UIKit.button("BICARA", Color("3ddc84"), Vector2(260, 100), 44)
	act.position = Vector2(1280.0 - m - 200.0 - 16.0 - 260.0, 720.0 - m - 100.0)
	# Saat belum ada yang bisa diajak bicara: hijau pucat dengan tulisan jelas (bukan abu-abu)
	act.add_theme_stylebox_override("disabled", UIKit._btn_box(Color("9cc9ae"), 8))
	act.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.95))
	act.pressed.connect(_interact)
	root.add_child(act)
	_hud["interact"] = act
	var jb := UIKit.button("LONCAT", Color("ff9f1c"), Vector2(200, 100), 38)
	jb.position = Vector2(1280.0 - m - 200.0, 720.0 - m - 100.0)
	jb.button_down.connect(func(): player.jump())
	root.add_child(jb)

	quiz = QuizScene.instantiate() as QuizPanel
	_layer.add_child(quiz)
	quiz.solved.connect(_on_solved)
	minigame = MiniScene.instantiate() as MiniGame
	_layer.add_child(minigame)
	minigame.completed.connect(_on_minigame_done)
	if story != null:
		story.attach(_layer, player, _show_toast, _refresh_hud, terrain_y)
	shop_panel = ShopScript.new()
	_layer.add_child(shop_panel)
	shop_panel.changed.connect(_refresh_hud)
	var shop_btn := UIKit.button("TOKO", Color("b58cff"), Vector2(150, 70), 32)
	shop_btn.position = Vector2(m + 150.0 + 16.0, m)
	shop_btn.pressed.connect(func(): shop_panel.open())
	root.add_child(shop_btn)
	_show_toast("Tekan SPASI atau tombol LONCAT untuk melompat!")


func _refresh_hud() -> void:
	(_hud["stars"] as Label).text = "%d/%d" % [GameState.stars_in_region(idx), GameState.CHALLENGES_PER_REGION]
	(_hud["total"] as Label).text = "Koin %d" % GameState.coins


func _shop_open() -> bool:
	return shop_panel != null and shop_panel.visible


func _show_toast(msg: String) -> void:
	var t: Label = _hud["toast"]
	t.text = msg
	t.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(t, "modulate:a", 0.0, 0.5)


# ================= Logika =================
func _process(delta: float) -> void:
	if fx_on:
		_t += delta
	player.frozen = quiz.visible or minigame.visible or _overlay != null or (story != null and story.busy()) or _shop_open()
	_collect_coins()
	_near_npc = null
	var best := 130.0
	for n in npcs:
		var d := absf(n.position.x - player.position.x)
		n.near = d < 130.0
		n.face = 1.0 if player.position.x > n.position.x else -1.0
		if d < best:
			best = d
			_near_npc = n
	_near_portal = absf(PORTAL_X - player.position.x) < 140.0
	var prompt: Label = _hud["prompt"]
	var btn: Button = _hud["interact"]
	prompt.visible = false
	btn.text = "BICARA"
	var sa: Dictionary = {}
	if story != null:
		sa = story.action(player.position.x)
	if not sa.is_empty():
		btn.text = str(sa["button"])
		prompt.visible = true
		prompt.text = str(sa["prompt"])
	elif _near_npc != null:
		prompt.visible = true
		prompt.text = "Tekan E atau tombol BICARA"
	elif _near_portal:
		btn.text = "MASUK"
		prompt.visible = true
		prompt.text = "Gerbang menuju wilayah berikutnya"
	btn.disabled = not (_near_npc != null or _near_portal or not sa.is_empty()) or quiz.visible or minigame.visible or _overlay != null or (story != null and story.busy()) or _shop_open()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("jump"):
		player.jump()


func _interact() -> void:
	if quiz.visible or minigame.visible or _overlay != null or (story != null and story.busy()) or _shop_open():
		return
	if story != null and not story.action(player.position.x).is_empty():
		player.interact()
		story.interact(player.position.x)
		return
	if _near_npc != null:
		player.interact()
		AudioManager.play_sfx("talk")
		if _near_npc.solved:
			_show_toast("Terima kasih sudah membantuku!")
			AudioManager.speak("Terima kasih sudah membantuku!")
		else:
			_current_npc = _near_npc
			minigame.open(idx, _near_npc.npc_index)
	elif _near_portal:
		if GameState.stars_in_region(idx) >= GameState.CHALLENGES_PER_REGION:
			_complete_region()
		else:
			AudioManager.play_sfx("wrong")
			_show_toast("Gerbang masih terkunci! Bantu semua teman dulu.")
			AudioManager.speak("Gerbang masih terkunci. Bantu semua temanmu dulu ya!")


func _on_minigame_done() -> void:
	if _current_npc == null:
		return
	quiz.open(idx, _current_npc.npc_index)


func _collect_coins() -> void:
	var i := coin_list.size() - 1
	while i >= 0:
		var c: Dictionary = coin_list[i]
		var cp: Vector2 = c["pos"]
		if absf(cp.x - player.position.x) < 45.0:
			GameState.take_coin(idx, int(c["id"]))
			coin_list.remove_at(i)
			AudioManager.play_sfx("coin", randf_range(0.95, 1.1))
			_refresh_hud()
		i -= 1


func _draw_coins() -> void:
	for c in coin_list:
		var p: Vector2 = c["pos"]
		# Koin berputar pelan, naik-turun, dan sesekali berkilau (diam jika animasi dimatikan)
		var ph := float(c["id"]) * 0.9
		var bob := 0.0
		var spin := 1.0
		if fx_on:
			bob = sin(_t * 3.0 + ph) * 3.5
			spin = 0.45 + 0.55 * absf(cos(_t * 2.4 + ph))
		draw_set_transform(Vector2(p.x, GROUND_TOP - hill_h(p.x)), 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, 18.0 - bob * 0.4, Color(0, 0, 0, 0.18))
		draw_set_transform(Vector2(p.x, p.y + bob), 0.0, Vector2(spin, 1.0))
		draw_circle(Vector2.ZERO, 19.0, UIKit.GOLD_DARK)
		draw_circle(Vector2.ZERO, 15.0, UIKit.GOLD)
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 20, UIKit.GOLD_DARK, 2.0)
		draw_circle(Vector2(-5, -5), 4.0, Color(1, 1, 1, 0.7))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if fx_on:
			FX.glint(self, Vector2(p.x + 8.0, p.y + bob - 10.0), 10.0, _t, 3.4, ph * 0.37, Color(1, 1, 0.85))


## Skrip misi cerita sesuai id wilayah (null jika wilayah tidak punya misi).
func _story_script(region_id: String):
	match region_id:
		"hutan":
			return HutanStoryScript
		"desa":
			return DesaStoryScript
		"pulau":
			return PulauStoryScript
		"kastil":
			return KastilStoryScript
	return null


func _on_solved() -> void:
	if _current_npc == null:
		return
	GameState.mark_solved(idx, _current_npc.npc_index)
	_current_npc.solved = true
	player.celebrate()
	AudioManager.play_sfx("star")
	_refresh_hud()
	if GameState.stars_in_region(idx) >= GameState.CHALLENGES_PER_REGION:
		if story != null and not story.is_done():
			_show_toast(story.pending_hint())
			return
		_show_toast("Semua teman terbantu! Pergi ke gerbang di ujung kanan!")
		AudioManager.speak("Semua teman sudah terbantu! Ayo pergi ke gerbang di ujung kanan!", false)


func _complete_region() -> void:
	# Ending hanya muncul saat wilayah TERAKHIR yang belum selesai baru saja diselesaikan
	# (semua wilayah menjadi selesai untuk pertama kali). Mengulang wilayah yang sudah pernah
	# selesai hanya menampilkan layar "wilayah selesai" biasa.
	var was_all_done := GameState.all_regions_completed()
	GameState.complete_region(idx)
	if not was_all_done and GameState.all_regions_completed():
		AudioManager.play_sfx("win")
		get_tree().change_scene_to_file("res://scenes/ending.tscn")
		return
	AudioManager.play_sfx("win")
	AudioManager.speak("Selamat! Kamu berhasil menyelesaikan %s!" % str(data["name"]))
	_overlay = Control.new()
	_layer.add_child(_overlay)
	UIKit.fill(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.22, 0.75)
	_overlay.add_child(dim)
	UIKit.fill(dim)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	UIKit.fill(center)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UIKit.box(Color("fff8e7"), 44, UIKit.GOLD, 8))
	center.add_child(pc)
	var m := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 36)
	pc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(720, 0)
	m.add_child(v)
	var trophy := Art.rect("trophy", 120.0)
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(trophy)
	v.add_child(UIKit.label("Wilayah Selesai!", 60, Color("e08e00")))
	var final_region := idx >= GameState.regions.size() - 1
	var msg := "Selamat! Kamu menamatkan seluruh petualangan!" if final_region else "Hebat! %s berhasil kamu selesaikan." % data["name"]
	var ml := UIKit.label(msg, 32)
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(ml)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for i in GameState.CHALLENGES_PER_REGION:
		var st := Icon.new()
		st.custom_minimum_size = Vector2(90, 90)
		st.pivot_offset = Vector2(45, 45)
		st.scale = Vector2.ZERO
		row.add_child(st)
		create_tween().tween_property(st, "scale", Vector2.ONE, 0.4).set_delay(0.15 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	v.add_child(btns)
	var map_btn := UIKit.button("Peta Petualangan", Color("3aa6ff"), Vector2(300, 80), 32)
	map_btn.pressed.connect(func():
		AudioManager.play_sfx("whoosh")
		get_tree().change_scene_to_file("res://scenes/region_select.tscn"))
	btns.add_child(map_btn)
	if not final_region:
		var next_btn := UIKit.button("Wilayah Berikutnya", Color("3ddc84"), Vector2(340, 80), 32)
		next_btn.pressed.connect(func():
			AudioManager.play_sfx("whoosh")
			GameState.current_region = idx + 1
			get_tree().change_scene_to_file("res://scenes/region.tscn"))
		btns.add_child(next_btn)


# ================= Gambar latar =================
# Gaya tanah per wilayah: warna tanah atas/bawah, warna batu kecil, dan jenis detail.
const GROUND_STYLES := [
	{"soil_a": Color("7a5a3a"), "soil_b": Color("3f2c1e"), "stone": Color("a8997f"), "kind": "dirt"},
	{"soil_a": Color("ecd5a5"), "soil_b": Color("c9a671"), "stone": Color("a3a4aa"), "kind": "cobble"},
	{"soil_a": Color("e2bd72"), "soil_b": Color("a97f43"), "stone": Color("ff9db9"), "kind": "sand"},
	{"soil_a": Color("5c5a80"), "soil_b": Color("2a2848"), "stone": Color("8f8cb8"), "kind": "brick"},
]
const GROUND_TOP := GROUND_Y + 10.0
const GRASS_H := 30.0


func _draw() -> void:
	if camera == null:
		return
	var cx := camera.get_screen_center_position().x
	var left := cx - 640.0
	if _bg != null:
		_draw_image_background(cx, left)
		return
	UIKit.draw_gradient(self, Rect2(left, 0, 1280, GROUND_TOP + 40), data["sky_top"], data["sky_bottom"])
	_draw_sun(Vector2(left + 1090, 150))
	for i in 5:
		var px := fposmod(i * 360.0 - cx * 0.15 + 200.0, 1700.0) - 200.0 + left
		var cc := Color("d9cbf7") if idx == 3 else Color.WHITE
		cc.a = 0.92
		UIKit.draw_cloud(self, Vector2(px, 220 + (i % 3) * 50), 1.0 + (i % 2) * 0.3, cc)
	var ground: Color = data["ground"]
	var haze: Color = data["sky_bottom"]
	_hill_layer(cx, left, 0.22, GROUND_Y - 150.0, 90.0, 0.0050, haze.lerp(ground, 0.35))
	_hill_layer(cx, left, 0.40, GROUND_Y - 90.0, 65.0, 0.0072, haze.lerp(ground, 0.6))
	_hill_layer(cx, left, 0.60, GROUND_Y - 40.0, 40.0, 0.0105, ground.lightened(0.1))
	match idx:
		1: _deco_village()
		2: _deco_island(left)
		_: _deco_castle()
	_draw_ground(left)
	_draw_terrain(left)
	_draw_obstacles(left)
	_draw_portal()


func _draw_sun(c: Vector2) -> void:
	for r in [150.0, 115.0, 85.0]:
		draw_circle(c, r, Color(1, 0.95, 0.65, 0.10))
	draw_circle(c, 56.0, Color("fff4d6") if idx == 3 else Color("ffe27a"))


func _draw_image_background(cx: float, left: float) -> void:
	# Gambar latar sendiri digambar oleh BgLayer (anak node, z_index -1): diulang dengan cermin,
	# bergeser pelan (parallax), dan memakai shader goyangan angin / riak air jika animasi nyala.
	# Kabut tipis di cakrawala agar latar menyatu dengan tanah baru
	var gt: Color = data["ground_top"]
	UIKit.draw_gradient(self, Rect2(left, GROUND_Y - 110, 1280, 120), Color(gt.r, gt.g, gt.b, 0.0), Color(gt.r, gt.g, gt.b, 0.35))
	# Animasi yang menempel pada latar (asap, perahu, bintang, berkas cahaya, ...)
	if fx_on:
		FX.draw_back(self, idx, _t, cx)
	# Hiasan yang berdiri di tanah (ikut bergerak bersama dunia, bukan parallax)
	match idx:
		1:
			_deco_village()
		2:
			_deco_island(left, false)
		3:
			_deco_castle()
		_:
			_obj_shadow(240.0, 70.0)
			Art.draw_fit(self, "signpost", Vector2(240, GROUND_TOP - 2.0 - hill_h(240.0)), 150.0)
	_draw_ground(left)
	_draw_terrain(left)
	_draw_obstacles(left)
	_draw_portal()
	# Animasi di depan tanah (daun jatuh, kupu-kupu, kunang-kunang); karakter tetap di atasnya
	if fx_on:
		FX.draw_front(self, idx, _t, cx)


# ---------- Tanah modern ----------
func _hash(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + 4.1414) * 43758.5453, 1.0)


func _draw_ground(left: float) -> void:
	var gs: Dictionary = GROUND_STYLES[idx]
	var gt: Color = data["ground_top"]
	var g: Color = data["ground"]
	var right := left + 1280.0
	var kind: String = gs["kind"]
	var soil_a: Color = gs["soil_a"]
	var soil_b: Color = gs["soil_b"]
	var y0 := GROUND_TOP
	var y_soil := y0 + GRASS_H

	# 1) Bayangan kontak lembut di atas tanah
	UIKit.draw_gradient(self, Rect2(left, y0 - 16.0, 1280, 16.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.12))

	# 2) Lapisan tanah (gradasi gelap ke bawah)
	UIKit.draw_gradient(self, Rect2(left, y_soil - 4.0, 1280, 720.0 - y_soil + 40.0), soil_a, soil_b)

	# 3) Detail tanah, digambar per sel 90px agar posisi tetap saat kamera bergerak
	var cell := 90.0
	var first := floori(left / cell) - 1
	var last := floori(right / cell) + 1
	for ci in range(first, last + 1):
		var x := ci * cell
		var h1 := _hash(ci * 3 + idx * 101)
		var h2 := _hash(ci * 7 + idx * 53 + 5)
		var h3 := _hash(ci * 11 + idx * 29 + 9)
		match kind:
			"brick":
				_brick_cell(x, cell, ci, soil_b)
			_:
				# batu kecil dengan highlight
				var sp := Vector2(x + h1 * cell, y_soil + 20.0 + h2 * 90.0)
				_pebble(sp, 7.0 + h3 * 11.0, gs["stone"])
				if h3 > 0.55:
					_pebble(Vector2(x + h2 * cell, y_soil + 12.0 + h1 * 100.0), 4.0 + h1 * 5.0, (gs["stone"] as Color).darkened(0.15))
				if h1 > 0.7 and kind != "sand" and kind != "cobble":
					# akar / retakan tipis
					var a := Vector2(x + h2 * cell, y_soil + 6.0)
					draw_line(a, a + Vector2(h3 * 26.0 - 13.0, 26.0 + h1 * 20.0), soil_b.lightened(0.1), 3.0, true)

	# 4) Jalan pasir desa dengan batu pijakan abu-abu (mengikuti gambar latar)
	if kind == "cobble":
		var py := y_soil + 4.0
		UIKit.draw_gradient(self, Rect2(left, py, 1280, 60), Color("f3e1b8"), Color("e2c690"))
		draw_rect(Rect2(left, py, 1280, 3), Color(1, 1, 1, 0.35))
		var step := 150.0
		for si in range(floori(left / step) - 1, floori(right / step) + 2):
			var hh := _hash(si * 13 + 3)
			var sx := si * step + hh * 50.0
			var sy := py + 24.0 + _hash(si * 7 + 1) * 22.0
			var sw := 34.0 + hh * 14.0
			draw_set_transform(Vector2(sx, sy), 0.0, Vector2(1.0, 0.36))
			draw_circle(Vector2(0, 5.0), sw, Color(0, 0, 0, 0.12))
			draw_circle(Vector2.ZERO, sw, Color("8e8f96"))
			draw_circle(Vector2(0, -3.0), sw * 0.9, Color("a9aab0"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5) Pasir basah di tepi (pulau) dan garis jalur
	if kind == "sand":
		UIKit.draw_gradient(self, Rect2(left, y_soil - 4.0, 1280, 26.0), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.0))

	# (Pita rumput, tepi bergelombang, helai rumput & bunga kini digambar oleh _draw_terrain agar mengikuti bukit)

	# 9) Vinyet gelap di dasar layar
	UIKit.draw_gradient(self, Rect2(left, 640.0, 1280, 90.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.28))


## Embusan angin untuk rumput dan bunga (0 jika animasi mati).
func _wind(x: float) -> float:
	if not fx_on:
		return 0.0
	return sin(_t * 1.7 + x * 0.012) * 3.2 + sin(_t * 3.4 + x * 0.031) * 1.3


func _pebble(p: Vector2, r: float, col: Color) -> void:
	draw_set_transform(p, 0.0, Vector2(1.0, 0.7))
	draw_circle(Vector2(0, 2.0), r, Color(0, 0, 0, 0.18))
	draw_circle(Vector2.ZERO, r, col)
	draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.45, col.lightened(0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _brick_cell(x: float, cell: float, ci: int, dark: Color) -> void:
	var y_soil := GROUND_TOP + GRASS_H
	var bh := 34.0
	for row in 4:
		var off := 0.0 if row % 2 == 0 else cell * 0.5
		var bx := x - off
		var by := y_soil + 8.0 + row * bh
		var tone := 0.02 * float(posmod(ci * 3 + row * 5, 4))
		var col := Color("6d6a96").lightened(tone)
		draw_rect(Rect2(bx + 2.0, by + 2.0, cell - 4.0, bh - 4.0), col)
		draw_rect(Rect2(bx + 2.0, by + 2.0, cell - 4.0, 4.0), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(bx + 2.0, by + bh - 6.0, cell - 4.0, 4.0), Color(0, 0, 0, 0.16))


# ---------- Latar prosedural ----------
func _hill_layer(cx: float, left: float, factor: float, base_y: float, amp: float, freq: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var off := cx * factor
	var x := -20.0
	while x <= 1300.0:
		var wx := x + left + off
		var yy := base_y - amp * (0.55 + 0.30 * sin(wx * freq) + 0.15 * sin(wx * freq * 2.3 + 1.7))
		pts.append(Vector2(x + left, yy))
		x += 20.0
	pts.append(Vector2(1300.0 + left, GROUND_TOP + 30.0))
	pts.append(Vector2(-20.0 + left, GROUND_TOP + 30.0))
	draw_colored_polygon(pts, col)


# ---------- Tanah tidak rata & rintangan ----------
# Rintangan (batu & tunggul): harus dilompati dengan Spasi / tombol LONCAT.
const OBSTACLES := [
	{"x": 950.0, "w": 70.0, "h": 46.0, "t": "rock"},
	{"x": 1450.0, "w": 56.0, "h": 62.0, "t": "stump"},
	{"x": 1900.0, "w": 80.0, "h": 50.0, "t": "rock"},
	{"x": 2420.0, "w": 56.0, "h": 70.0, "t": "stump"},
	{"x": 2850.0, "w": 90.0, "h": 54.0, "t": "rock"},
	{"x": 3350.0, "w": 56.0, "h": 64.0, "t": "stump"},
	{"x": 3950.0, "w": 80.0, "h": 52.0, "t": "rock"},
	{"x": 5250.0, "w": 56.0, "h": 66.0, "t": "stump"},
	{"x": 5750.0, "w": 90.0, "h": 56.0, "t": "rock"},
	{"x": 6050.0, "w": 56.0, "h": 60.0, "t": "stump"},
]


## Tinggi bukit di posisi x (px di atas tanah dasar). Selalu >= 2; area `flat_zones` dibuat rata.
func hill_h(x: float) -> float:
	var h := 36.0 + 16.0 * sin(x * 0.0042 + 0.6) + 11.0 * sin(x * 0.0097 + 2.1) + 5.0 * sin(x * 0.021 + 4.0)
	h = lerpf(30.0, h, clampf(x / 400.0, 0.0, 1.0))  # awal dunia landai
	for z in flat_zones:
		var d := absf(x - float(z[0]))
		var w := 1.0 - smoothstep(float(z[1]), float(z[1]) + 140.0, d)
		h = lerpf(h, float(z[2]), w)
	return maxf(h, 2.0)


## Posisi y kaki karakter yang berdiri di tanah pada x.
func terrain_y(x: float) -> float:
	return GROUND_Y - hill_h(x)


func _draw_terrain(left: float) -> void:
	var gs: Dictionary = GROUND_STYLES[idx]
	var soil_a: Color = gs["soil_a"]
	var grass: Color = data["ground"]
	var top_c: Color = data["ground_top"]
	if str(data["id"]) == "desa":
		grass = soil_a.lightened(0.05)   # jalan pasir desa
		top_c = soil_a.lightened(0.22)
	var step := 20.0
	var x0 := floorf(left / step) * step - step
	var n := int(1280.0 / step) + 4
	var surf := PackedVector2Array()
	var low := PackedVector2Array()
	for i in n:
		var px := x0 + i * step
		var py := GROUND_TOP - hill_h(px)
		surf.append(Vector2(px, py))
		low.append(Vector2(px, py + GRASS_H))
	# Tanah di bawah rumput bukit: penuh sampai batas, lalu memudar halus ke tanah dasar (tanpa garis sambungan)
	var opaque_y := GROUND_TOP + GRASS_H + 10.0
	var fade_y := opaque_y + 60.0
	var soil_poly := PackedVector2Array(low)
	soil_poly.append(Vector2(low[low.size() - 1].x, opaque_y))
	soil_poly.append(Vector2(low[0].x, opaque_y))
	draw_colored_polygon(soil_poly, soil_a)
	var c0 := Color(soil_a.r, soil_a.g, soil_a.b, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2(low[0].x, opaque_y), Vector2(low[low.size() - 1].x, opaque_y), Vector2(low[low.size() - 1].x, fade_y), Vector2(low[0].x, fade_y)]),
		PackedColorArray([soil_a, soil_a, c0, c0]))
	var grass_poly := PackedVector2Array(surf)
	for k in range(low.size() - 1, -1, -1):
		grass_poly.append(low[k])
	draw_colored_polygon(grass_poly, grass)
	draw_polyline(low, grass.darkened(0.22), 3.0, true)
	draw_polyline(surf, top_c, 10.0, true)
	for i in n:
		var ci := int(floorf(surf[i].x / step))
		var hv := _hash(ci * 5 + idx * 37)
		if hv > 0.45:
			var bp := surf[i] + Vector2(0.0, -4.0)
			draw_line(bp, bp + Vector2((hv - 0.7) * 14.0, -9.0 - hv * 8.0), top_c.lightened(0.12), 3.0, true)
	# bunga / kerang kecil di permukaan bukit
	var stem_col: Color = (data["ground"] as Color).darkened(0.25)
	for fi in range(floori(left / 140.0) - 1, floori((left + 1280.0) / 140.0) + 2):
		var hf := _hash(fi * 31 + idx * 3)
		var fx0 := fi * 140.0 + hf * 100.0
		var fy0 := GROUND_TOP - hill_h(fx0)
		var fcol: Color
		match idx:
			0: fcol = [Color("ff6b9a"), Color("ffd23f"), Color("ffffff")][fi % 3]
			1: fcol = [Color("ffd23f"), Color("ff9f6b"), Color("ffffff")][fi % 3]
			2: fcol = Color("ff8fb1")
			_: fcol = Color("c9a8ff")
		var fsw := _wind(fx0) * 0.7
		draw_line(Vector2(fx0, fy0 + 2.0), Vector2(fx0 + fsw * 0.5, fy0 - 16.0), stem_col, 3.0, true)
		draw_circle(Vector2(fx0 + fsw, fy0 - 19.0), 6.0, fcol)
		draw_circle(Vector2(fx0 + fsw, fy0 - 19.0), 2.5, Color("ffe066"))


func _draw_obstacles(left: float) -> void:
	for o in OBSTACLES:
		var ox: float = o["x"]
		if ox < left - 150.0 or ox > left + 1430.0:
			continue
		var w: float = o["w"]
		var h: float = float(o["h"]) + 8.0
		var gy := terrain_y(ox) + 8.0
		_obj_shadow(ox, w * 0.7)
		if str(o["t"]) == "rock":
			var pts := PackedVector2Array([
				Vector2(ox - w * 0.5, gy), Vector2(ox - w * 0.5 + 4.0, gy - h * 0.5),
				Vector2(ox - w * 0.25, gy - h * 0.9), Vector2(ox + w * 0.08, gy - h),
				Vector2(ox + w * 0.36, gy - h * 0.78), Vector2(ox + w * 0.5, gy - h * 0.34),
				Vector2(ox + w * 0.5, gy)])
			draw_colored_polygon(pts, Color("8d8fa3"))
			draw_colored_polygon(PackedVector2Array([pts[1], pts[2], pts[3], Vector2(ox - w * 0.05, gy - h * 0.55)]), Color("b9bbcc"))
			var outline := PackedVector2Array(pts)
			outline.append(pts[0])
			draw_polyline(outline, Color("565873"), 4.0, true)
		else:
			var body := Rect2(ox - w * 0.5, gy - h, w, h)
			draw_rect(body, Color("a8692f"))
			draw_rect(Rect2(body.position.x, body.position.y, w * 0.28, h), Color("c98a4b"))
			draw_rect(body, Color("5b3418"), false, 4.0)
			for ky in [0.35, 0.68]:
				draw_line(Vector2(body.position.x + 4.0, gy - h * ky), Vector2(body.end.x - 4.0, gy - h * ky), Color("7a4720"), 2.0)
			draw_set_transform(Vector2(ox, gy - h), 0.0, Vector2(1.0, 0.34))
			draw_circle(Vector2.ZERO, w * 0.5, Color("5b3418"))
			draw_circle(Vector2.ZERO, w * 0.5 - 4.0, Color("e0b078"))
			draw_arc(Vector2.ZERO, w * 0.28, 0.0, TAU, 20, Color("a8692f"), 3.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _obj_shadow(x: float, w: float) -> void:
	draw_set_transform(Vector2(x, GROUND_TOP + 6.0 - hill_h(x)), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, w * 1.15, Color(0, 0, 0, 0.10))
	draw_circle(Vector2.ZERO, w * 0.85, Color(0, 0, 0, 0.14))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _deco_village() -> void:
	# Pagar kayu dan semak bunga di sepanjang jalan (gaya sama dengan gambar latar desa).
	# Rumah, kincir angin, dan kios sudah ada di gambar latar.
	var xs: Array = []
	var vx := 130.0
	while vx < WORLD_W - 100.0:
		xs.append(vx)
		vx += 400.0
	for i in xs.size():
		var x: float = xs[i]
		if i % 2 == 0:
			_fence(x, 4)
			_bush(x + 120.0, 0.8, i * 2 + 1)
		else:
			_bush(x, 1.15, i * 2)
			_fence(x + 130.0, 3)


func _fence(x: float, n: int) -> void:
	var base := GROUND_TOP - 2.0 - hill_h(x)
	var pw := 26.0
	var gap := 10.0
	var h := 76.0
	var total := n * pw + (n - 1) * gap
	var x0 := x - total / 2.0
	var wood := Color("d98f4e")
	var dark := Color("9a5a28")
	var light := Color("f4bb7c")
	_obj_shadow(x, total * 0.5)
	for r in [20.0, 52.0]:
		var ry: float = base - r - 9.0
		draw_rect(Rect2(x0 - 8.0, ry, total + 16.0, 14.0), dark)
		draw_rect(Rect2(x0 - 8.0, ry, total + 16.0, 11.0), wood)
		draw_rect(Rect2(x0 - 8.0, ry, total + 16.0, 3.0), light)
	for k in n:
		var px := x0 + k * (pw + gap)
		draw_colored_polygon(PackedVector2Array([
			Vector2(px, base), Vector2(px, base - h + 10.0), Vector2(px + pw / 2.0, base - h),
			Vector2(px + pw, base - h + 10.0), Vector2(px + pw, base)]), dark)
		draw_colored_polygon(PackedVector2Array([
			Vector2(px + 2.0, base), Vector2(px + 2.0, base - h + 12.0), Vector2(px + pw / 2.0, base - h + 4.0),
			Vector2(px + pw - 2.0, base - h + 12.0), Vector2(px + pw - 2.0, base)]), wood)
		draw_rect(Rect2(px + 4.0, base - h + 16.0, 4.0, h - 24.0), Color(light.r, light.g, light.b, 0.55))
		draw_circle(Vector2(px + pw / 2.0, base - h + 28.0), 2.5, dark)


func _bush(x: float, s: float, seed_i: int) -> void:
	var base := GROUND_TOP - 4.0 - hill_h(x)
	_obj_shadow(x, 44.0 * s)
	var blobs := [Vector3(-28, -16, 22), Vector3(0, -28, 28), Vector3(28, -16, 22), Vector3(-10, -12, 21), Vector3(14, -10, 21)]
	for b in blobs:
		draw_circle(Vector2(x + b.x * s, base + b.y * s), b.z * s, Color("2a8f37"))
	for b in blobs:
		draw_circle(Vector2(x + b.x * s - 3.0 * s, base + b.y * s - 4.0 * s), b.z * s * 0.82, Color("45b948"))
	for b in blobs:
		draw_circle(Vector2(x + b.x * s - 7.0 * s, base + b.y * s - 9.0 * s), b.z * s * 0.38, Color("86e063"))
	for k in 4:
		var hf := _hash(seed_i * 17 + k * 5 + 2)
		var fp := Vector2(x + (k - 1.5) * 18.0 * s + hf * 6.0, base - (24.0 + float(k % 2) * 16.0) * s)
		for a in 5:
			draw_circle(fp + Vector2.from_angle(a * TAU / 5.0) * 4.6 * s, 3.7 * s, Color.WHITE)
		draw_circle(fp, 3.0 * s, Color("ffd23f"))


func _deco_island(left: float, with_sea: bool = true) -> void:
	# Laut: gradasi tenang, garis ombak diam (dilewati jika latar gambar sudah memuat laut)
	if with_sea:
		UIKit.draw_gradient(self, Rect2(left, 400, 1280, 180), Color("37c4ff"), Color("0a8fd8"))
		for k in 16:
			var wx := left + fposmod(k * 90.0 - left, 1440.0)
			var wy := 440.0 + (k % 3) * 36.0
			draw_line(Vector2(wx, wy), Vector2(wx + 44, wy), Color(1, 1, 1, 0.45), 4.0, true)
		for bx in [620.0, 1520.0]:
			Art.draw_fit(self, "island", Vector2(bx, 500.0), 150.0)
	for i in int(WORLD_W / 300.0) + 1:
		var x := 170.0 + i * 300.0
		_obj_shadow(x, 80.0)
		var sway := 0.0
		if fx_on:
			sway = sin(_t * 1.1 + float(i) * 1.7) * 0.022 + sin(_t * 2.3 + float(i)) * 0.008
		draw_set_transform(Vector2(x, GROUND_TOP - 2.0 - hill_h(x)), sway, Vector2.ONE)
		Art.draw_fit(self, "palm", Vector2.ZERO, 240.0 + 30.0 * float(posmod(i * 3, 3)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _deco_castle() -> void:
	for cxp in [300.0, 1050.0, 1800.0, 2550.0, 3300.0, 4050.0, 4800.0, 5550.0, 6300.0]:
		_obj_shadow(cxp, 160.0)
		Art.draw_fit(self, "castle_big", Vector2(cxp, GROUND_TOP - 2.0 - hill_h(cxp)), 400.0)
	for i in int(WORLD_W / 200.0) + 1:
		var tx2 := 160.0 + i * 200.0
		var gy := GROUND_Y - hill_h(tx2)
		draw_rect(Rect2(tx2 - 4, gy - 70, 8, 74), Color("4a4568"))
		var fl := 0.0
		if fx_on:
			fl = sin(_t * 9.0 + float(i) * 1.7) * 0.5 + sin(_t * 15.0 + float(i) * 2.9) * 0.5
			# lidah api kecil dan percikan yang naik
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx2 - 8.0, gy - 86.0), Vector2(tx2 + fl * 3.0, gy - 112.0 - fl * 4.0),
				Vector2(tx2 + 8.0, gy - 86.0)]), Color(1.0, 0.62, 0.11, 0.85))
			var sp := fposmod(_t * 0.9 + float(i) * 0.37, 1.0)
			draw_circle(Vector2(tx2 + sin(sp * 9.0 + float(i)) * 6.0, gy - 112.0 - sp * 36.0), 2.2, Color(1.0, 0.85, 0.4, (1.0 - sp) * 0.9))
		draw_circle(Vector2(tx2, gy - 84), 17.0 + fl * 3.0, Color(1.0, 0.62, 0.11, 0.22 + fl * 0.05))
		draw_circle(Vector2(tx2, gy - 84), 11.0 + fl * 1.2, Color("ff9f1c"))
		draw_circle(Vector2(tx2, gy - 84), 6.0 + fl * 0.8, Color("ffe066"))


func _draw_portal() -> void:
	_draw_coins()
	var open := GameState.stars_in_region(idx) >= GameState.CHALLENGES_PER_REGION
	var x := PORTAL_X
	var gy := GROUND_Y - hill_h(x)
	_obj_shadow(x, 85.0)
	if open:
		# cahaya di sekitar pintu (berdenyut pelan jika animasi nyala)
		var pulse := 0.0
		if fx_on:
			pulse = 0.5 + 0.5 * sin(_t * 2.2)
		draw_circle(Vector2(x, gy - 100.0), 150.0 + pulse * 14.0, Color(1, 0.9, 0.4, 0.08 + pulse * 0.05))
		draw_circle(Vector2(x, gy - 100.0), 110.0 + pulse * 8.0, Color(1, 0.9, 0.4, 0.10 + pulse * 0.05))
	Art.draw_fit(self, "door", Vector2(x, gy + 8.0), 230.0, Color.WHITE if open else Color(0.5, 0.5, 0.58))
	if open:
		var bob := 0.0
		if fx_on:
			bob = sin(_t * 2.6) * 4.0
			for k in 4:
				var ang := _t * 0.9 + float(k) * TAU / 4.0
				var sp := Vector2(x, gy - 130.0) + Vector2(cos(ang) * 105.0, sin(ang) * 80.0)
				FX.sparkle(self, sp, 5.0 + 4.0 * (0.5 + 0.5 * sin(_t * 3.0 + float(k) * 1.6)), Color(1, 0.95, 0.6, 0.9))
		Art.draw_fit(self, "star", Vector2(x, gy - 236.0 + bob), 68.0)
	else:
		draw_arc(Vector2(x, gy - 130), 22, PI, TAU, 14, Color("b0b3c7"), 7.0)
		draw_rect(Rect2(x - 32, gy - 130, 64, 52), Color("ffb703"))
		draw_circle(Vector2(x, gy - 104), 8, Color("6d4c41"))
