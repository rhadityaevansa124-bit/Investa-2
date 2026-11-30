extends Node
## Autoload: data wilayah, progres, pengaturan, dan penyimpanan.

signal progress_changed

const SAVE_PATH := "user://investakidz_save.cfg"
const CHALLENGES_PER_REGION := 5
const QUIZ_ROUNDS := 3  # jumlah soal per teman setelah mini game

var regions: Array = [
	{
		"id": "hutan", "icon": "icon_hutan", "name": "Hutan Angka", "symbol": "+", "op": "add",
		"desc": "Kenali angka dan belajar penjumlahan bersama teman-teman hutan.",
		"item": "apel", "item_color": Color("ff4d4d"),
		"sky_top": Color("6fd6ff"), "sky_bottom": Color("eafbd6"),
		"ground": Color("6bbf3b"), "ground_top": Color("8fe05a"),
		"accent": Color("3ddc84"),
		"bg": "res://assets/bg_hutan.png",
	},
	{
		"id": "desa", "icon": "icon_desa", "name": "Desa Pengurangan", "symbol": "-", "op": "sub",
		"desc": "Bantu penduduk desa menghitung sisa kue yang dimakan.",
		"item": "kue", "item_color": Color("ff9f1c"),
		"sky_top": Color("8fd3ff"), "sky_bottom": Color("fff1c9"),
		"ground": Color("62c52f"), "ground_top": Color("8ee04a"),
		"accent": Color("ff9f1c"),
		"bg": "res://assets/bg_desa.png",
	},
	{
		"id": "pulau", "icon": "icon_pulau", "name": "Pulau Perkalian", "symbol": "×", "op": "mul",
		"desc": "Hitung kerang dalam kelompok untuk belajar perkalian.",
		"item": "kerang", "item_color": Color("ff8fb1"),
		"sky_top": Color("4dc9ff"), "sky_bottom": Color("d8f6ff"),
		"ground": Color("f1cf7a"), "ground_top": Color("f8e3a3"),
		"accent": Color("00b7d4"),
		"bg": "res://assets/bg_pulau.png",
	},
	{
		"id": "kastil", "icon": "icon_kastil", "name": "Kastil Pembagian", "symbol": "÷", "op": "div",
		"desc": "Bagi permata secara merata ke dalam kotak harta karun.",
		"item": "permata", "item_color": Color("ff4fa3"),
		"sky_top": Color("3b2f7a"), "sky_bottom": Color("b78cff"),
		"ground": Color("77759a"), "ground_top": Color("9a98bd"),
		"accent": Color("8e6bff"),
		"bg": "res://assets/bg_kastil.png",
	},
]

var current_region := 0
var music_on := true
var sfx_on := true
var voice_on := true  # suara pemandu (ucapan)
var fx_on := true     # animasi latar wilayah (matikan jika perangkat terasa berat)
var volume := 0.7
var total_correct := 0
var total_wrong := 0
var solved := {}  # id wilayah -> Array indeks tantangan selesai
var done := {}    # id wilayah -> bool (gerbang sudah dilewati)
var coins := 0
var coins_spent := 0   # koin yang sudah dibelanjakan di Toko (agar 'Koin terkumpul' tetap benar)
var coin_taken := {}  # id wilayah -> Array id koin yang sudah diambil
var adventures_won := 0     # berapa kali petualangan sampai tamat (layar ending)
var ending_counted := false # ending kali ini sudah dihitung (agar tidak dobel)

# Kemampuan per operasi (add/sub/mul/div), dipakai untuk menyesuaikan tingkat kesulitan soal.
const SKILL_WINDOW := 8     # berapa soal terakhir yang dihitung
const SKILL_MIN_SAMPLES := 4
var skill_recent := {}      # op -> Array[bool]  benar pada percobaan PERTAMA (soal terakhir saja)
var skill_correct := {}     # op -> total soal benar pada percobaan pertama
var skill_total := {}       # op -> total soal yang dikerjakan

# ---------- Cerita & pembangunan (The Lost Kingdom) ----------
# Hutan Angka: misi perbaiki jembatan. Tiap bagian jembatan = soal penjumlahan [a, b] -> butuh a + b kayu.
const BRIDGE_SEGMENTS := [[1, 1], [2, 1], [2, 2], [1, 2]]  # total 12 kayu
var story_intro_seen := false
var bridge_quest := false       # Paman Jelajah sudah menjelaskan misi
var wood := 0                   # kayu di tangan
var wood_taken: Array = []      # id tumpukan kayu yang sudah diambil
var bridge_segments := 0        # jumlah bagian jembatan yang sudah terpasang
var bridge_built := false
var missions: Dictionary = {}   # progres misi wilayah lain: {id_wilayah: {kunci: nilai}} (Desa, Pulau, Kastil)
var clues: Array = []           # id wilayah yang petunjuk kristalnya sudah ditemukan


