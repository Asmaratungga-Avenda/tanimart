# TaniMart

TaniMart adalah aplikasi toko online untuk produk pertanian dan kebutuhan harian. Repositori ini berisi backend Laravel sebagai REST API dan panel admin, serta aplikasi pelanggan berbasis Flutter. Proyek dibuat untuk keperluan pendidikan mata kuliah PAPB.

## Fitur

### Pelanggan

- Registrasi, login, dan logout menggunakan Laravel Sanctum.
- Katalog produk dengan pencarian, filter kategori, pengurutan, dan pagination.
- Detail produk, keranjang, checkout, konfirmasi pembayaran, dan riwayat pesanan.
- Pencarian tujuan dan perhitungan ongkir RajaOngkir di checkout, dengan fallback tarif kurir toko bila integrasi belum aktif.
- Tema terang, gelap, dan mengikuti sistem.
- Cache produk dan kategori serta antrean permintaan offline di aplikasi Flutter.

### Admin

- Mengelola produk, termasuk unggah gambar.
- Mengelola status pesanan melalui API dan panel Filament.
- Operasi admin hanya tersedia bagi akun dengan peran administrator.

## Teknologi dan Struktur

| Bagian | Teknologi |
|---|---|
| Backend | PHP 8.3+, Laravel, Laravel Sanctum, Filament |
| Database | MySQL atau SQLite |
| Frontend | Flutter, Provider, Hive |

```text
TaniMart/
├── README.md
├── B/                    # REST API dan panel admin Laravel
└── M/                    # Aplikasi pelanggan Flutter
```

## Menjalankan Backend

Prasyarat: PHP 8.3 atau lebih baru, Composer, dan MySQL atau SQLite.

Setelah clone repository:

```powershell
git clone URL_REPOSITORY TaniMart
cd TaniMart
```

Saat mengambil pembaruan di clone yang sudah ada, jalankan `git pull` dari root repository. Perubahan kode dan berkas gambar yang terlacak akan ikut diperbarui; data database lokal tidak otomatis dihapus atau diganti.

```powershell
cd B
composer install
Copy-Item .env.example .env
php artisan key:generate
```

Atur koneksi database pada `.env`, lalu jalankan migrasi dan data awal:

```powershell
php artisan migrate --seed
php artisan serve
```

Seeder utama menyiapkan sepuluh kategori, 28 produk katalog, kurir internal dan eksternal, serta metode pembayaran. Seeder tidak menyalin akun pelanggan atau transaksi dari database lain. Menjalankannya ulang tidak mengubah stok atau status ketersediaan produk yang sudah ada.

API tersedia di `http://127.0.0.1:8000`. Gambar publik disimpan pada `storage/app/public/` dan disajikan melalui route Laravel `/storage`.

Akun demo yang dibuat oleh seeder:

| Peran | Email | Password |
|---|---|---|
| Admin | `admin@tokotani.test` | `password` |
| Pelanggan | `user@tokotani.test` | `password` |

Akun ini dibuat dengan kredensial yang sama pada database baru melalui `php artisan migrate --seed` atau `php artisan db:seed`. Seeder hanya membuat akun demo di luar environment production. Jika akun sudah ada, seeder tidak mengubah password yang tersimpan; karena itu pull atau seed ulang tidak mereset password lokal yang sudah diganti. Akun demo hanya untuk pengembangan lokal. Ganti password sebelum penggunaan selain pengujian lokal. Administrator juga dapat dibuat atau diatur ulang secara interaktif dengan:

```powershell
php artisan admin:password
```

Registrasi pelanggan selalu memberikan peran `customer`; endpoint registrasi tidak membuat akun admin. Jalankan migrasi sebelum memakai API. Panel Filament dan operasi admin memerlukan peran administrator.

### Integrasi Ongkir RajaOngkir (opsional)

Integrasi ongkir otomatis bersifat opsional. Tanpa konfigurasi, checkout tetap memakai tarif statis pada `couriers.tarif` dan tidak mengklaim tarif tersebut sebagai hasil RajaOngkir. Layanan yang dipakai adalah **RajaOngkir API Shipping Cost (RajaOngkir V2 oleh Komerce)** dengan header autentikasi `key`; jangan mencampurnya dengan layanan Shipping Delivery yang memakai `x-api-key`.

