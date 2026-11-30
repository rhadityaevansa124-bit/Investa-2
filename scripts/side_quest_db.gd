extends RefCounted
## Data misi sampingan (Side Quest). SEMUA isi misi ada di tabel QUESTS di bawah ini.
## Menambah NPC / misi baru cukup menambah satu entri di QUESTS (lihat README).
##
## Kunci entri:
##   id          kunci unik (dipakai untuk menyimpan progres)
##   region      id wilayah di GameState.regions: hutan / desa / pulau / kastil
##   x           posisi NPC di dunia (px). Pakai titik tengah celah NPC utama: 620 / 1020 / 1420 / 1820
##               (NPC utama di 420, 820, 1220, 1620, 2000; gerbang 2270). Koin di sekitarnya otomatis jadi lengkungan di atas NPC.
##               Hiasan (props) jangan melebar lebih dari sekitar 130 px dari x agar tidak menyentuh NPC utama.
##   npc_name    nama yang tampil di dialog dan papan nama
##   tex         gambar NPC di assets/sidequest/ (tanpa .png), h = tinggi gambar (px)
##   portrait    gambar potret bulat di dialog (tanpa .png)
##   props       hiasan di sekitar NPC: [{"tex": nama, "dx": geser x, "h": tinggi}]
##   dialog      ucapan NPC saat menawarkan misi
##   mission     deskripsi singkat misi
##   thanks      ucapan selamat saat misi selesai
##   done_text   ucapan jika pemain mengajak bicara lagi setelah misi selesai
##   op          add / sub / mul / div (hanya untuk ilustrasi benda & kalimat soal)
##   item        nama benda di kalimat soal
##   questions   daftar [a, b]; sekarang HANYA jumlahnya yang dipakai (= jumlah soal). Angka dibuat acak oleh QuizGenerator.
##   reward      jumlah koin hadiah

const REWARD := 20
const TEX_DIR := "res://assets/sidequest/"

static var _cache := {}

const QUESTS: Array = [
	{
		"id": "hutan_apel", "region": "hutan", "x": 620.0,
		"npc_name": "Penjaga Hutan", "tex": "npc_hutan", "h": 170.0, "portrait": "portrait_hutan",
		"props": [
			{"tex": "apple_tree", "dx": -20.0, "h": 200.0},
			{"tex": "crate_apple", "dx": 85.0, "h": 60.0},
		],
		"dialog": "Aduh! Apel-apelku berjatuhan. Aku kehilangan beberapa apel. Bisakah kamu membantuku mengumpulkannya?",
		"mission": "Selesaikan 3 soal penjumlahan.",
		"thanks": "Hebat! Semua apelku sudah terkumpul. Terima kasih banyak, ini hadiah untukmu!",
		"done_text": "Terima kasih sudah membantuku mengumpulkan apel!",
		"op": "add", "item": "apel",
		"questions": [[2, 3], [4, 1], [3, 5]],
		"reward": 20,
	},
	{
		"id": "desa_roti", "region": "desa", "x": 1020.0,
		"npc_name": "Penjual Roti", "tex": "npc_desa", "h": 170.0, "portrait": "portrait_desa",
		"props": [
			{"tex": "bread_stall", "dx": -45.0, "h": 170.0},
		],
		"dialog": "Aku sedang menghitung roti yang tersisa. Bisa bantu aku?",
		"mission": "Selesaikan 3 soal pengurangan.",
		"thanks": "Wah, hitunganku jadi benar semua! Terima kasih, ini hadiah untukmu!",
		"done_text": "Terima kasih sudah membantu menghitung rotiku!",
		"op": "sub", "item": "roti",
		"questions": [[8, 3], [10, 4], [7, 2]],
		"reward": 20,
	},
	{
		"id": "pulau_kerang", "region": "pulau", "x": 1420.0,
		"npc_name": "Nelayan Pulau", "tex": "npc_pulau", "h": 170.0, "portrait": "portrait_pulau",
		"props": [
			{"tex": "barrel", "dx": -85.0, "h": 60.0},
			{"tex": "crate_shell", "dx": 85.0, "h": 60.0},
		],
		"dialog": "Aku punya beberapa keranjang kerang. Bantu aku menghitung semuanya, ya!",
		"mission": "Selesaikan 3 soal perkalian.",
		"thanks": "Semua kerangku sudah terhitung! Terima kasih, ini hadiah untukmu!",
		"done_text": "Terima kasih sudah membantu menghitung kerangku!",
		"op": "mul", "item": "kerang",
		"questions": [[2, 3], [3, 4], [2, 5]],
		"reward": 20,
	},
	{
		"id": "kastil_permata", "region": "kastil", "x": 1820.0,
		"npc_name": "Penjaga Kastil", "tex": "npc_kastil", "h": 170.0, "portrait": "portrait_kastil",
		"props": [
			{"tex": "gem", "dx": -85.0, "h": 70.0},
			{"tex": "chest", "dx": 85.0, "h": 66.0},
		],
		"dialog": "Aku punya beberapa permata yang harus dibagikan secara merata. Bisa bantu aku?",
		"mission": "Selesaikan 3 soal pembagian.",
		"thanks": "Permatanya terbagi rata! Terima kasih, ini hadiah untukmu!",
		"done_text": "Terima kasih sudah membantu membagi permataku!",
		"op": "div", "item": "permata",
		"questions": [[6, 2], [12, 3], [10, 2]],
		"reward": 20,
	},
]


## Semua misi di satu wilayah (Array of Dictionary). Kosong jika tidak ada.
static func for_region(region_id: String) -> Array:
	var out: Array = []
	for q in QUESTS:
		if str(q["region"]) == region_id:
			out.append(q)
	return out


## Gambar dari assets/sidequest/. Jika file belum diimpor Godot, coba muat langsung dari disk.
static func tex(n: String) -> Texture2D:
	if not _cache.has(n):
		var p := TEX_DIR + n + ".png"
		var t: Texture2D = null
		if ResourceLoader.exists(p):
			t = load(p)
		elif FileAccess.file_exists(p):
			var img := Image.load_from_file(p)
			if img != null and not img.is_empty():
				t = ImageTexture.create_from_image(img)
		_cache[n] = t
	return _cache[n]


## Susun satu soal misi. Angka dan jenis soal DIBUAT ACAK tiap kali (lewat QuizGenerator), jadi misi
## yang diulang tidak lagi berisi soal yang sama. Tema (op, item) tetap mengikuti NPC-nya.
## Soal ke-1 = operasi biasa; soal ke-2 dan ke-3 memakai jenis soal yang lebih bervariasi.
## `level` = tingkat kesulitan (0-4); panel mengisinya dari kemampuan anak (GameState.level_bonus).
const KINDS_MID := ["word", "missing", "pattern"]
const KINDS_LAST := ["truefalse", "compare", "op"]


static func make_question(q: Dictionary, idx: int, level: int = 1) -> Dictionary:
	var kind := "op"
	match idx:
		0:
			kind = "op"
		1:
			kind = str(KINDS_MID.pick_random())
		_:
			kind = str(KINDS_LAST.pick_random())
	return QuizGenerator.make(str(q["op"]), str(q["item"]), level, kind)
