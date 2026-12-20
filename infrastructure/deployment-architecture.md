# TaniMart — Deployment Architecture (Persiapan, BELUM Diimplementasikan)

Tanggal: **2026-12-20**  
Status: **rancangan & audit kesiapan**. Tidak ada paket aplikasi (PHP/Nginx/MariaDB/Redis/Composer) yang diinstal dan tidak ada perubahan kode aplikasi yang dilakukan. Deployment penuh **BLOCKED** oleh perbaikan private network VPS 1 dan keputusan-keputusan di §9.

## 1. Ringkasan eksekusi saat ini

| Komponen | Kondisi aktual di 4 VPS |
|---|---|
| TaniMart backend (`B/`) | **Belum ter-deploy** di VPS mana pun |
| Flutter app (`M/`) | Hanya build lokal oleh pengembang; tidak ada artefak di server |
| Web server / PHP / DB / Redis / Composer | **Tidak terpasang** di semua VPS (`rpm -q` kosong) |
| Port listening | Hanya `sshd:22` (publik) dan `chronyd:323` (loopback) |
| DNS domain aplikasi | `api.tanimart.id` → **NXDOMAIN**; `tanimart.com`, `www.tanimart.com`, `api.tanimart.com` → IP AWS (`13.223.25.84`, `54.243.117.197` + IPv6), **bukan** IP VPS Rumahweb |
| Sertifikat TLS | Belum ada |
| Private network VPS 1 | **Terisolasi L2** (lihat `network-audit.md`) — tidak bisa dipakai untuk koneksi app1/app2 → DB VPS 1 |

## 2. Audit kesiapan aplikasi (`B/` Laravel, `M/` Flutter)

### 2.1 Stack & dependensi

| Item | Temuan |
|---|---|
| Backend | Laravel `^13.17`, PHP `^8.3`, Filament `^5.11` (panel admin `/admin`), Laravel Sanctum `^4.3` |
| Dev database | `.env` lokal: `DB_CONNECTION=sqlite` + `B/database/database.sqlite` (tidak di-commit; `.gitignore` mencakup `.env`, `/vendor`, dsb.) |
| `.env` di repo | **Tidak ter-track**; hanya `B/.env.example` yang ter-track. `.env` lokal berisi `APP_ENV=local`, `APP_DEBUG=true`, `APP_URL=http://localhost:8000`, `MAIL_MAILER=log`, nilai secret lokal (tidak ditampilkan). |
| Migration | 28 file migrasi; migrasi awal membuat tabel `users`, `password_reset_tokens`, `sessions`, `cache`, `cache_locks`, `jobs`, `job_batches`, `failed_jobs` → driver `SESSION_DRIVER=database`, `CACHE_STORE=database`, `QUEUE_CONNECTION=database` sudah didukung tanpa tabel tambahan. |
| Antrean (queue) | Ada job `DeliverOrderSimulation` (`ShouldQueue`, delayed) yang di-dispatch dari `CheckoutController` dan panel Filament saat status `dikirim`. **Butuh queue worker** (`php artisan queue:work`). |
| Simulasi pengiriman | `config/delivery.php`: `DELIVERY_SIMULATION_ENABLED` default `true`; komentar config menyatakan **di produksi harus `false`** (pengiriman diatur nyata oleh admin/kurir). |
| Upload gambar | Filament `FileUpload` dan `HandleImageStorage` memakai disk `public` → **lokal** `storage/app/public/{products,categories,banners}`. Route `/storage/{path}` (`routes/web.php`) membaca `Storage::disk('public')`. |
| Gambar seed | Ter-commit di repo pada `storage/app/public/...` dan salinan di `public/storage/...` (39 file di `public/storage`); `public/storage` adalah **direktori biasa**, bukan symlink. |
| Session admin | Filament memakai session + cookie terenkripsi `APP_KEY`; driver `database` → bisa dipakai lintas replica **jika** DB bersama dan `APP_KEY` sama. |
| Sanctum API | Token disimpan di DB (`personal_access_tokens`) → stateless, cocok untuk 2 replica. |
| Endpoint webhook | `POST /api/midtrans/notification` (`throttle:120,1`), verifikasi signature SHA512(`order_id`+`status_code`+`gross_amount`+`server_key`) dan `merchant_id`; update DB dalam transaksi `lockForUpdate` → aman lintas replica. **Tidak** memakai `MIDTRANS_NOTIFICATION_SECRET` (variabel ini ada di `.env` lokal tapi tidak dipakai di kode/config — jangan diandalkan). |
| Endpoint admin | Panel Filament di `/admin` (login session). Root `/` redirect ke `/admin/login`. |
| `routes/api.php` | API di prefix `/api` (default Laravel), termasuk health check `/up` (di `bootstrap/app.php`). |
| Trusted proxy | `bootstrap/app.php` **belum** mengatur `trustProxies`. Di belakang LB, Laravel akan melihat `REMOTE_ADDR` = IP LB untuk semua request → rate limiter (`throttle:...`) salah menghitung IP klien (semua user berbagi kuota 120/menit → risiko 429 massal), URL redirect/skema bisa salah. **Perlu perubahan kode** (lihat §6.2). |
| `storage:link` | Karena `public/storage` direktori biasa berisi file ter-commit, **jangan** jalankan `php artisan storage:link` tanpa memeriksa; route `/storage/{path}` sudah melayani file dari `storage/app/public`. |
| Flutter config | `M/lib/core/config/api_config.dart`: `API_BASE_URL` via `--dart-define`; default dev `10.0.2.2:8000` / `127.0.0.1:8000`. README menyarankan build produksi `--dart-define=API_BASE_URL=https://api.tanimart.id/api` (domain belum ada DNS-nya). |
| Flutter secrets | Tidak ditemukan server key / API key Midtrans maupun RajaOngkir di `M/lib` — hanya pemanggilan endpoint backend dan label UI. Integrasi pembayaran & ongkir sepenuhnya di backend (sesuai README). |
| Android cleartext | `M/android/app/src/main/AndroidManifest.xml`: `android:usesCleartextTraffic="true"` — sebaiknya dihapus/di-set `false` untuk rilis produksi (HTTPS-only). |
| Env production yang belum diisi | `.env` lokal sama dengan `.env.example` untuk banyak nilai non-rahasia (`APP_ENV=local`, `DB_CONNECTION=sqlite`, `APP_URL=http://localhost:8000`, `SESSION_DOMAIN=null`, `MAIL_MAILER=log`, `FILESYSTEM_DISK=local`). Semua harus diubah untuk produksi (daftar di `deployment-guide.md` §3). |

