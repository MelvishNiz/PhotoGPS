# PhotoGPS (Flutter Android)

Aplikasi Android untuk menambahkan stempel GPS ke foto: peta mini bulat, alamat, koordinat, tanggal dan jam.
Peta memakai OpenStreetMap (tanpa API key).

## Fitur
- Pilih foto dari galeri atau ambil dengan kamera. Lokasi & tanggal dari EXIF terisi otomatis
- Pilih lokasi ala Grab/Gojek: pin tetap di tengah, geser peta. Bisa cari tempat atau pakai GPS HP
- Alamat lengkap otomatis ala Google (jalan/No., kelurahan, Kec., Kota, provinsi + kode pos, negara; Plus Code kalau tidak ada nama jalan) dari Nominatim, bisa diedit
- Lokasi default tetap (Jl. Putri Dayang Rindu No.1017, Keramasan, Palembang); GPS hanya dipakai saat tombol lokasi saya ditekan
- Tanggal & jam bisa diubah, format tanggal bisa dipilih
- Peta mini bulat jalan (OSM) atau satelit (Esri), atur zoom, ukuran dan gelap panel
- Kanvas tetap (3:4, 9:16, 1:1, 4:3) dengan foto Cover / Contain / Fill
- Pengaturan tampilan inline di bawah pratinjau, perubahan langsung terlihat
- Simpan JPG ke Galeri aplikasi dan galeri HP, atau bagikan
- Tab Galeri: foto dikelompokkan per tanggal (Hari ini, Kemarin, …), tekan lama untuk pilih banyak lalu hapus/bagikan sekaligus; lihat layar penuh, salin ke galeri HP
- UI satu layar, pengaturan di bottom sheet (tombol back menutup sheet), light mode saja

## Struktur
- `lib/state.dart` state aplikasi, EXIF, GPS, ekspor JPG
- `lib/ui/home_page.dart` layar utama
- `lib/ui/sheets.dart` bottom sheet Lokasi, Waktu, Tampilan
- `lib/ui/gallery_page.dart` galeri foto hasil stempel
- `assets/icon/` logo (SVG + PNG) dan sumber launcher icon (`dart run flutter_launcher_icons`)
- `lib/ui/stamp_painter.dart` gambar stempel (dipakai untuk pratinjau dan ekspor)
- `lib/services/` Nominatim dan tile peta mini

## Development
```bash
flutter pub get
flutter run
flutter build apk --release
```

## Build APK di GitHub
Setiap push ke `main`, workflow `.github/workflows/build-apk.yml` membangun APK, mengunggahnya sebagai artifact,
dan membuat GitHub Release berisi `photogps.apk` (arm64, untuk hampir semua HP)
dan `photogps-armv7.apk` (HP lama 32-bit). APK dipisah per arsitektur supaya ukurannya kecil. Bisa juga dijalankan manual dari tab Actions.

APK ditandatangani dengan debug key (cukup untuk dipasang langsung, belum untuk Play Store).
