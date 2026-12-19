# Panduan Instalasi Lokal TaniMart (Windows)

Panduan ini disusun agar **TaniMart** (`TokoTani_Backend` + `TokoTani_Frontend`) dapat dijalankan di laptop Windows lain dari hasil `git clone` tanpa error konfigurasi.

---

## 1. Kebutuhan Software & Versi

| Komponen | Versi Direkomendasikan | Cara Cek Versi |
|---|---|---|
| **PHP** | `^8.3` (ekstensi: `pdo_mysql`, `mbstring`, `openssl`, `curl`, `fileinfo`, `gd`, `zip`, `intl`) | `php -v` |
| **Composer** | `2.x` | `composer -V` |
| **MySQL / MariaDB** | MySQL `8.x` atau MariaDB `10.6+` | `mysql --version` |
| **Node.js & NPM** | Node `18+` / `20+` (untuk aset Filament/Vite jika diperlukan) | `node -v` & `npm -v` |
| **Flutter SDK** | `3.24+` (Dart SDK `^3.12.2`) | `flutter --version` |
| **Java Development Kit (JDK)** | **JDK 17** (`JavaVersion.VERSION_17` pada Gradle) | `java -version` |
| **Android Studio & SDK** | Android Studio terbaru + Android SDK Platform Tools | `flutter doctor` |
| **Git** | `2.x` | `git --version` |

---

## 2. Clone Repository

```powershell
git clone <URL_REPOSITORY_ANDA>
cd UTS
```

---

## 3. Setup Backend (`TokoTani_Backend`)

Anda dapat menjalankan `setup_backend.bat` atau mengikuti langkah manual berikut:

```powershell
cd TokoTani_Backend
composer install
copy .env.example .env
php artisan key:generate
```

### Konfigurasi `.env`

Buka `TokoTani_Backend\.env` dan isi variabel berikut sesuai laptop Anda (jangan pernah commit `.env` ke Git):

- **Database:**
  - `DB_CONNECTION=mysql`
  - `DB_HOST=127.0.0.1`
  - `DB_PORT=3306`
  - `DB_DATABASE=tanimart`
  - `DB_USERNAME=root`
  - `DB_PASSWORD=` *(isi jika MySQL Anda memakai password)*
- **App URL:**
  - `APP_URL=http://127.0.0.1:8000`
- **RajaOngkir Komerce V2:**
  - `RAJAONGKIR_ENABLED=true`
  - `RAJAONGKIR_API_KEY=<API_KEY_RAJAONGKIR_ANDA>`
  - `RAJAONGKIR_BASE_URL=https://rajaongkir.komerce.id/api/v1`
  - `RAJAONGKIR_ORIGIN_ID=<ID_ORIGIN_GUDANG>`
- **Midtrans Sandbox:**
  - `MIDTRANS_IS_PRODUCTION=false`
  - `MIDTRANS_MERCHANT_ID=<MERCHANT_ID_SANDBOX>`
  - `MIDTRANS_SERVER_KEY=<SERVER_KEY_SANDBOX>`
  - `MIDTRANS_BASE_URL=https://api.sandbox.midtrans.com`
  - `MIDTRANS_ENABLED_BANKS=bca,bni,bri,mandiri,permata,qris,gopay,shopeepay`

### Buat Database, Migration, Seeder & Storage Link

1. Buat database `tanimart` di MySQL/MariaDB.
2. Jalankan migration, seeder, dan storage link:

```powershell
php artisan migrate --seed
php artisan storage:link
```

### Menjalankan Backend

Jalankan server Laravel (gunakan `--host=0.0.0.0` agar bisa diakses perangkat fisik di jaringan Wi-Fi yang sama):

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

Untuk simulasi pengiriman otomatis (`DeliverOrderSimulation`), jalankan queue worker di terminal terpisah:

```powershell
php artisan queue:work
```

---

## 4. Setup Frontend (`TokoTani_Frontend`)

Anda dapat menjalankan `setup_flutter.bat` atau mengikuti langkah manual berikut:

```powershell
cd TokoTani_Frontend
flutter pub get
```

### Pengaturan Base URL API (`ApiConfig`)

`lib/core/config/api_config.dart` otomatis memilih URL sesuai target:
- **Android Emulator:** `http://10.0.2.2:8000/api` (default)
- **Web / Windows Desktop:** `http://127.0.0.1:8000/api` (default)
- **Perangkat Fisik Android:** gunakan IP lokal laptop Anda melalui `--dart-define`:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
```

---

## 5. Pengujian

```powershell
# Backend
cd TokoTani_Backend
php artisan test

# Frontend
cd TokoTani_Frontend
flutter analyze
flutter test
```

---

## 6. Troubleshooting Umum

1. **Gambar produk tidak muncul di Android Emulator:** Pastikan `php artisan storage:link` sudah dijalankan dan `APP_URL` sesuai.
2. **Gagal koneksi dari HP fisik:** Pastikan HP dan laptop berada di Wi-Fi yang sama, Laravel dijalankan dengan `--host=0.0.0.0`, dan port `8000` tidak diblokir Windows Firewall.
3. **Gradle error versi Java:** Pastikan `JAVA_HOME` mengarah ke **JDK 17**.
