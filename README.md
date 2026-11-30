# INVESTAKIDZ – MATH ADVENTURE (Godot 4.7)

Game edukasi matematika 2D untuk anak. Seluruh antarmuka berbahasa Indonesia.
Aset gambar ada di `assets/` (latar hutan + sprite karakter/objek/ikon di `assets/sprites/`). Logo, musik, dan efek suara dibuat lewat kode.

## Cara menjalankan
1. Buka Godot 4.7, klik **Import**, pilih `project.godot`.
2. Tekan **F5**. Scene utama: `res://scenes/main_menu.tscn`.

## Kontrol
- Jalan: tombol panah / A D, atau tombol panah di layar (mouse/sentuh).
- Loncat: Spasi / W / panah atas, atau tombol LONCAT.
- Interaksi: E / Enter, atau tombol hijau BICARA / MASUK.

## Alur
Menu → Pilih Wilayah → jelajahi → dekati teman bertanda "!" → **mini game berhitung** → **3 soal** (jenis soal bervariasi, lihat "Jenis soal") → dapat bintang.
Sepanjang jalan ada koin emas yang diambil dengan berjalan di dekatnya. Koin juga didapat dari mini game (+3) dan jawaban benar (+2, atau +1 jika sempat salah dulu).

## Mini game (scripts/mini_game.gd)
Dipilih dari nomor teman lewat `GAMES`, isinya mengikuti operasi wilayah, dan makin sulit pada teman berikutnya.
- Hitung Kilat – layar penuh (scripts/flash_game.gd): hitung benda di papan pasir sebelum waktu habis, ketuk tiap benda untuk memberi nomor, lalu pilih jumlahnya (2 ronde).
- Tangkap Apel – layar penuh (scripts/catch_game.gd): tangkap 10 apel dalam 30 detik, hindari batu (-1 apel). Geser keranjang dengan panah / A D, tombol panah di layar (tahan), atau seret di layar. Waktu habis → tombol Coba Lagi.
- Isi / Bagi Kotak – penjumlahan: isi keranjang; pengurangan: ambil beberapa; perkalian: isi kotak; pembagian: bagi rata.
- Pecah Balon – pecahkan balon yang hasilnya sama dengan target.
Untuk mengganti urutan game per teman, ubah `GAMES` di `mini_game.gd`. Jumlah soal setelah mini game: `QUIZ_ROUNDS` di `game_state.gd`.
Setelah 5 bintang di satu wilayah, gerbang di ujung kanan terbuka. Masuk gerbang untuk membuka wilayah berikutnya.
Progres, pengaturan, dan statistik tersimpan otomatis di `user://investakidz_save.cfg`.

## Struktur
scripts/
- game_state.gd – autoload: data 4 wilayah, progres, simpan/muat
- audio_manager.gd – autoload: musik & sfx prosedural
- quiz_generator.gd – SATU generator soal (+, -, ×, ÷) untuk semua wilayah
- region.gd – SATU scene wilayah, tampilan berbeda per wilayah (data di game_state.gd)
- mini_game.gd – 4 mini game berhitung (scenes/mini_game.tscn)
- quiz_panel.gd, items_display.gd – panel kuis multi-soal & ilustrasi benda (dipakai ulang)
- player.gd, npc.gd – karakter utama & teman
- art.gd – pemuat & penggambar sprite
- ui_kit.gd, icon.gd, logo.gd, sky_background.gd – helper UI & gambar
- main_menu.gd, region_select.gd, settings.gd, leaderboard.gd

## Kustomisasi cepat
- Logo asli: simpan sebagai `res://assets/logo.png`, otomatis menggantikan logo gambar-kode.
- Ubah tingkat kesulitan: edit rentang angka di `QuizGenerator._pair()` (`quiz_generator.gd`).
- Jumlah tantangan per wilayah: `NPC_XS` di `region.gd` dan `CHALLENGES_PER_REGION` di `game_state.gd`.
- Wilayah baru: tambah entri di `regions` (game_state.gd) dan fungsi dekor di `region.gd`.

## Tampilan (pembaruan)
- Tanah baru berlapis: pita rumput + helai rumput, tepi bergelombang, lapisan tanah bergradasi, batu kecil, dan vinyet. Tiap wilayah punya gaya sendiri (tanah, jalan batu desa, pasir pulau, bata kastil) di `GROUND_STYLES` pada `region.gd`.
- Semua objek (NPC, rumah, palem, kastil, pintu, bintang) diam di tempat dan punya bayangan lembut.
- Pemain: saat berjalan kedua kaki melangkah bergantian (badan dan kaki digambar terpisah di `player.gd`); saat diam hanya bernapas pelan.

