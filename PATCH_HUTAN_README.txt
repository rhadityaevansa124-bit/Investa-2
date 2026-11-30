PATCH v4 - Hutan Angka (misi jembatan) + map 6400 px + bukit + rintangan + loncat + TOKO KOIN + perbaikan sambungan tanah
File baru   : scripts/story_hutan.gd, story_dialog.gd, build_panel.gd, character_art.gd, shop_panel.gd
File diubah : scripts/game_state.gd, region.gd, player.gd, leaderboard.gd, ending.gd
Pasang      : salin folder scripts/ ke project (timpa file lama), buka di Godot, F5.
Kontrol     : A/D atau panah = jalan | SPASI / W / panah atas / tombol LONCAT = loncat | E / Enter = bicara & ambil
Toko        : tombol TOKO (kiri atas, di samping Peta) di dalam wilayah. Beli karakter (Cici 40, Joni 60) & aksesoris (15-45 koin).
Save        : section baru [shop] di file save yang sama. Save lama aman. "Hapus Progres" juga mengosongkan toko.
Uji misi    : Pengaturan > Hapus Progres agar Hutan Angka belum tamat.
Atur harga  : scripts/character_art.gd -> ITEMS (price)