#### Variabel lingkungan

| Variabel | Fungsi | Format / nilai |
|---|---|---|
| `RAJAONGKIR_ENABLED` | Menyalakan integrasi | `true` / `false` (default `false`) |
| `RAJAONGKIR_API_KEY` | Kunci API Shipping Cost dari dashboard Komerce | string; **hanya di `.env` backend** |
| `RAJAONGKIR_BASE_URL` | Base URL API | `https://rajaongkir.komerce.id/api/v1` |
| `RAJAONGKIR_ORIGIN_ID` | ID destinasi asal (subdistrict) gudang | integer hasil pencarian destinasi |
| `RAJAONGKIR_TIMEOUT` | Batas waktu request (detik) | integer, default `15` |
| `RAJAONGKIR_CACHE_TTL` | Masa simpan cache hasil RajaOngkir (detik) | integer, default `600` |
| `SHIPPING_DEFAULT_WEIGHT_GRAM` | Tidak lagi dipakai sebagai fallback; produk wajib punya `berat_gram` | integer gram (warisan konfigurasi) |

Variabel tersebut dibaca oleh `config/services.php` dan `config/shipping.php`. `.env.example` hanya berisi placeholder; `.env` masuk `.gitignore` dan tidak boleh di-commit. Jangan menampilkan nilai API key pada log, dokumentasi, tangkapan layar, atau laporan.

#### Lokasi gudang

TaniMart memakai **satu gudang utama**:

- `Gg. 14 Jl. I.R. Rais No.459, Tanjungrejo, Kec. Sukun, Kota Malang, Jawa Timur 65147`

Alamat ini menjadi sumber tunggal pada `config/shipping.php` (`shipping.origin`). ID destinasi asal **tidak** diduplikasi di sana; nilainya hanya di `RAJAONGKIR_ORIGIN_ID`. ID tersebut wajib diverifikasi cocok dengan alamat gudang sebelum integrasi diaktifkan. Jangan memakai ID mana pun (termasuk `46775`) tanpa verifikasi.

#### Mengaktifkan integrasi

1. Isi `RAJAONGKIR_API_KEY` dengan API key baru hasil rotasi dari dashboard Komerce (**Developer → Settings → Api Key → Shipping Cost**) langsung di `B/.env`. Jangan menaruhnya di `.env.example`, dokumentasi, atau aplikasi Flutter.
2. Verifikasi `RAJAONGKIR_ORIGIN_ID`: cari gudang lewat `GET /api/shipping/destinations?search=Tanjungrejo` (atau nama kecamatan/kota), lalu pastikan ID hasilnya cocok dengan alamat di atas. Baru setelah itu isi ID tersebut.
3. Lengkapi data pendukung: isi `couriers.kode` untuk kurir yang dipetakan (mis. `jne`, `pos`, `tiki`) dan `products.berat_gram`.
4. Set `RAJAONGKIR_ENABLED=true`, lalu jalankan `php artisan config:clear`.

#### Menguji status konfigurasi

Setelah login, panggil `GET /api/shipping/status`. Respons `data.configured: true` berarti integrasi aktif dan konfigurasi valid: `enabled` bernilai true, API key bukan placeholder, dan origin ID berupa angka lebih dari 0. Endpoint ini juga menampilkan daftar kurir yang sudah dipetakan (kolom `kode` tidak null) beserta `tipe`-nya. Pengujian penuh baru sah setelah satu perhitungan ongkir berhasil memakai API RajaOngkir asli.

#### Mengganti API key dengan aman

1. Rotasi/revoke key lama di dashboard Komerce.
2. Perbarui `RAJAONGKIR_API_KEY` hanya di `B/.env`.
3. Jalankan `php artisan config:clear` (dan `php artisan config:cache` bila memakai cache konfigurasi).
4. Pastikan `git status` tidak menampilkan `.env`, lalu cek `GET /api/shipping/status`.

Jika key pernah tersimpan di riwayat Git, anggap bocor, rotasi key, dan bersihkan riwayat hanya dengan persetujuan pemilik repo.

#### Status data saat ini