## Latar wilayah
- Tiap wilayah punya latar gambar sendiri di `assets/`: `bg_hutan.png`, `bg_desa.png` (desa kartun: rumah, kincir angin, kios buah — diambil dari gambar referensi), `bg_pulau.png` (laut tropis), `bg_kastil.png` (senja ungu). Dipetakan lewat kunci `"bg"` di `game_state.gd`.
- Latar pulau/kastil dibuat oleh `tools/make_backgrounds.py` (Pillow + numpy) dari sprite yang ada. Ubah warna/penempatan di skrip itu lalu jalankan `python3 tools/make_backgrounds.py`.
- Rumah desa, pohon palem, dan kastil tetap digambar di atas tanah oleh `region.gd`, jadi tidak ikut bergeser seperti latar.
- Saat membuka project pertama kali, tunggu Godot selesai mengimpor gambar baru. Jika gambar belum terimpor, game memakai latar gambar-kode lama sebagai cadangan.

## Tampilan desa (pembaruan)
- `assets/bg_desa.png` kini berasal dari gambar referensi desa (UI, karakter, dan papan soal sudah dihapus). Rumah, kincir angin, dan kios sudah ada di latar, jadi sprite rumah lama tidak digambar lagi di desa.
- `region.gd`: dekorasi desa = pagar kayu (`_fence`) dan semak bunga (`_bush`) yang digambar lewat kode; tanah desa = rumput cerah + jalan pasir dengan batu pijakan abu-abu (`GROUND_STYLES[1]`).
- Warna rumput desa ada di `game_state.gd` (`ground`, `ground_top`).

## Halaman start modern (pembaruan)
- `scripts/main_menu.gd`: halaman start berlapis (latar parallax mengikuti mouse, logo jatuh membal + kilau, karakter bernapas, panel kaca buram, tombol masuk bergantian, transisi zoom + fade).
- `scripts/start_button.gd` (`StartButton`): tombol gradasi dengan animasi hover/tekan dan denyut cahaya.
- `scripts/start_fx.gd` (`StartFX`): awan, berkas cahaya, bokeh, simbol matematika melayang, kilau.
- `shaders/glass.gdshader` dan `shaders/shine.gdshader`.
- Lapisan gambar di `assets/start/` (backdrop, logo, kids, kids_fg) dipisah dari ilustrasi `main_menu_art.png`. Tombol Enter/Spasi juga memulai permainan.

## Suara (pembaruan)
- `scripts/audio_manager.gd` ditulis ulang: penyintesis kecil (`Synth`) membuat semua suara lewat kode, tanpa file audio. Efek suara diputar lewat 8 pemutar sekaligus sehingga bisa tumpang tindih. `play_sfx(nama, pitch, vol_db)`.
- Daftar efek: `click, hover, tick, back, open, close, whoosh, start, toggle_on, toggle_off, talk, coin, correct, wrong, star, win, pop, catch, drop, step`.
- Pemakaian: hover & klik tombol (otomatis di `UIKit.button` dan `MenuHotspot`), Mulai (`start`), buka/tutup panel (`open`/`close`), Kembali (`back`), pindah layar (`whoosh`), sapa teman (`talk`), ambil koin (`coin`), jawaban benar/salah, bintang, selesai mini game/wilayah (`win`), balon pecah (`pop`), tangkap buah (`catch`), taruh/isi kotak (`drop`), langkah kaki (`step`), saklar suara/musik, dan geser volume (nada naik seiring volume).
- Musik latar baru: lagu ceria 8 birama (C - G - Am - F - C - G - F - G, 126 BPM) dengan melodi, bass memantul, akor "pah", kick, snare, dan hi-hat. Dibuat di thread terpisah (1-3 detik pertama setelah game dibuka, musik baru mulai). Ganti tempo di `MUSIC_BPM`, progresi akor di `roots/fifths/triads`, melodi di `mel` pada `_compose_music()`.
- Mengubah jeda antar suara yang sering berbunyi (hover, langkah): `MIN_GAP`.

## Musik petualangan & suara pemandu (pembaruan)
- Musik latar diganti: tema petualangan 12 birama (D, 132 BPM) - fanfare terompet, bass berlari, drum berbaris dengan gulungan snare/tom + simbal, pad megah, dan arpeggio lonceng di bagian tengah. Dibuat di thread (sekitar 2-5 detik setelah game dibuka). Atur di `_compose_music()` (`MUSIC_BPM`, `prog`, `chords`, `mel`).
- Suara pemandu: `AudioManager.speak("kalimat", interrupt)` memakai text-to-speech bawaan perangkat (`DisplayServer.tts_*`) dengan suara bahasa Indonesia. Musik otomatis mengecil saat berbicara. `speak_once(kunci, kalimat)` untuk ucapan sekali per sesi, `stop_speech()` untuk menghentikan.
- Ucapan yang sudah dipasang: sambutan di menu, "Pilih wilayah petualanganmu!", sambutan tiap wilayah, petunjuk tiap mini game, "Ayo selesaikan soal ini!" + soal dibacakan, pujian/semangat saat benar/salah, gerbang terkunci/terbuka, wilayah selesai.
- Pengaturan > "Suara Pemandu" untuk menyalakan/mematikan (disimpan di `voice_on`). Jika perangkat belum punya suara bahasa Indonesia, tombolnya menampilkan "TIDAK ADA" dan game tetap berjalan tanpa ucapan.

