# Riwayat perubahan

## v6 - Soal lebih bagus + siap export
**Soal** (`scripts/quiz_generator.gd`, `quiz_panel.gd`, `side_quest_panel.gd`, `side_quest_db.gd`)
- Pengecoh pintar: pilihan salah dibuat dari kesalahan khas anak (menjumlah padahal harus mengurang, salah puluhan,
  kelebihan/kurang satu kelompok, dst) + satu pilihan "nyaris benar". Tidak lagi angka acak di sekitar jawaban.
- 4 jenis soal baru: **Benar/Salah**, **Pola Bilangan**, **Bandingkan** (hasil paling besar/kecil), dan **Soal Cerita**
  (ada tema koin & tabungan). Jenis soal dipilih acak tanpa mengulang dalam satu tantangan.
- Rentang angka lebih lebar di level tinggi (tambah sampai 16+16, kurang sampai 22, kali sampai 8x7, bagi sampai 36).
  Ilustrasi benda otomatis dimatikan bila angkanya terlalu besar untuk muat di layar.
- Side quest kini **dinamis**: angka dan jenis soal dibuat acak tiap kali, tingkat kesulitan mengikuti kemampuan anak.
  Kunci `questions` di `side_quest_db.gd` sekarang hanya menentukan JUMLAH soal.
- Soal punya kunci opsional `labels` (teks tombol) untuk jenis soal non-angka.

**Export & proyek**
- `export_presets.cfg`: Android APK (uji coba), Android AAB (Play Store), dan Web. Panduan: `docs/EXPORT.md`.
- `project.godot`: orientasi landscape di HP, impor tekstur ETC2/ASTC (wajib untuk export Android).
- `audio_manager.gd`: di Web (tanpa thread) suara disusun langsung, bukan lewat Thread.
- `tools/` diberi `.gdignore` (tidak diimpor/diekspor); file `.import`-nya dihapus.
- Dihapus: `assets/main_menu_art.png` (duplikat `start_screen.png`), `start_screen.png`, `start_bg.png`
  (tidak dipakai kode; total sekitar 8,8 MB).
- Ditambah `.gitignore`; catatan patch lama dipindah ke `docs/riwayat_patch/`.

Aset kecil yang tidak dirujuk kode tapi sengaja DIBIARKAN (mungkin akan dipakai): `assets/voice/*.mp3`,
`sprites/boy_walk|fruits|icon_castle2|icon_palm|stairs|mansion|treehouse`, `basket/btn_*`, `flash/btn_cek`,
`sidequest/pill_active|pill_new|scroll_star`.

Versi sebelumnya: lihat `docs/riwayat_patch/`.