- Kurir internal toko (`Kurir Toko Area Dekat`, `Kurir Toko Area Jauh`, `Kurir Toko Area Sedang`) tidak memiliki `kode` RajaOngkir dan memakai tarif statis (10.000, 20.000, 15.000). Seeder utama mengisi kurir eksternal `jne`, `pos`, `tiki`, `sicepat`, dan `jnt`; seeder khusus `php artisan db:seed --class=ExternalCouriersSeeder` tetap aman dijalankan ulang. Tarif kurir eksternal 0 di database dan selalu dihitung RajaOngkir.
- Semua produk wajib memiliki `berat_gram` sebelum ongkir dihitung. Produk tanpa berat valid ditolak dengan HTTP `422`, bukan memakai berat default.

Origin gudang `46776` (TANJUNGREJO, SUKUN, MALANG) sudah diverifikasi terhadap alamat gudang. Quote otomatis aktif selama konfigurasi valid dan minimal satu kurir eksternal aktif.

#### Fallback tarif

- Kurir internal (tanpa `kode`) memakai `couriers.tarif`; tarif tersebut bukan hasil RajaOngkir.
- Kurir eksternal (punya `kode`) wajib menyertakan `shipping` yang valid. Tanpa quote, checkout ditolak `422` dan tarif 0 tidak pernah dianggap gratis.
- Jika integrasi dikonfigurasi tetapi RajaOngkir gagal/timeout, API mengembalikan `502`; integrasi belum dikonfigurasi mengembalikan `503`. Ongkir tidak pernah otomatis menjadi gratis karena kegagalan API.

## Menjalankan Frontend

Prasyarat: Flutter SDK versi stabil dan Android Studio/emulator atau Chrome.

```powershell
cd M
flutter pub get
flutter analyze
flutter test
```

Jalankan aplikasi dengan URL API yang sesuai:

```powershell
# Chrome / desktop
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api

# Emulator Android
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api

# Perangkat Android fisik (ganti dengan IP komputer)
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
```

Jika `API_BASE_URL` tidak ditentukan, aplikasi menggunakan `10.0.2.2` untuk emulator Android dan `127.0.0.1` untuk Web/platform lain. Gunakan host yang konsisten. URL media dari backend diselesaikan oleh `ApiConfig.resolveMedia()`; path relatif Laravel mendapat awalan `storage/`. Gambar yang URL-nya kosong atau gagal dimuat tidak diganti placeholder.

Build APK produksi:

```powershell
flutter build apk --dart-define=API_BASE_URL=https://api.tanimart.id/api
```

## API

Gunakan token Sanctum dengan skema `Bearer` pada header autentikasi. Operasi admin juga memerlukan akun berperan administrator.

Base URL lokal: `http://127.0.0.1:8000/api`. Endpoint bertanda **Login** memerlukan token Sanctum pada header `Authorization: Bearer <token>`. Endpoint bertanda **Admin** juga memerlukan peran administrator.

| Metode | Endpoint | Akses | Fungsi |
|---|---|---|---|
| `POST` | `/auth/register` | Publik | Daftar pelanggan |
| `POST` | `/auth/login` | Publik | Login dan memperoleh token |
| `GET` | `/auth/me` | Login | Profil pengguna |
| `POST` | `/auth/logout` | Login | Logout dan menghapus token |
| `GET` | `/produk` | Publik | Daftar produk; mendukung pagination |
| `GET` | `/produk/{id}` | Publik | Detail produk |
| `GET` | `/kategori` | Publik | Daftar kategori |
| `GET` | `/banners` | Publik | Daftar banner |
| `GET` | `/kurir` | Publik | Daftar kurir aktif beserta tarif |
| `GET` | `/metode-pembayaran` | Publik | Daftar metode pembayaran aktif |
| `GET` | `/wilayah` | Publik | Daftar kurir/wilayah aktif |
| `GET` | `/shipping/status` | Login | Status integrasi RajaOngkir dan kurir yang dipetakan |
| `GET` | `/shipping/destinations` | Login | Cari tujuan berdasarkan `search`; mendukung `limit` dan `offset` |
| `POST` | `/shipping/cost` | Login | Hitung layanan dan tarif ongkir dari tujuan, item, dan kurir |
| `POST` | `/produk` | Admin | Membuat produk, unggah multipart melalui field `gambar` |
| `PUT` | `/produk/{id}` | Admin | Mengubah produk |
| `DELETE` | `/produk/{id}` | Admin | Menghapus produk |
| `GET` / `POST` | `/keranjang` | Login | Melihat atau menambah item keranjang |
| `PUT` / `DELETE` | `/keranjang/{id}` | Login | Mengubah atau menghapus item |
| `DELETE` | `/keranjang` | Login | Mengosongkan keranjang |
| `POST` | `/checkout` | Login | Membuat pesanan |
| `GET` | `/checkout/{id}` | Login | Detail pesanan milik pelanggan |
| `GET` | `/pesanan` | Login | Riwayat pesanan terbaru lebih dahulu |
| `GET` | `/pesanan/{id}` | Login | Detail pesanan |
| `POST` | `/pesanan/{id}/pembayaran` | Login | Mengajukan konfirmasi pembayaran |
| `POST` | `/pesanan/{id}/selesai` | Login | Mengonfirmasi pesanan diterima |
| `PATCH` | `/pesanan/{id}/status` | Admin | Mengubah status sesuai transisi yang diizinkan |
| `POST` | `/pesanan/{id}/kirim` | Admin | Menandai pesanan dikirim |