## Jika game langsung menutup sendiri (force close)
- Efek suara dan musik kini dibuat seluruhnya di thread latar (prioritas rendah); suara baru aktif beberapa detik setelah game dibuka. Log `[Audio] ...` di panel Output menunjukkan kemajuannya.
- Suara pemandu (TTS) dimatikan bawaannya lewat `ENABLE_VOICE := false` di `scripts/audio_manager.gd`; ubah ke `true` untuk mencoba (lihat log `[TTS] ...`).

## Mini game Tangkap Apel (pembaruan)
- `scripts/catch_game.gd` (`CatchGame`): tampilan layar penuh sesuai desain referensi (papan judul, timer 30 detik, skor 0/10, tombol rumah, tombol panah). Dipasang oleh `MiniGame._setup_catch()`; kemenangan memanggil `_win()` (+3 koin) seperti mini game lain.
- Aset di `assets/catch/` (dipotong dari gambar referensi, teks bawaan dihapus agar bisa dinamis): `bg_catch.jpg` (latar bersih tanpa apel/batu/UI), `apple`, `rock1`, `rock2`, `basket`, `home`, `timer`, `score`, `title`, `banner`, `left`, `right`, `spark_l`, `spark_r`. Font: `assets/fonts/Poppins-Bold.ttf`.
- Atur kesulitan di konstanta atas `catch_game.gd` (`GOAL`, `TIME_LIMIT`, kecepatan di `_spawn()`, peluang batu `0.24`). Makin jauh teman (level), makin cepat benda jatuh.
- Saat pertama membuka project, tunggu Godot mengimpor gambar & font baru di `assets/catch/` dan `assets/fonts/`.

## Mini game Hitung Kilat (pembaruan)
- `scripts/flash_game.gd` (`FlashGame`): tampilan layar penuh sesuai desain referensi (papan judul, timer, bintang & koin, papan pasir, tombol Peta / Sudah Hitung / Tutup). Dipasang oleh `MiniGame._setup_flash()`; kemenangan memanggil `_win()` (+3 koin) seperti mini game lain.
- Aset di `assets/flash/` (dipotong dari gambar referensi oleh `tools/make_flash_assets.py <gambar_referensi.png>`): `bg_flash.jpg` (latar bersih tanpa kerang, teks dinamis, dan tombol panah/BICARA), `shell.png`, `btn_peta`, `btn_cek`, `btn_tutup`.
- Benda memakai gambar sesuai wilayah: kerang (`shell.png`), apel (`assets/catch/apple.png`); kue & permata digambar lewat kode berwarna wilayah.
- Alur: benda muncul + waktu mundur (8 detik + level) -> "Sudah Hitung" atau waktu habis -> pilih 1 dari 3 jawaban. Salah -> hitung lagi 6 detik (tanpa hukuman).
- Atur kesulitan: jumlah benda di `_begin_round()`, waktu di `_begin_round()` / `_pick()`, jarak antar benda `MIN_GAP`.

## Popup Pengaturan & Papan Skor (pembaruan)
- Pengaturan dan Papan Skor kini **popup di atas menu utama** (tidak pindah halaman). `scenes/settings.tscn` dan `scenes/leaderboard.tscn` dihapus; popup dibuat dari kode lewat `main_menu.gd` (`_show_popup`).
- `scripts/modal_popup.gd` (`ModalPopup`): dasar popup (latar redup, kartu membulat + bayangan, header berwarna, tombol X, animasi muncul/hilang). Ditutup lewat tombol X, klik di luar kartu, atau Esc.
- `scripts/settings.gd` (`SettingsPopup`): baris ikon + saklar (`scripts/toggle_switch.gd`), slider volume (`scripts/pill_slider.gd`), tombol Hapus Progres (dua langkah) dan Selesai.
- `scripts/leaderboard.gd` (`LeaderboardPopup`): kartu peringkat + bar bintang, kartu 4 wilayah (bintang & status), dan 4 kotak statistik.
- Popup baru otomatis dipakai di menu lain: cukup `add_child(SettingsPopup.new())`.

