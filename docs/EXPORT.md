# Cara export InvestaKidz

Preset sudah ada di `export_presets.cfg` (menu **Project > Export**). Saya belum bisa menjalankan Godot
untuk mengujinya, jadi saat pertama membuka dialog Export, Godot mungkin menambah nilai bawaan yang kurang.

## Sekali saja
1. Godot 4.7 > **Editor > Manage Export Templates > Download and Install**.
2. Buka project dan tunggu impor selesai (pengaturan tekstur mobile membuat Godot mengimpor ulang gambar).

## Web
1. Pilih preset **Web** > **Export Project** > `build/web/index.html`.
2. Jalankan lewat server (bukan klik dua kali), mis. `python3 -m http.server -d build/web 8000`.
3. Unggah isi `build/web/` ke itch.io (tipe HTML) atau hosting statis. Thread dimatikan, jadi
   tidak butuh header khusus. Saat pertama dibuka, layar bisa diam 2-5 detik karena musik disusun.
4. Progres tersimpan di penyimpanan browser: hilang jika data situs dihapus.

## Android - APK uji coba
1. Pasang Android Studio / command-line tools + JDK 17, lalu isi **Editor Settings > Export > Android**
   (Android SDK Path, Java SDK Path).
2. Buat debug keystore: `keytool -genkey -v -keystore debug.keystore -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -storepass android`
   dan arahkan di Editor Settings (Debug Keystore, user `androiddebugkey`, sandi `android`).
3. Preset **Android (APK uji coba)** > Export Project, atau sambungkan HP (USB debugging) lalu tombol Run di pojok kanan atas.

## Android - AAB untuk Play Store
1. **Project > Install Android Build Template**.
2. Buat release keystore SENDIRI dan simpan baik-baik (kalau hilang, aplikasi tidak bisa diperbarui):
   `keytool -genkey -v -keystore investakidz-release.keystore -alias investakidz -keyalg RSA -keysize 2048 -validity 10000`
3. Di preset **Android (AAB Play Store)** > bagian Keystore, isi Release, User, dan Password.
   Godot menyimpannya di `.godot/export_credentials.cfg`, jangan di-commit.
4. Naikkan `version/code` tiap unggah baru. Ganti `package/unique_name` jika punya domain sendiri.
5. Export Project > `build/android/investakidz.aab`.

## Untuk aplikasi anak di Play Store
Aplikasi yang menyasar anak harus mengisi formulir Families Policy dan menyediakan Kebijakan Privasi.
Game ini tidak mengumpulkan data pribadi (progres hanya di perangkat, tanpa iklan atau internet), jadi mudah dipenuhi.
Cek ketentuan terbaru di Play Console sebelum merilis.
