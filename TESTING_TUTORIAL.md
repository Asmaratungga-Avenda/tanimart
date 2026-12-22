# Panduan Pengujian TaniMart

Dokumen ini menjelaskan cara menjalankan pengujian otomatis dan manual untuk backend Laravel (`B/`) dan aplikasi Flutter (`M/`), termasuk fitur kamera, dokumentasi pesanan, avatar profil, alamat tersimpan, dan rating produk.

Status verifikasi terakhir (22 Desember 2026):

| Pemeriksaan | Perintah | Hasil |
| --- | --- | --- |
| Backend | `php artisan test` di `B/` | 218 lulus, 1.700 assertion |
| Flutter | `flutter test` di `M/` | 135 lulus |
| Analisis statis | `flutter analyze` di `M/` | 1 info penamaan file lama (`halamanProfil.dart`), tanpa error |
| Build Android debug | `flutter build apk --debug` di `M/` | Berhasil (`app-debug.apk`) |

## 1. Strategi pengujian

| Lapisan | Alat | Lokasi | Fokus |
| --- | --- | --- | --- |
| Backend fitur | PHPUnit/Laravel | `B/tests/Feature/` | Autentikasi, pesanan, pembayaran, dokumentasi, avatar, rating, alamat |
| Service Flutter | `flutter_test` | `M/test/photo_service_test.dart` | Validasi byte gambar, resize, kompresi, batas ukuran |
| API client Flutter | `MockClient` | `M/test/photo_api_test.dart` | Multipart, token Bearer, endpoint, penanganan error |
| Provider Flutter | `flutter_test` | `M/test/photo_provider_test.dart` | State upload, refresh, error, sesi |
| UI Flutter | `flutter_test` | `M/test/photo_ui_test.dart` | Bottom sheet sumber foto, pratinjau, upload/hapus avatar, dokumentasi, responsive 360x640 |
| Regresi fitur merge | `flutter_test` | `M/test/customer_rating_test.dart`, `checkout_page_*`, `widget_test.dart` | Rating, alamat/checkout, tema gelap, navigasi |

Pengujian backend memakai SQLite in-memory yang diatur oleh `B/phpunit.xml`, sehingga tidak menyentuh database pengembangan atau produksi.

## 2. Persiapan lingkungan

Prasyarat:

- PHP 8.3+ dan ekstensi Laravel yang dibutuhkan (termasuk `pdo_sqlite`, `gd`/`imagick` bila tersedia).
- Composer.
- Flutter 3.47+ dengan Dart sesuai `M/pubspec.yaml`.
- Untuk pengujian kamera manual: emulator/perangkat Android atau simulator/perangkat iOS.

### Backend

Dari root repositori:

```powershell
cd B
composer install
Copy-Item .env.example .env
php artisan key:generate
```

Pengujian otomatis tidak membutuhkan koneksi database eksternal. Untuk menjalankan aplikasi secara manual, siapkan database lokal lalu jalankan migrasi dan seeder:

```powershell
php artisan migrate --seed
php artisan storage:link
```

> `migrate:fresh --seed` menghapus seluruh data database pengembangan. Jangan jalankan pada database yang datanya ingin dipertahankan.

### Flutter

```powershell
cd M
flutter pub get
flutter doctor
```

Jika dependensi atau plugin native berubah setelah merge, jalankan ulang `flutter pub get` sebelum `flutter analyze` dan `flutter test`.

## 3. Menjalankan pengujian otomatis

### Backend

Semua pengujian:

```powershell
cd B
php artisan test
```

Pengujian fitur tertentu:

```powershell
php artisan test --filter=OrderDocumentationTest
php artisan test --filter=ProfileAvatarTest
php artisan test --filter=ProductRatingTest
php artisan test --filter=CheckoutTest
```

Contoh menjalankan satu file:

```powershell
php artisan test tests/Feature/OrderDocumentationTest.php
```

Cakupan penting fitur kamera/avatar/dokumentasi:

- `OrderDocumentationTest`: unggah multipart, batas 5 foto, validasi MIME/ukuran, status pesanan yang boleh upload, akses file privat, penghapusan file saat gagal.
- `ProfileAvatarTest`: unggah/ganti/hapus avatar, kepemilikan path, validasi file, pembersihan file lama.
- `ProductRatingTest`: buat/ubah rating setelah pesanan selesai.

### Flutter

Analisis statis:

```powershell
cd M
flutter analyze
```

Saat ini hanya ada satu informasi penamaan file dari kode hasil merge (`lib/pages/halamanProfil.dart`). Itu bukan error dan tidak menggagalkan build.

Seluruh pengujian widget/unit:

```powershell
flutter test
```