func _ready() -> void:
	_setup_inputs()
	for r in regions:
		solved[r["id"]] = []
		done[r["id"]] = false
		coin_taken[r["id"]] = []
		_init_skill(str(r["op"]))
	load_game()


func _setup_inputs() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("interact", [KEY_E, KEY_ENTER])
	_add_action("jump", [KEY_SPACE, KEY_W, KEY_UP])  # Spasi = loncat


func _add_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


# ---------- Progres ----------
func stars_in_region(i: int) -> int:
	return (solved[regions[i]["id"]] as Array).size()


func total_stars() -> int:
	var t := 0
	for i in regions.size():
		t += stars_in_region(i)
	return t


func max_stars() -> int:
	return regions.size() * CHALLENGES_PER_REGION


func is_solved(region_i: int, npc_i: int) -> bool:
	return (solved[regions[region_i]["id"]] as Array).has(npc_i)


func mark_solved(region_i: int, npc_i: int) -> void:
	var arr: Array = solved[regions[region_i]["id"]]
	if not arr.has(npc_i):
		arr.append(npc_i)
	save_game()
	progress_changed.emit()


func is_done(i: int) -> bool:
	return done[regions[i]["id"]]


func all_regions_completed() -> bool:
	for i in regions.size():
		if not is_done(i):
			return false
	return true


func complete_region(i: int) -> void:
	done[regions[i]["id"]] = true
	save_game()
	progress_changed.emit()


func is_unlocked(i: int) -> bool:
	return i == 0 or is_done(i - 1)


func add_coins(n: int) -> void:
	coins += n
	save_game()
	progress_changed.emit()


func is_coin_taken(region_i: int, coin_id: int) -> bool:
	return (coin_taken[regions[region_i]["id"]] as Array).has(coin_id)


func take_coin(region_i: int, coin_id: int) -> void:
	var arr: Array = coin_taken[regions[region_i]["id"]]
	if not arr.has(coin_id):
		arr.append(coin_id)
		coins += 1
		save_game()
		progress_changed.emit()


func _init_skill(op: String) -> void:
	skill_recent[op] = []
	skill_correct[op] = 0
	skill_total[op] = 0


## Catat hasil satu soal: benar pada percobaan pertama atau tidak.
func record_attempt(op: String, first_try_correct: bool) -> void:
	if not skill_recent.has(op):
		_init_skill(op)
	var arr: Array = skill_recent[op]
	arr.append(first_try_correct)
	while arr.size() > SKILL_WINDOW:
		arr.pop_front()
	skill_total[op] = int(skill_total[op]) + 1
	if first_try_correct:
		skill_correct[op] = int(skill_correct[op]) + 1
	save_game()


## Persentase benar pada percobaan pertama di soal-soal terakhir (-1 jika belum cukup data).
func recent_accuracy(op: String) -> int:
	var arr: Array = skill_recent.get(op, [])
	if arr.size() < SKILL_MIN_SAMPLES:
		return -1
	var ok := 0
	for v in arr:
		if v:
			ok += 1
	return int(round(100.0 * float(ok) / float(arr.size())))


## Penyesuaian level soal untuk operasi ini: +1 jika anak lancar, -1 jika sering salah, selain itu 0.
func level_bonus(op: String) -> int:
	var acc := recent_accuracy(op)
	if acc < 0:
		return 0
	if acc >= 88:
		return 1
	if acc <= 50:
		return -1
	return 0


func record_answer(correct: bool) -> void:
	if correct:
		total_correct += 1
	else:
		total_wrong += 1
	save_game()


func rank_title() -> String:
	var s := total_stars()
	if s >= 20:
		return "Master Matematika"
	if s >= 15:
		return "Pahlawan Angka"
	if s >= 10:
		return "Jagoan Matematika"
	if s >= 5:
		return "Petualang Cilik"
	return "Penjelajah Baru"


## Dipanggil layar ending: catat tamat sekali per petualangan. Mengembalikan nomor tamat.
func register_ending() -> int:
	if not ending_counted:
		ending_counted = true
		adventures_won += 1
		save_game()
	return adventures_won