## Mini game Pecah Balon
Tampilan layar penuh ada di `scripts/pop_game.gd` (dipakai `mini_game.gd`). Aset: `assets/pop/`, dibuat dari gambar referensi dengan `python3 tools/make_pop_assets.py <referensi.png>`.

## Layar Ending (pembaruan)
- `scenes/ending.tscn` kini memakai `scripts/ending.gd` (sebelumnya hanya gambar statis tanpa script, jadi tombol tidak berfungsi). `ending_confetti.gd` lama dihapus, diganti `scripts/ending_fx.gd` (`EndingFX`).
- Gambar `assets/ending_screen.png` dipecah menjadi lapisan di `assets/ending/` oleh `python3 tools/make_ending_assets.py` (butuh `pip install rembg onnxruntime opencv-python pillow numpy`). Lapisan menempel persis di atas gambar asli.
- Animasi: tirai bulat + kilat saat masuk, kamera bernapas + parallax mouse, sinar cahaya, meriam confetti + hujan confetti, kembang api, kilau di banner/piala, anak utama melompat, teman-teman bersorak, simbol matematika melayang. Klik di mana saja = confetti + kembang api.
- Kartu statistik (hitung naik): bintang, koin, akurasi jawaban, jumlah tamat.
- Tombol: **Main Lagi** (konfirmasi dulu, lalu `GameState.start_new_adventure()` dan ke Pilih Wilayah; koin & statistik tetap), **Menu Utama**, tombol musik/suara di kanan atas. Enter/Spasi = Main Lagi, Esc = Menu Utama.
- `GameState`: `register_ending()`, `start_new_adventure()`, `accuracy_percent()`, `adventures_won` (tersimpan).
- Mengikuti Pengaturan: jika animasi latar (`fx_on`) dimatikan, hanya confetti ringan yang tampil.
- Shader baru: `shaders/iris.gdshader` (tirai bulat), `shaders/btn_shine.gdshader` (kilau tombol).

## Kesulitan adaptif & pembahasan soal
- `GameState` melacak kemampuan per operasi: hasil 8 soal terakhir (benar pada percobaan pertama), total soal, dan total benar. Tersimpan di save (`[skill]`).
  `level_bonus(op)`: +1 jika akurasi >= 88%, -1 jika <= 50%, selain itu 0 (minimal 4 soal). Ubah ambangnya di `game_state.gd`.
- `QuizPanel`: level soal = nomor teman + `level_bonus`; jika soal sebelumnya butuh beberapa kali coba, soal berikutnya diturunkan 1 level.
- Salah pertama menampilkan **petunjuk cara berpikir** (`QuizGenerator.hint`), salah kedua menampilkan **pembahasan** (`QuizGenerator.explain`), dan jawaban benar setelah salah menampilkan pembahasan lebih lama.
- Rentang perkalian/pembagian kini terus naik sampai level 4 (perkalian sampai 7x6, pembagian dengan hasil sampai 8). Benda pembagian dibatasi 20 agar panel soal muat di layar 720 px.

## Kapan ending muncul
`region.gd::_complete_region()` hanya membuka `ending.tscn` saat wilayah terakhir yang belum selesai baru saja diselesaikan (semua wilayah menjadi selesai untuk pertama kali). Mengulang wilayah yang sudah pernah selesai hanya menampilkan layar "wilayah selesai" biasa. Untuk melihat ending lagi: tekan Main Lagi di ending (atau reset progres di Pengaturan), lalu selesaikan keempat wilayah.

## Jenis soal & pengecoh (v6)
- `QuizGenerator.make(op, item, level, kind)`; `kind` = `count`, `op`, `missing`, `truefalse` (benar/salah), `pattern` (pola bilangan), `compare` (paling besar/kecil), `word` (soal cerita, ada tema koin).
- `QuizPanel._pick_kind()`: teman pertama mulai dari `count`, sisanya acak tanpa mengulang dalam satu tantangan.
- Pengecoh dibuat di `_error_pool()` dari kesalahan khas anak, bukan angka acak. Tambah kebiasaan salah baru di sana.
- Soal boleh punya kunci `labels` (teks tombol) bila jawabannya bukan angka (Benar/Salah, Bandingkan).
- Side quest memakai generator yang sama (`SQDB.make_question`), jadi angkanya acak tiap kali; tingkat kesulitan mengikuti `GameState.level_bonus`.

## Export (v6)
Lihat `docs/EXPORT.md` (Android APK/AAB dan Web). Riwayat perubahan: `docs/CHANGELOG.md`.
Folder `tools/` berisi skrip Python pembuat aset dan disembunyikan dari Godot lewat `.gdignore`.
`assets/voice/*.mp3` belum dipakai kode (suara pemandu masih memakai TTS yang mati bawaan, `ENABLE_VOICE`).