Alias kompatibilitas yang tersedia: `GET /banner` untuk `/banners`, `GET /categories` untuk `/kategori`, `GET /couriers` untuk `/kurir`, `GET /payment-methods` untuk `/metode-pembayaran`, `GET/POST /cart` dan `PUT/DELETE /cart/{id}` untuk keranjang, serta `GET /orders`, `GET /orders/{id}`, dan `PATCH /orders/{id}/status` untuk pesanan. Admin juga dapat mengubah status melalui `PATCH /checkout/{id}/status`. Endpoint penghapusan kurir tersedia melalui `/kurir/{id}`, `/couriers/{id}`, dan `/wilayah/{id}`; penghapusan menggunakan soft delete agar data pesanan lama tetap utuh.

Respons API mengikuti bentuk umum berikut:

```json
{
  "status": "sukses",
  "code": "200",
  "message": "Pesan",
  "data": {}
}
```

Respons kegagalan validasi menggunakan HTTP `422` dan dapat menyertakan properti `errors` yang memetakan nama field ke daftar pesan. Kesalahan stok atau konflik status menggunakan HTTP `409`; akses tanpa autentikasi ditolak dengan HTTP `401`, sedangkan akses ke data milik pengguna lain ditolak dengan HTTP `403`.

### Request checkout

`POST /checkout` memerlukan token pelanggan. Contoh body JSON:

```json
{
  "nama_penerima": "Pelanggan TaniMart",
  "alamat_penerima": "Alamat lengkap penerima",
  "kurir_id": 1,
  "payment_method_id": 1,
  "tanggal_antar": "2026-11-16",
  "items": [
    {
      "product_id": 1,
      "quantity": 1
    }
  ],
  "shipping": {
    "destination_id": 123,
    "courier_code": "jne",
    "service": "REG"
  }
}
```

- `nama_penerima`, `alamat_penerima`, `kurir_id`, `payment_method_id`, dan `tanggal_antar` wajib diisi. Tanggal memakai format `YYYY-MM-DD` dan tidak boleh sebelum hari ini.
- `items` opsional. Jika dihilangkan, backend memakai seluruh item pada keranjang pelanggan. Jika dikirim, setiap item memerlukan `product_id` dan `quantity` minimal 1.
- `latitude` dan `longitude` opsional untuk kompatibilitas klien lama. Jika koordinat dikirim, keduanya wajib dikirim berpasangan; nilai harus berada dalam rentang lintang `-90..90` dan bujur `-180..180`.
- `accuracy` opsional dan menerima angka dari `0` sampai `100000` meter. Backend tidak mewajibkan nilai ini ketika koordinat dikirim.
- Koordinat lokasi disimpan sebagai lokasi pengiriman. Koordinat tidak dipakai untuk menghitung ongkir; perhitungan memakai tujuan RajaOngkir atau tarif kurir toko.
- Aplikasi Flutter meminta pelanggan memilih lokasi sebelum checkout. API tetap menerima checkout tanpa koordinat agar klien lama tetap kompatibel.
- `shipping` opsional. Jika dikirim, ketiga field wajib ada dan `courier_code` harus cocok dengan `kode` kurir pada `kurir_id`. Backend menghitung ulang quote dan memakai tarif dari hasil quote; `cost` atau `weight_gram` dari klien tidak dipercaya.
- Jika `shipping` tidak dikirim dan kurir internal (tanpa `kode`), backend memakai `couriers.tarif`. Untuk kurir eksternal (punya `kode`), `shipping` wajib; tanpa quote API mengembalikan `422` dan tidak memakai tarif 0.
- Quote yang tidak tersedia menghasilkan HTTP `422`; integrasi yang belum dikonfigurasi menghasilkan HTTP `503`; kegagalan RajaOngkir atau batas waktu menghasilkan HTTP `502`.
- Header idempotensi bersifat opsional: `X-Kunci-Idempoten`, `X-Idempotency-Key`, atau `Idempotency-Key`; key juga dapat dikirim sebagai `idempotency_key` di body. Ulangi key yang sama hanya untuk retry operasi checkout yang sama. Jika pesanan dengan key tersebut sudah ada untuk pelanggan yang sama, API mengembalikan pesanan itu tanpa membuat pesanan baru. Key yang dimiliki pelanggan lain menghasilkan `409`.
- Backend menghitung subtotal, ongkir, dan total; nilai harga atau total dari klien tidak digunakan. Stok diperiksa dan dikurangi dalam transaksi.