## Tombol "Main Lagi": ulang petualangan dari wilayah pertama.
## Bintang, gerbang, dan koin di jalan dikembalikan; total koin & statistik jawaban tetap disimpan.
func start_new_adventure() -> void:
	for r in regions:
		solved[r["id"]] = []
		done[r["id"]] = false
		coin_taken[r["id"]] = []
	current_region = 0
	ending_counted = false
	_reset_story()
	save_game()
	progress_changed.emit()


## Persentase jawaban benar (0-100). Nol jika belum ada jawaban.
func accuracy_percent() -> int:
	var n := total_correct + total_wrong
	if n <= 0:
		return 0
	return int(round(100.0 * float(total_correct) / float(n)))


func reset_progress() -> void:
	for r in regions:
		solved[r["id"]] = []
		done[r["id"]] = false
		coin_taken[r["id"]] = []
	total_correct = 0
	total_wrong = 0
	coins = 0
	adventures_won = 0
	ending_counted = false
	_reset_story()
	_reset_shop()
	for r in regions:
		_init_skill(str(r["op"]))
	save_game()
	progress_changed.emit()


# ---------- Toko Koin ----------
var shop_owned: Array = ["skin_boy"]   # id barang yang sudah dibeli
var shop_skin := "boy"                 # karakter yang dipakai
var shop_equipped := {}                # slot -> id aksesoris yang dipakai


func total_coins_earned() -> int:
	return coins + coins_spent


func owns_item(id: String) -> bool:
	return shop_owned.has(id)


## Beli barang memakai koin. Mengembalikan true jika berhasil.
func buy_item(id: String, price: int) -> bool:
	if shop_owned.has(id) or coins < price:
		return false
	coins -= price
	coins_spent += price
	shop_owned.append(id)
	save_game()
	progress_changed.emit()
	return true


func set_skin(skin: String) -> void:
	shop_skin = skin
	save_game()
	progress_changed.emit()


## id kosong = lepas aksesoris pada slot itu.
func equip_item(slot: String, id: String) -> void:
	if id == "":
		shop_equipped.erase(slot)
	else:
		shop_equipped[slot] = id
	save_game()
	progress_changed.emit()


func _reset_shop() -> void:
	coins_spent = 0
	shop_owned = ["skin_boy"]
	shop_skin = "boy"
	shop_equipped = {}


# ---------- Cerita & pembangunan ----------
## Jembatan dianggap beres jika sudah dibangun, atau Hutan Angka sudah pernah tamat (progres lama).
func bridge_ok() -> bool:
	return bridge_built or is_done(0)


func bridge_segment_need(i: int) -> int:
	return int(BRIDGE_SEGMENTS[i][0]) + int(BRIDGE_SEGMENTS[i][1])


func bridge_total_wood() -> int:
	var t := 0
	for i in BRIDGE_SEGMENTS.size():
		t += bridge_segment_need(i)
	return t


## Sisa kayu yang masih dibutuhkan untuk bagian yang belum terpasang.
func bridge_remaining_wood() -> int:
	var t := 0
	for i in range(bridge_segments, BRIDGE_SEGMENTS.size()):
		t += bridge_segment_need(i)
	return t


func is_wood_taken(id: int) -> bool:
	return wood_taken.has(id)


func take_wood(id: int, n: int) -> void:
	if wood_taken.has(id):
		return
	wood_taken.append(id)
	wood += n
	save_game()
	progress_changed.emit()


## Pasang bagian jembatan berikutnya memakai kayu di tangan. Mengembalikan true jika berhasil.
func place_bridge_segment() -> bool:
	if bridge_segments >= BRIDGE_SEGMENTS.size():
		return false
	var need := bridge_segment_need(bridge_segments)
	if wood < need:
		return false
	wood -= need
	bridge_segments += 1
	if bridge_segments >= BRIDGE_SEGMENTS.size():
		bridge_built = true
	save_game()
	progress_changed.emit()
	return true


func mark_intro_seen() -> void:
	story_intro_seen = true
	save_game()


func start_bridge_quest() -> void:
	bridge_quest = true
	save_game()


## Data progres misi satu wilayah (dibuat kosong jika belum ada). Ubah isinya lalu panggil save_mission().
func mission(region_id: String) -> Dictionary:
	if not missions.has(region_id):
		missions[region_id] = {}
	return missions[region_id]


