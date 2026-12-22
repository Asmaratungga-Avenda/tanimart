# Panduan Konfigurasi Google OAuth, Notifikasi Real-Time & Deployment VPS

Dokumentasi ini melengkapi `SETUP_LOCAL.md` untuk kebutuhan eksternal **TaniMart** (`B/` Laravel 13 + Filament, `M/` Flutter Android). **Jangan pernah memasukkan secret atau credential asli ke Git.**

---

## 1. Google Sign-In (OAuth 2.0)

### Backend (`B/.env`)
Endpoint yang tersedia: `POST /api/auth/google` (payload: `{ "id_token": "<GOOGLE_ID_TOKEN>" }`).
Server memverifikasi `aud`, `iss`, `exp`, dan `email_verified` melalui `oauth2.googleapis.com/tokeninfo`.

Tambahkan ke `B/.env`:
```env
GOOGLE_CLIENT_ID=<WEB_OAUTH_CLIENT_ID.apps.googleusercontent.com>
GOOGLE_CLIENT_SECRET=<OPTIONAL_CLIENT_SECRET>
```

### Android (`M/`)
1. Buat project di [Google Cloud Console](https://console.cloud.google.com/).
2. Buat OAuth Client ID tipe **Web** (nilainya dipakai di `GOOGLE_CLIENT_ID` backend).
3. Buat OAuth Client ID tipe **Android** dengan package name dari `M/android/app/build.gradle.kts` (`com.example.tokotani`) dan fingerprint **SHA-1** debug/release keystore Anda.
4. Setelah dependency `google_sign_in` diaktifkan pada perangkat nyata, kirim `idToken` hasil Google Sign-In ke `context.read<AuthProvider>().signInWithGoogle(idToken)`.

---

## 2. Notifikasi Real-Time (Laravel Reverb + Queue Worker + FCM)

### Backend (`B/.env`)
```env
BROADCAST_CONNECTION=reverb
QUEUE_CONNECTION=database

REVERB_APP_ID=<APP_ID>
REVERB_APP_KEY=<APP_KEY>
REVERB_APP_SECRET=<APP_SECRET>
REVERB_HOST=103.247.10.222
REVERB_PORT=8080
REVERB_SCHEME=http
```

### Supervisor (Queue Worker & Reverb di VPS)
```ini
[program:tanimart-queue]
command=php /path/to/B/artisan queue:work --sleep=3 --tries=3
autostart=true
autorestart=true
user=www-data

[program:tanimart-reverb]
command=php /path/to/B/artisan reverb:start --host=0.0.0.0 --port=8080
autostart=true
autorestart=true
user=www-data
```

### Firebase Cloud Messaging (Android)
1. Buat project Firebase, daftarkan package Android, dan unduh `google-services.json` ke `M/android/app/` (pastikan tetap di `.gitignore` jika memuat konfigurasi privat).
2. Simpan kredensial service account Firebase hanya di server backend (`B/storage/app/private/firebase-credentials.json`, jangan commit ke Git).
3. Jalankan uji end-to-end pada perangkat fisik Android untuk memastikan push notification diterima saat aplikasi aktif, background, dan tertutup.

---

## 3. Rencana Deployment Sinkronisasi Dua Backend & Load Balancer

Infrastruktur:
- **VPS2 (Backend 1):** `103.253.212.3` / `10.0.173.135`
- **VPS3 (Backend 2):** `80.43.2.37` / `10.0.181.63`
- **VPS4 (Load Balancer):** `103.247.10.222`

> **Penting:** Backup database MySQL sebelum menjalankan migrasi di server produksi. Jangan menjalankan `migrate:fresh` atau `db:wipe`.

Jalankan secara berurutan di **VPS2** lalu **VPS3** (setelah perubahan disetujui & di-push ke `main`):
```bash
cd /path/to/tanimart/B
git pull origin main
composer install --no-dev --optimize-autoloader
php artisan migrate --force
php artisan config:cache
php artisan route:cache
php artisan view:cache
```

Verifikasi melalui Load Balancer (**VPS4**):
```bash
curl -i http://103.247.10.222/up
curl -i http://103.247.10.222/api/products
```