Contoh respons validasi:

```json
{
  "status": "gagal",
  "code": "422",
  "message": "Validasi gagal",
  "data": null,
  "errors": {
    "longitude": ["The longitude field is required when latitude is present."]
  }
}
```

### Ongkir otomatis

Endpoint shipping memerlukan token pelanggan. `GET /shipping/destinations` menerima `search` minimal tiga karakter, `limit` (default 10), dan `offset`. `POST /shipping/cost` menerima body berikut:

```json
{
  "destination_id": 123,
  "items": [
    {
      "product_id": 1,
      "quantity": 2
    }
  ],
  "couriers": ["jne", "pos"]
}
```

- `items` opsional; jika dihilangkan, backend memakai keranjang pelanggan. Berat dihitung dari `products.berat_gram` dikali jumlah. Produk tanpa berat valid ditolak `422`; tidak ada fallback berat default.
- `couriers` opsional dan membatasi kode kurir yang dihitung. Kode yang tidak dipetakan pada tabel `couriers` diabaikan.
- Respons memuat `weight_gram` dan daftar `services` dengan `courier_code`, `courier_name`, `service`, `description`, `cost`, dan `etd`.
- Endpoint destinasi dan tarif dibatasi `throttle:30,1`. Hasil RajaOngkir di-cache selama `RAJAONGKIR_CACHE_TTL` detik.

### Autentikasi dan keamanan data

- Token pelanggan dikelola aplikasi Flutter melalui secure storage.
- Data keranjang dan pesanan dibatasi berdasarkan pemiliknya.
- Password tidak dikirim dalam respons API.
- Konfirmasi pembayaran pelanggan hanya mengajukan pembayaran untuk ditinjau admin; admin harus memverifikasi sebelum pesanan berstatus dibayar.
- Foto produk disimpan di `storage/app/public/products/`; respons dapat memuat `gambar_url` atau `image_url`.

### Keranjang dan transaksi

- Keranjang tersimpan di server. Penambahan produk yang sama menggabungkan jumlah pada baris yang sama.
- Subtotal dihitung server dari harga produk dan jumlah; nilai total kiriman klien tidak dipercaya.
- Pesanan menyimpan snapshot nama dan harga produk di detail pesanan agar riwayat tidak berubah ketika katalog diperbarui.
- Tarif kurir diambil dari data server. Kurir internal memakai `couriers.tarif` (10.000, 20.000, 15.000); kurir eksternal wajib memakai quote RajaOngkir saat integrasi aktif.
- Checkout menggunakan transaksi database dan penguncian data produk/keranjang untuk memvalidasi ulang stok dan mencegah overselling.
- Kunci idempoten checkout opsional. Alias header yang didukung: `X-Kunci-Idempoten`, `X-Idempotency-Key`, dan `Idempotency-Key`; key juga bisa dikirim melalui body `idempotency_key`. Untuk retry, gunakan key yang sama hanya untuk operasi yang sama; key yang sudah terdaftar pada pelanggan yang sama mengembalikan pesanan terdahulu.
- Isi `items` dapat dikirim pada request checkout; jika tidak dikirim, backend memakai keranjang pelanggan.
- Koordinat pengiriman `latitude` dan `longitude` dapat dikirim berpasangan; `accuracy` bersifat opsional. Koordinat disimpan pada pesanan, tetapi tidak mengubah perhitungan tarif kurir. Tarif otomatis memakai `destination_id` RajaOngkir.
- Produk mudah rusak wajib dikirim pada hari yang sama. Batas jumlah per produk mudah rusak dikonfigurasi melalui `CHECKOUT_MAX_MUDAH_RUSAK` (default 5); produk lain dibatasi 20 unit per baris pesanan.