func save_mission() -> void:
	save_game()
	progress_changed.emit()


func add_clue(region_id: String) -> void:
	if not clues.has(region_id):
		clues.append(region_id)
		save_game()


func _reset_story() -> void:
	story_intro_seen = false
	bridge_quest = false
	wood = 0
	wood_taken = []
	bridge_segments = 0
	bridge_built = false
	missions = {}
	clues = []


# ---------- Simpan / Muat ----------
func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "music_on", music_on)
	cfg.set_value("settings", "sfx_on", sfx_on)
	cfg.set_value("settings", "voice_on", voice_on)
	cfg.set_value("settings", "fx_on", fx_on)
	cfg.set_value("settings", "volume", volume)
	cfg.set_value("stats", "correct", total_correct)
	cfg.set_value("stats", "wrong", total_wrong)
	cfg.set_value("stats", "coins", coins)
	cfg.set_value("stats", "adventures_won", adventures_won)
	for r in regions:
		var op := str(r["op"])
		cfg.set_value("skill", "recent_" + op, skill_recent.get(op, []))
		cfg.set_value("skill", "correct_" + op, skill_correct.get(op, 0))
		cfg.set_value("skill", "total_" + op, skill_total.get(op, 0))
	for r in regions:
		cfg.set_value("solved", r["id"], solved[r["id"]])
		cfg.set_value("done", r["id"], done[r["id"]])
		cfg.set_value("coin_taken", r["id"], coin_taken[r["id"]])
	cfg.set_value("story", "intro_seen", story_intro_seen)
	cfg.set_value("story", "bridge_quest", bridge_quest)
	cfg.set_value("story", "wood", wood)
	cfg.set_value("story", "wood_taken", wood_taken)
	cfg.set_value("story", "bridge_segments", bridge_segments)
	cfg.set_value("story", "bridge_built", bridge_built)
	cfg.set_value("story", "clues", clues)
	cfg.set_value("story", "missions", missions)
	cfg.set_value("shop", "owned", shop_owned)
	cfg.set_value("shop", "skin", shop_skin)
	cfg.set_value("shop", "equipped", shop_equipped)
	cfg.set_value("shop", "coins_spent", coins_spent)
	cfg.save(SAVE_PATH)


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	music_on = cfg.get_value("settings", "music_on", true)
	sfx_on = cfg.get_value("settings", "sfx_on", true)
	voice_on = cfg.get_value("settings", "voice_on", true)
	fx_on = cfg.get_value("settings", "fx_on", true)
	volume = cfg.get_value("settings", "volume", 0.7)
	total_correct = cfg.get_value("stats", "correct", 0)
	total_wrong = cfg.get_value("stats", "wrong", 0)
	coins = cfg.get_value("stats", "coins", 0)
	adventures_won = cfg.get_value("stats", "adventures_won", 0)
	for r in regions:
		var op := str(r["op"])
		skill_recent[op] = cfg.get_value("skill", "recent_" + op, [])
		skill_correct[op] = int(cfg.get_value("skill", "correct_" + op, 0))
		skill_total[op] = int(cfg.get_value("skill", "total_" + op, 0))
	for r in regions:
		var arr: Array = cfg.get_value("solved", r["id"], [])
		solved[r["id"]] = arr
		done[r["id"]] = bool(cfg.get_value("done", r["id"], false))
		coin_taken[r["id"]] = cfg.get_value("coin_taken", r["id"], [])
	# Save lama tidak punya section [story]: semua nilai memakai bawaan, progres lama tetap utuh.
	# Toko Koin (save lama tidak punya section [shop] -> nilai bawaan)
	shop_owned = cfg.get_value("shop", "owned", ["skin_boy"])
	shop_skin = str(cfg.get_value("shop", "skin", "boy"))
	shop_equipped = cfg.get_value("shop", "equipped", {})
	coins_spent = int(cfg.get_value("shop", "coins_spent", 0))
	story_intro_seen = bool(cfg.get_value("story", "intro_seen", false))
	bridge_quest = bool(cfg.get_value("story", "bridge_quest", false))
	wood = int(cfg.get_value("story", "wood", 0))
	wood_taken = cfg.get_value("story", "wood_taken", [])
	bridge_segments = int(cfg.get_value("story", "bridge_segments", 0))
	bridge_built = bool(cfg.get_value("story", "bridge_built", false))
	clues = cfg.get_value("story", "clues", [])
	missions = cfg.get_value("story", "missions", {})
