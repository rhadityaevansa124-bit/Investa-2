PATCH v5 - MISI CERITA DI SEMUA WILAYAH (bukan cuma jembatan)
Dibuat di atas investakidz__4__1.zip. player.gd & anim_data.gd TIDAK diubah.

Pasang : salin folder scripts/ ke project (timpa game_state.gd, region.gd, story_hutan.gd; 5 file lain baru), buka Godot, F5.

Misi per wilayah (semua memblokir jalan ke teman terakhir & gerbang sampai selesai; hadiah 5 koin + petunjuk kristal):
 - Hutan Angka (+)       : Perbaiki Jembatan (kumpul kayu, susun jembatan)          [sudah ada, tidak berubah]
 - Desa Pengurangan (-)  : Cari Anak Ayam. Bu Tani -> tangkap 9 anak ayam di semak ("9 - 1 = 8") -> masukkan ke kandang
                           (soal 9 - 4 = ?) -> pagar kandang terbuka.
 - Pulau Perkalian (x)   : Harta Karun. Kapten Layar -> GALI di 3 tanda X -> buka gembok peti (kantong x permata)
                           -> 3 kunci kerang -> buka Pintu Karang.
 - Kastil Pembagian (:)  : Pesta Roti Penjaga. Koki Kastil -> di 3 pos tekan BAGI -> puzzle "Bagi Roti Sama Rata"
                           (6:2, 8:4, 12:3) -> Gerbang Menara terbuka.

File baru : story_mission.gd (kerangka umum), story_desa.gd, story_pulau.gd, story_kastil.gd, share_panel.gd (puzzle bagi roti)
Diubah    : game_state.gd (GameState.mission() + simpan di save, section [story] missions)
            region.gd (memasang misi sesuai wilayah, tanah rata dibaca dari FLAT_ZONES tiap misi)
            story_hutan.gd (+is_done, +pending_hint, +FLAT_ZONES; isi misi tidak berubah)
Menambah misi baru: buat skrip turunan story_mission.gd (isi _rid, _ridx, _spots, _draw_scene, dll) lalu daftarkan di
region.gd -> _story_script(). Save lama aman (progres wilayah yang sudah tamat otomatis dianggap misinya selesai).