### Status pesanan

Transisi yang diizinkan:

```text
menunggu_pembayaran -> menunggu_konfirmasi -> dibayar -> diproses -> dikirim -> tiba -> selesai
menunggu_pembayaran -> dibatalkan
menunggu_konfirmasi -> dibatalkan
dikirim -> selesai
```

Transisi di luar aturan, termasuk mengubah status ke nilai yang sama, ditolak dengan `409 Conflict`. Status `selesai` dan `dibatalkan` bersifat terminal. Pelanggan dapat mengonfirmasi pesanan menjadi `selesai` ketika pesanan berstatus `dikirim` atau `tiba`.

## Database dan Gambar

Tabel transaksi utama:

| Domain | Tabel |
|---|---|
| Pelanggan | `users` |
| Produk | `products` |
| Keranjang | `keranjang` |
| Kurir/wilayah | `couriers` |
| Metode pembayaran | `payment_methods` |
| Pesanan | `orders` |
| Detail pesanan | `order_items` |

`keranjang` memiliki batas unik pada pasangan pelanggan dan produk. `order_items` menyimpan `nama_produk`, `harga_satuan`, serta `subtotal` sebagai snapshot transaksi. `orders` menyimpan ringkasan biaya, status, jadwal pengantaran, dan kunci idempoten unik. `couriers.tipe` menandai kurir `internal` atau `external`, `couriers.kode` memetakan kurir ke kode RajaOngkir (unik), sedangkan `products.berat_gram` menyimpan berat per produk untuk perhitungan ongkir.

Berkas gambar demo backend disimpan dan dilacak Git di `B/storage/app/public/`; seeder menghubungkan gambar kategori, dua foto produk contoh, dan banner ke berkas tersebut. Route Laravel `/storage/{path}` menyajikan berkas secara langsung, sehingga tidak perlu membuat symlink `public/storage`. Aset logo, banner, font, dan ikon Flutter juga disimpan di `M/assets/` serta direktori platform. Jangan menghapus atau mengganti nama berkas yang dirujuk seeder atau `pubspec.yaml`.

Setelah pull yang memuat perubahan data contoh/seeder, jalankan dari folder backend:

```powershell
php artisan db:seed --no-interaction
```

Perintah tersebut memperbarui data contoh, termasuk referensi gambar, tanpa menghapus database. Jangan gunakan `migrate:fresh` pada database yang berisi data yang ingin dipertahankan.

## Pengujian

Jalankan pengujian backend dari `B`:

```powershell
php artisan test
```

Pengujian terpilih:

```powershell
php artisan test --filter=CheckoutTest
php artisan test --filter=CheckoutConcurrencyTest
php artisan test --filter=PesananStatusTransitionTest
php artisan test --filter=KeranjangTest
php artisan test --filter=KurirTest
php artisan test --filter=ShippingTest
```

Suite backend mencakup validasi checkout, perhitungan server, snapshot transaksi, idempotensi, rollback, keranjang, tarif dan penghapusan kurir, integrasi ongkir dengan HTTP palsu, matriks transisi status, serta checkout konkuren. Pengujian shipping tidak memanggil RajaOngkir secara langsung. Jalankan pengujian frontend dari `M` dengan `flutter analyze` dan `flutter test`. Hasil yang dicatat pada dokumen terdahulu merupakan snapshot dari waktu berbeda; gunakan hasil perintah terbaru sebagai acuan.

### Uji API Checkout dengan Postman

