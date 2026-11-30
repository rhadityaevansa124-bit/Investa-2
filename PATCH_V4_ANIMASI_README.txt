PATCH v4 - ANIMASI KARAKTER DARI SPRITE SHEET
Dibuat di atas investakidz__4_.zip (versi yang sudah punya Toko, rintangan, dan tombol LONCAT).

Pasang   : salin isi patch ke folder project (timpa file yang sama), buka di Godot, tunggu import gambar selesai, F5.
File     : scripts/player.gd (ditulis ulang), scripts/anim_data.gd (baru), scripts/character_art.gd (+parameter meta),
           scripts/region.gd (+2 baris player.interact()), assets/sprites/anim_boy|girl|explorer.png (atlas baru).
Karakter : Bobi (boy), Cici (girl), Joni (explorer) - semua pakai frame dari sprite sheet kiriman.

Gerakan  : idle (napas + berkedip) | jalan 5 frame | lari (otomatis setelah jalan terus 0,5 dtk, kecepatan x1,3)
           loncat: jongkok -> naik -> puncak -> turun -> mendarat (+ squash, debu, bayangan di tanah)
           belok lewat pose menghadap depan | tersandung & bangun (saat LARI menabrak rintangan, tidak saat jalan pelan)
           bersorak setelah menjawab benar | Joni: melambai bila diam 7 dtk, dan gerakan "interact" saat mengajak bicara.
Aksesoris: kacamata, syal, lencana, mahkota, jubah, bintang tetap ikut; posisinya dihitung per frame (kepala/mata/leher).
Cadangan : jika atlas belum terimpor, otomatis memakai gambar lama (_draw_legacy).
Tuning   : player.gd -> RUN_AFTER, RUN_MULT, WALK_FPS, RUN_CYCLES, IDLE_DUR, TURN_TIME, WAVE_AFTER, JUMP_BUFFER, COYOTE
tools/anim_pipeline : sheet asli + skrip pemotong frame (referensi; sesuaikan path di dalam skrip bila ingin membuat ulang).