Pengujian fitur foto, avatar, dokumentasi, rating, dan checkout:

```powershell
flutter test test/photo_service_test.dart `
  test/photo_api_test.dart `
  test/photo_provider_test.dart `
  test/photo_ui_test.dart
```

```powershell
flutter test test/customer_rating_test.dart
flutter test test/checkout_page_test.dart
flutter test test/checkout_page_shipping_ui_test.dart
flutter test test/widget_test.dart
flutter test test/responsive_test.dart
```

Menjalankan satu pengujian berdasarkan nama:

```powershell
flutter test test/photo_ui_test.dart --plain-name "ProfilPage aktif"
```

Gunakan `flutter test --coverage` bila membutuhkan laporan cakupan kode.

## 4. Matriks fitur dan pengujian

| Fitur | Otomatis | Manual |
| --- | --- | --- |
| Avatar profil: pilih dari kamera/galeri, pratinjau, batal, simpan | `photo_ui_test.dart`, `photo_provider_test.dart`, `photo_api_test.dart`, `ProfileAvatarTest` | Wajib di perangkat |
| Hapus avatar | `photo_ui_test.dart`, `ProfileAvatarTest` | Wajib di perangkat |
| Izin kamera ditolak permanen | `photo_ui_test.dart` (pesan panduan) | Wajib di perangkat |
| Dokumentasi pesanan maksimal 5 foto | `photo_ui_test.dart`, `OrderDocumentationTest` | Disarankan |
| Upload dokumentasi multi-halaman dari galeri | `photo_ui_test.dart`, `OrderDocumentationTest` | Disarankan |
| Viewer dokumentasi terautentikasi | `photo_ui_test.dart`, `OrderDocumentationTest` | Disarankan |
| Rating produk setelah pesanan selesai | `customer_rating_test.dart`, `ProductRatingTest` | Disarankan |
| Alamat tersimpan/checkout | `checkout_page_shipping_ui_test.dart`, `location_*`, backend `CheckoutTest` | Disarankan |
| Tema gelap dari menu Akun | `widget_test.dart` | Opsional |
| Layout mobile 360x640 | `responsive_test.dart`, `photo_ui_test.dart` | Opsional |

## 5. Pengujian manual di perangkat

### 5.1 Jalankan backend lokal

```powershell
cd B
php artisan serve --host=0.0.0.0 --port=8000
```

Alamat API default aplikasi:

- Emulator Android: `http://10.0.2.2:8000/api` (otomatis).
- Simulator iOS/desktop/web lokal: `http://127.0.0.1:8000/api` (otomatis).
- Perangkat fisik: gunakan IP LAN komputer, misalnya:

```powershell
cd M
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
```

Pastikan ponsel dan komputer berada pada jaringan yang sama, firewall mengizinkan port 8000, dan `php artisan storage:link` sudah dijalankan agar gambar dapat dimuat.

Akun demo dari `DatabaseSeeder` (hanya untuk lingkungan lokal):

- Admin: `Admin@tokotani.com` / `password`
- Pelanggan: `User@tokotani.com` / `password`

Setelah mengubah `Info.plist` atau konfigurasi native, lakukan rebuild penuh (bukan hot reload), misalnya `flutter run` ulang atau `flutter clean` jika diperlukan.

### 5.2 Skenario avatar profil

1. Login sebagai pelanggan, buka tab **Akun**.
2. Pastikan avatar awal berupa ikon/inisial dan tombol tambah foto tersedia.
3. Ketuk tombol avatar, pilih **Kamera** atau **Galeri**.
4. Pilih foto, pastikan layar pratinjau muncul, lalu tekan **Batal**: avatar tidak berubah dan tidak ada request upload.
5. Ulangi, pilih foto, lalu **Simpan Foto**.
6. Pastikan:
   - Avatar baru langsung tampil di halaman Akun.
   - Pesan berhasil muncul.
   - Setelah logout/login atau restart aplikasi, avatar tetap tampil.
7. Tekan **Hapus Foto**, konfirmasi, dan pastikan avatar kembali ke inisial.
8. Uji izin:
   - Tolak izin kamera sekali: aplikasi menampilkan panduan izin.
   - Tolak permanen: pengguna diarahkan ke Pengaturan.
9. Uji file tidak valid atau lebih dari 5 MB: aplikasi menampilkan pesan kesalahan, bukan crash.

### 5.3 Skenario dokumentasi pesanan

Siapkan pesanan pelanggan dengan status `dibayar`, `diproses`, `dikirim`, `tiba`, atau `selesai`.