Collection siap impor: [`postman/TaniMart Checkout Tests.postman_collection.json`](./postman/TaniMart%20Checkout%20Tests.postman_collection.json). Collection menyiapkan produk melalui API admin, mengambil token, menguji endpoint publik dan keranjang, lalu memeriksa validasi checkout, stok nol, stok kurang, checkout sukses, rollback, retry idempoten, dan transisi status ilegal.

1. Pastikan database lokal berisi seed dan server berjalan:

   ```powershell
   cd B
   php artisan migrate --seed
   php artisan serve
   ```

2. Di Postman, pilih **Import → File**, lalu impor collection JSON tersebut. Gunakan collection pada database lokal khusus pengujian karena collection membuat beberapa produk baru.
3. Jika URL atau akun berbeda, buka collection **Variables** dan sesuaikan `base_url`, `admin_email`, `admin_password`, `customer_email`, dan `customer_password`. Nilai default memakai `http://127.0.0.1:8000/api` serta akun demo hasil seeder.
4. Buka **Runner**, pilih collection `TaniMart - Checkout Acceptance Tests`, dan jalankan request **berurutan**. Request berikutnya memakai token dan ID yang disimpan otomatis oleh script tes.
5. Semua tes Postman harus berstatus PASS. Simpan bukti dengan screenshot status request dan tab **Test Results**. Uji memakai DB lokal, bukan production.

Status dan bentuk respons yang diuji:

| Skenario | Hasil yang diharapkan |
|---|---|
| Produk stok 0 atau tidak tersedia | HTTP `409`, `code: "409"`, pesan produk habis/tidak tersedia |
| Stok positif tetapi jumlah pesanan melebihi stok | HTTP `409`, pesan stok produk tidak mencukupi |
| Field checkout wajib hilang/tidak valid | HTTP `422`, `errors` memuat nama field yang gagal |
| Checkout sukses | HTTP `201`; stok berkurang sesuai jumlah |
| Item kedua checkout gagal | HTTP `409`; transaksi rollback, stok item pertama dan jumlah order tidak berubah |
| Checkout ulang dengan key dan payload sama | Request pertama `201`, retry `200`, ID sama, hanya satu order |
| Transisi `menunggu_pembayaran` langsung ke `dikirim` | HTTP `409`; status order tetap `menunggu_pembayaran` |

Respons error stok tidak cukup saat ini berbentuk:

```json
{
  "success": false,
  "status": "gagal",
  "code": "409",
  "message": "Stok untuk produk 'Nama Produk' tidak mencukupi",
  "data": null,
  "meta": null
}
```

Contoh bukti stok checkout sukses—ganti ID dan kunci dengan nilai yang terlihat pada Postman:

```sql
SELECT id, nama, stok, tersedia
FROM products
WHERE id = <product_id>;

SELECT id, customer_id, status, idempotency_key, subtotal, ongkir, total_harga
FROM orders
WHERE idempotency_key = '<key_checkout>';

SELECT COUNT(*) AS jumlah_order
FROM orders
WHERE idempotency_key = '<key_checkout>';
```

Catat stok sebelum request (misalnya `10`) dan sesudah checkout 2 unit (harus `8`); `jumlah_order` harus `1`. Untuk rollback, jalankan query produk sebelum dan sesudah request multi-item yang gagal: stok produk pertama harus tetap sama, dan query `orders` berdasarkan key rollback harus menghasilkan nol baris.

Collection mencakup endpoint publik katalog/kategori/banner/kurir/metode pembayaran, endpoint keranjang pelanggan, autentikasi, checkout, riwayat/detail pesanan, serta perubahan status admin. Endpoint CRUD admin, alias endpoint, dan endpoint pengiriman/pembayaran yang tidak ada pada skenario collection dapat diuji dengan pola yang sama: gunakan Bearer token sesuai peran, kirim `Accept: application/json`, periksa status HTTP dan body `status`/`code`, lalu verifikasi efek database bila endpoint mengubah data.

## Troubleshooting