### 2.2 Temuan keamanan/operasional aplikasi yang perlu ditindaklanjuti

| # | Temuan | Dampak | Rekomendasi |
|---|---|---|---|
| A1 | PHP `^8.3` dibutuhkan, tetapi AppStream AlmaLinux 8 di VPS hanya menyediakan module stream PHP `7.2` (default), `7.3`, `7.4`, `8.0`, `8.2` (dicek `dnf module list php` di tani-app1) | PHP 8.3 tidak bisa dipasang dari repo resmi AlmaLinux 8 | Gunakan repo pihak ketiga **Remi** (`php:remi-8.3`) atau kompilasi manual — butuh persetujuan. Jangan turunkan versi PHP tanpa mengubah `composer.json` (tidak disarankan). |
| A2 | MariaDB AppStream = `10.3.39` (cukup lama), Redis AppStream = `5.0.3`, Nginx AppStream = `1.14.1`, Certbot EPEL = `1.22.0` | Versi lama; cek kompatibilitas Laravel 13 | Verifikasi requirement resmi Laravel 13; pertimbangkan repo resmi MariaDB/Remi bila perlu (approval). Redis tidak wajib jika memakai driver `database`. |
| A3 | Queue job `DeliverOrderSimulation` butuh worker; saat ini tidak ada worker di VPS | Pesanan berstatus `dikirim` tidak otomatis berubah `tiba` bila simulasi aktif; job menumpuk di tabel `jobs` | Jalankan worker systemd di satu node (app1) atau nonaktifkan simulasi produksi (`DELIVERY_SIMULATION_ENABLED=false`) dan tetap jalankan worker agar antrean bersih. |
| A4 | Upload gambar tersimpan lokal di server yang menangani request | Di 2 replica tanpa shared storage: upload via app1 tidak ditemukan di app2 (gambar 404) | Shared storage: NFS dari VPS 1 (butuh private network — BLOCKED) atau object storage S3 (butuh perubahan kode karena disk `public` hardcoded lokal). |
| A5 | `usesCleartextTraffic="true"` di Android | APK mengizinkan HTTP polos | Set `false`/hapus setelah HTTPS aktif. |
| A6 | `trustProxies` belum diatur | Rate limit salah (semua user dianggap IP LB), URL/skema salah di balik TLS LB | Tambahkan `trustProxies(at: ['10.0.174.205'])` di `bootstrap/app.php` (perubahan kode, belum dilakukan). |
| A7 | Domain/README build Flutter memakai `api.tanimart.id` yang NXDOMAIN; `tanimart.com` mengarah ke AWS | Aplikasi tidak bisa mencapai VPS; TLS tidak bisa diterbitkan | Tetapkan domain final dan A/AAAA record ke `103.247.10.222` (tani-lb). |
| A8 | Secret lokal di `.env` (Midtrans sandbox, RajaOngkir key, dll.) | Jangan sampai terbawa/ter-commit ke server/repo | `.env` tidak ter-track; untuk produksi buat secret baru dan rotasi key lama. Jangan pernah menampilkan isi `.env`. |