1. Buka detail pesanan.
2. Pada status yang diizinkan, pastikan tombol tambah dokumentasi muncul.
3. Pilih beberapa foto dari galeri; pastikan pratinjau multi-halaman dapat digeser dan foto dapat dihapus sebelum upload.
4. Upload dan pastikan dokumentasi tampil di grid.
5. Ulangi sampai total 5 dokumentasi; pastikan tombol tambah hilang setelah batas tercapai.
6. Pastikan pada status sebelum dibayar atau setelah dibatalkan tombol upload tidak tersedia.
7. Buka viewer dokumentasi sebagai pemilik pesanan atau admin terkait; pastikan gambar termuat.
8. Salin URL file dokumentasi, lalu buka tanpa token/login (misalnya jendela privat): akses harus ditolak.
9. Uji format tidak didukung atau file lebih dari 5 MB: upload harus ditolak dengan pesan yang jelas.

### 5.4 Skenario regresi hasil merge

1. **Rating:** setelah pesanan `selesai`, beri rating lalu ubah rating; pastikan nilai tersimpan.
2. **Alamat/checkout:** simpan alamat di profil, buka checkout, pilih alamat tersimpan, dan pastikan prefill berjalan. Matikan backend sementara saat membuka checkout: halaman harus tetap tampil dan menampilkan error API, bukan crash.
3. **Tema:** buka tab **Akun**, ketuk ikon tema, pilih **Tema Gelap**; tema harus langsung berubah tanpa restart.
4. **Responsive:** uji layar kecil 360x640 atau perangkat kecil; tidak boleh ada overflow pada halaman utama, profil, dan detail pesanan.
5. **Kamera/gambar:** uji satu foto HEIC dari iPhone bila tersedia; aplikasi harus mengonversi/menolak dengan aman sesuai alur `PhotoService`.

## 6. Checklist sebelum merge/deploy

- [ ] `git status` bersih atau hanya berisi perubahan yang disengaja.
- [ ] Tidak ada marker konflik (`<<<<<<<`, `=======`, `>>>>>>>`).
- [ ] `php artisan test` seluruhnya lulus.
- [ ] `flutter analyze` tidak menunjukkan error.
- [ ] `flutter test` seluruhnya lulus.
- [ ] `php artisan route:list` berhasil dan route dokumentasi/avatar ada.
- [ ] `flutter build apk --debug` (atau build platform target) berhasil.
- [ ] Skenario manual avatar dan dokumentasi lulus di perangkat.
- [ ] File rahasia seperti `.env` tidak ikut di-commit.

## 7. Troubleshooting

| Gejala | Tindakan |
| --- | --- |
| `Target of URI doesn't exist` atau paket Flutter tidak ditemukan | `cd M` lalu `flutter pub get` |
| Error native setelah update plugin | `flutter clean`, `flutter pub get`, lalu build ulang |
| Backend test gagal karena tabel/kolom | Pastikan migrasi terbaru ada dan jalankan `php artisan test` ulang; test memakai SQLite in-memory |
| Perangkat fisik tidak bisa menghubungi API | Gunakan IP LAN dan `--dart-define=API_BASE_URL=...`, bukan `127.0.0.1` |
| Gambar avatar/dokumentasi tidak tampil | Pastikan `php artisan storage:link`, `APP_URL` benar, dan firewall tidak memblokir storage |
| Upload ditolak | Periksa format (jpg/jpeg/png/webp), ukuran maksimal 5120 KB per file, dan status pesanan |
| `flutter analyze` menampilkan info `halamanProfil.dart` | Info gaya penamaan file dari kode hasil merge; bukan error |

## 8. Menambah pengujian baru

- Backend: tambahkan feature test di `B/tests/Feature/` dengan `RefreshDatabase` atau `DatabaseMigrations` sesuai kebutuhan. Gunakan `Storage::fake()` untuk pengujian upload dan pastikan file dibersihkan.
- Flutter API: gunakan `MockClient` dari `package:http/testing.dart`, set `ApiService.httpClient`, `ApiService.authTokenReader`, lalu kembalikan `ApiService.httpClient = http.Client()` pada `tearDown`.
- Flutter UI: suntikkan `FakePhotoSelector` (mengimplementasikan `PhotoSelector`) agar pengujian tidak membuka kamera/galeri sungguhan. Gunakan `find.byKey` untuk tombol penting dan uji juga ukuran 360x640.
- Widget test yang memakai gambar jaringan sebaiknya memakai helper/gambar uji agar tidak bergantung pada server nyata.

Catatan tentang file generated: `M/.dart_tool/` dan `M/.flutter-plugins-dependencies` berisi path lokal mesin dan dibuat ulang oleh `flutter pub get`. Jangan commit perubahan path lokal dari file tersebut kecuali tim memang menetapkan kebijakan lain.