| Masalah | Solusi |
|---|---|
| Emulator Android tidak terhubung ke API | Gunakan `10.0.2.2` alih-alih `127.0.0.1`. |
| HTTP diblokir Android | Untuk pengembangan lokal, aktifkan cleartext traffic di `AndroidManifest.xml`; jangan gunakan konfigurasi ini sebagai pengaturan produksi tanpa pertimbangan keamanan. |
| Foto produk tidak muncul | Pastikan file tersedia di `storage/app/public/`, backend berjalan, dan `API_BASE_URL` serta `APP_URL` menunjuk host backend yang benar. |
| CORS pada Flutter Web | Pastikan route `/storage` disajikan oleh Laravel dengan header CORS. Setelah mengubah konfigurasi, jalankan `php artisan config:clear`. |
| Operasi produk admin mendapat `403` | Login dengan akun berperan `admin`. |
| `GET /shipping/status` mengembalikan `configured: false` | Isi `RAJAONGKIR_ENABLED=true`, API key, dan origin ID di `.env`, lalu jalankan `php artisan config:clear`. |
| Checkout shipping menghasilkan `503` | Integrasi RajaOngkir belum aktif atau kredensial tidak lengkap; periksa konfigurasi backend. |
| Checkout shipping menghasilkan `502` | Periksa koneksi internet, API key, base URL, dan status layanan RajaOngkir. |
| Quote kosong atau berat tidak sesuai | Isi `products.berat_gram` dan `SHIPPING_DEFAULT_WEIGHT_GRAM`; pastikan kurir memiliki `kode` yang valid. |
| Dependensi Flutter bermasalah | Jalankan `flutter clean`, lalu `flutter pub get`. |
| Seeder gagal | Periksa koneksi database pada `.env`, lalu jalankan `php artisan migrate --seed`. |

## Catatan Pengembangan

- Ikuti struktur folder, pola, helper, dan gaya kode yang sudah digunakan.
- Gunakan versi API sesuai dependensi yang terpasang dan jangan mengubah dependensi tanpa persetujuan.
- Validasi perubahan dengan linter, build, atau pengujian terpilih yang relevan; tambahkan pengujian untuk perubahan perilaku.
- Jangan memasukkan kredensial atau rahasia ke repositori.
- Gunakan perintah Artisan dengan `--no-interaction` bila menjalankan perintah otomatis.
- Untuk kode PHP, gunakan tipe parameter dan tipe kembalian eksplisit serta kurung kurawal pada struktur kontrol.
- Perubahan dokumentasi saja tidak memerlukan validasi kode.

## Aset Launch Screen Flutter

Aset launch screen dapat diganti dengan berkas gambar yang diinginkan. Di macOS, aset juga dapat dikelola melalui project Xcode pada `ios/Runner.xcworkspace`, di bagian `Runner/Assets.xcassets`. Perintah menjalankan frontend tetap dilakukan dari folder `M`:

```shell
flutter pub get
flutter test
flutter run
```

## Demonstrasi dan Lisensi

Tautan video demonstrasi (maksimal lima menit): 
Demonstrasikan menjalankan backend dan Flutter, registrasi/login, katalog, keranjang, checkout, riwayat pesanan, satu skenario galat, dan panel admin.

Dikembangkan untuk keperluan pendidikan (UTS mata kuliah PAPB dan SisTer).

## Kontribusi

Pengembangan TaniMart dilakukan secara kolaboratif. Setiap anggota tim dapat berkontribusi dengan alur kerja Git berikut:

1. `git pull origin main` (Mengambil update terbaru dari tim/server).
2. Lakukan perubahan / perbaikan fitur pada file yang ditugaskan.
3. `git add .` (Menyiapkan file yang diubah).
4. `git commit -m "pesan commit Anda"` (Menyimpan perubahan secara lokal dengan format pesan yang jelas).
5. `git push origin main` (Mengirim hasil kerja ke repositori server).

Gunakan pesan commit yang deskriptif (misal: `feat:`, `fix:`, `test:`, `docs:`) agar setiap perubahan mudah dipahami dan ditelusuri riwayatnya.

## Anggota Kelompok 4

| No | Nama Lengkap | NIM | Peran |
| :---: | :--- | :---: | :---: |
| 1 | Yudhistira Empi | 24102023 | Ketua |
| 2 | Asmaratungga Avenda D.P. | 24102006 | Anggota |
| 3 | Eka Yuvita Sari Widya Diningrum | 24102008 | Anggota |
| 4 | Hikmah Nutriana | 24102011 | Anggota |
| 5 | M. Adzahahabi Putra Darmawan | 24102013 | Anggota |
| 6 | Moh Farhan Ali | 24102016 | Anggota |
| 7 | Fera Adelia | 24102032 | Anggota |