## 3. Arsitektur target (4 VPS)

```text
                          Internet / Flutter app / Midtrans webhook
                                          |
                                          | HTTPS 443 (TLS termination)
                                          | HTTP 80 -> redirect + ACME
                                          v
                        +-----------------------------------+
                        |  tani-lb (VPS 4)                  |
                        |  public 103.247.10.222            |
                        |  Nginx + Certbot                  |
                        |  upstream: app1:80, app2:80       |
                        +-----------------------------------+
                            |  private 10.174.205 (eth1) |
                 +----------+----------------------------+----------+
                 |  private network 10.0.160.0/19 (L2)                |
                 v                                                    v
   +-------------------------------+                +-------------------------------+
   | tani-app1 (VPS 2)             |                | tani-app2 (VPS 3)             |
   | private 10.0.173.135          |                | private 10.0.181.63           |
   | Nginx + PHP-FPM Laravel app   |                | Nginx + PHP-FPM Laravel app   |
   | (replica stateless)           |                | (replica stateless)           |
   +-------------------------------+                +-------------------------------+
                 \                                            /
                  \  MySQL 3306 (+ NFS 2049 opsional)         /
                   v                                          v
                        +-----------------------------------+
                        |  tani-laravel (VPS 1)             |
                        |  private 10.0.171.185             |
                        |  MariaDB/MySQL (data + session +  |
                        |  cache + queue), queue worker,    |
                        |  (opsional Redis, NFS server)     |
                        |  public 203.194.115.190 (tidak    |
                        |  melayani HTTP publik)            |
                        +-----------------------------------+
```

**Status arsitektur target: BLOCKED** — panah LB → app1/app2 dan app1/app2 → VPS 1 melewati `eth1`; LB↔app1/app2 saat ini OK, tetapi **VPS 1 (`10.0.171.185`) terisolasi di L2** sehingga app1/app2 tidak bisa menghubungi DB/NFS di VPS 1 sampai Rumahweb memperbaiki (lihat `network-audit.md`, `network-repair.md`).

Alternatif peran yang setara:
- Menempatkan seluruh stack Laravel + DB di VPS 1 lalu LB → VPS 1 publik (tanpa private network VPS 1). Ini hanya **single-node**, tidak memanfaatkan app1/app2, dan tidak HA; dapat menjadi staging darurat, tetapi tidak disarankan untuk target akhir 4 VPS. Belum diputuskan/dilakukan.
- Menjadikan app1/app2 sebagai replica Laravel dan DB di VPS 1 adalah desain yang paling sesuai dengan konfigurasi firewall & nama server, bergantung pada perbaikan provider.

## 4. Matriks komunikasi yang dibutuhkan (target)

| Dari | Ke | Port | Protokol | Lewat | Status saat ini |
|---|---|---|---|---|---|
| Internet | tani-lb 103.247.10.222 | 80/443 | TCP | public | Belum dibuka/terpasang |
| tani-lb 10.0.174.205 | app1 10.0.173.135 | 80 | TCP | private | Jalur jaringan OK; Nginx belum ada |
| tani-lb | app2 10.0.181.63 | 80 | TCP | private | Jalur jaringan OK; Nginx belum ada |
| app1/app2 | tani-laravel 10.0.171.185 | 3306 | TCP | private | **BLOCKED** (isolasi L2 VPS 1) |
| app1/app2 | tani-laravel 10.0.171.185 | 2049 (NFS, opsional) | TCP | private | **BLOCKED** |
| app1/app2 | tani-laravel 10.0.171.185 | 6379 (Redis, opsional) | TCP | private | **BLOCKED** |
| app1/app2 | api.midtrans.com, rajaongkir.komerce.id | 443 | TCP | public egress | Egress HTTPS OK |
| Admin (SSH) | semua VPS | 22 | TCP | public | OK (key-only + fail2ban) |
| Midtrans (webhook) | `https://<domain>/api/midtrans/notification` | 443 | TCP | public → LB | Menunggu DNS + LB + app |

## 5. Shared-state & skalabilitas 2 replica app

| Data / fungsi | Konfigurasi saat ini | Shared lintas app1/app2? | Kebutuhan / catatan |
|---|---|---|---|
| Database utama | Dev: SQLite lokal | ❌ | Produksi **wajib MySQL/MariaDB** di VPS 1 (`DB_CONNECTION=mysql`, `DB_HOST=10.0.171.185`). SQLite tidak boleh dipakai bersama lewat jaringan (lock/konflik). |
| Session admin Filament | `SESSION_DRIVER=database` | ✅ jika DB bersama + `APP_KEY` sama + `SESSION_DOMAIN` benar | Cookie terenkripsi dengan `APP_KEY`; app1 & app2 harus memakai `APP_KEY` identik. |
| Cache (termasuk cache RajaOngkir) | `CACHE_STORE=database` | ✅ jika DB bersama | Tidak perlu Redis pada tahap awal. |
| Queue (`DeliverOrderSimulation`) | `QUEUE_CONNECTION=database` | ✅ (tabel `jobs` bersama) | Jalankan **satu** worker di app1 (atau node khusus). Set `DELIVERY_SIMULATION_ENABLED=false` di produksi. |
| Token Sanctum | tabel DB | ✅ | Stateless Bearer token; tidak perlu sticky session untuk API. |
| Rate limiting `throttle:*` | Cache database + IP klien | ⚠️ | Perlu `trustProxies` di app agar IP klien asli dari `X-Forwarded-For` LB terbaca; jika tidak, semua request dianggap dari IP LB. |
| Upload gambar produk/kategori/banner | `Storage::disk('public')` → `storage/app/public` lokal | ❌ **TIDAK shared** | **Blocker fungsional** untuk 2 replica. Opsi: (a) **NFS**: VPS 1 export `storage/app/public` → mount di app1 & app2 (butuh private network VPS 1; SELinux disabled sehingga tidak ada isu label NFS saat ini); (b) **S3-compatible object storage**: butuh mengubah `config/filesystems.php` + route `/storage/{path}` + model agar memakai disk S3 (di luar lingkup dokumen ini, perlu approval & pengujian); (c) menjalankan app hanya di 1 server (mengorbankan HA). |
| Gambar seed ter-commit | Ada di repo (`storage/app/public` & `public/storage`) | ✅ identik di setiap deploy | Jangan menghapus `public/storage` yang ter-track. `storage:link` tidak diperlukan karena ada route `/storage/{path}`. |
| Log aplikasi | `LOG_CHANNEL=stack`, `LOG_LEVEL=debug` (dev) | Lokal per server | Produksi: `LOG_LEVEL=warning`/`info`, pertimbangkan `daily` atau kirim ke journal; kumpulkan log terpusat opsional. |
| `.env` / `APP_KEY` | Lokal | Harus disiapkan manual | Salin `.env` produksi yang sama (kecuali tidak ada perbedaan per node) ke app1 & app2; jaga permission 600 owner deploy/nginx. `APP_KEY` harus sama persis. |
| Kode aplikasi | Repo Git | ✅ | Deploy artefak/release yang sama ke app1 & app2 (commit yang sama). `public/css/fonts/js` Filament sudah ter-commit. |
| Scheduler | Tidak ada jadwal di `routes/console.php` | — | Tidak perlu cron scheduler untuk fitur saat ini; hanya queue worker (untuk delayed job). Jika nanti ada task terjadwal, jalankan `schedule:work` di satu node. |

## 6. Detail teknis yang perlu disiapkan sebelum/saat deploy

### 6.1 Domain & TLS
- DNS saat ini: `tanimart.com`, `www.tanimart.com`, `api.tanimart.com` → `13.223.25.84`, `54.243.117.197` (+ IPv6 AWS); `api.tanimart.id` → NXDOMAIN; `tanimart.id` → `188.165.37.53`.
- Rekomendasi: gunakan subdomain khusus (mis. `api.tanimart.id` atau `app.tanimart.id`) dengan **A record → 103.247.10.222** (tani-lb) — dan AAAA hanya jika IPv6 LB sudah dipastikan. Domain harus dikelola pemilik DNS (di luar akses VPS).
- TLS: Let's Encrypt via `certbot` di tani-lb (paket EPEL tersedia: `certbot 1.22.0`, `python3-certbot-nginx`). TLS terminate di LB; koneksi LB→app1/app2 HTTP di private network (eth1). Untuk produksi ketat, opsi TLS end-to-end bisa ditambahkan kemudian (self-signed/internal CA di app) — tidak diperlukan untuk tahap awal karena eth1 private.
- Flutter build produksi: `flutter build apk --dart-define=API_BASE_URL=https://<domain>/api` (dan iOS/Web sesuai target).
- Midtrans Dashboard: set Notification URL ke `https://<domain>/api/midtrans/notification`; gunakan kredensial produksi sesuai `MIDTRANS_IS_PRODUCTION=true`.

### 6.2 Perubahan kode yang diperlukan (belum dilakukan)
Di `B/bootstrap/app.php`, dalam `withMiddleware`:
```php
$middleware->trustProxies(at: ['10.0.174.205']); // IP private tani-lb
```
Ini membuat `$request->ip()`, `secure()`/URL generation, dan rate limiter mengenali `X-Forwarded-*` dari LB. (Alternatif: `at: '*'` hanya jika akses langsung ke port 80 app server benar-benar ditutup dari publik — tetap disarankan eksplisit IP LB.)
Di `M/android/app/src/main/AndroidManifest.xml`: hapus `android:usesCleartextTraffic="true"` setelah HTTPS aktif.
Opsional (jika memilih object storage): ubah disk `public`/route `/storage/{path}` agar memakai S3; ini perubahan aplikasi yang perlu diuji terpisah.

### 6.3 Kapasitas & tuning awal
| Server | RAM/Swap | Peran | Catatan kapasitas |
|---|---|---|---|
| tani-laravel | 2.2 GiB / 255 MiB | MariaDB (+ opsi NFS/Redis) | Jika hanya DB + worker: `innodb_buffer_pool_size` ±512–768M, sisanya untuk OS/cache. Jangan jalankan PHP-FPM + DB berat bersamaan di 2.2 GiB tanpa tuning. |
| tani-app1/app2 | 2.2 GiB / 255 MiB | Nginx + PHP-FPM | `pm.max_children` ±15–20 (mulai dari 10, pantau RSS); OPcache aktif. |
| tani-lb | 950 MiB / 255 MiB | Nginx + Certbot | Cukup untuk TLS termination & reverse proxy; jangan pasang PHP/DB di sini. |

## 7. Strategi bertahap yang disarankan (setelah semua prasyarat)

1. **Tunggu perbaikan Rumahweb** untuk private network VPS 1; validasi ulang ping/ARP/TCP ke 10.0.171.185 (lihat `network-repair.md` §5).
2. Siapkan DNS subdomain → 103.247.10.222 dan siapkan `.env` produksi (secret di luar repo).
3. Instal stack dasar di tani-laravel (MariaDB, opsional Redis/NFS) dan app1/app2 (Nginx, PHP 8.3 via Remi, Composer), lalu tani-lb (Nginx, Certbot). Semua perubahan firewall mengikuti `firewall-matrix.md` §4 dengan persetujuan.
4. Migrasi DB + buat admin (tanpa seeder demo), deploy kode ke app1/app2, samakan `APP_KEY`, aktifkan storage sharing, queue worker di app1.
5. Terbitkan sertifikat TLS di LB, aktifkan HTTPS, uji health check & failover.
6. Build Flutter dengan `API_BASE_URL=https://<domain>/api`; uji end-to-end; atur webhook Midtrans.
7. Jalankan checklist `deployment-guide.md` §9 dan update dokumen ini dengan hasil aktual.
