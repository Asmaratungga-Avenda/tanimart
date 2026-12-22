# TaniMart — Deployment Guide (Rencana Eksekusi, BELUM Dijalankan)

Tanggal: **2026-12-20**  
Dokumen ini adalah **panduan langkah demi langkah yang belum dieksekusi**. Tidak ada perintah di dokumen ini yang dijalankan pada 4 VPS (selain audit/backup/hardening yang tercatat di dokumen lain). Jalankan hanya setelah prasyarat §1 terpenuhi dan dengan persetujuan pengguna.

Dokumen terkait: `deployment-architecture.md` (desain & temuan aplikasi), `firewall-matrix.md` (aturan port), `network-repair.md` (blocker VPS 1), `troubleshooting.md`.

## 1. Prasyarat & blocker (wajib beres sebelum mulai)

| # | Prasyarat | Status 2026-12-20 | Tindakan |
|---|---|---|---|
| P1 | Private network VPS 1 (`10.0.171.185`) reachable dari app1/app2 | ❌ **BLOCKED** (isolasi L2 provider) | Kirim laporan `network-audit.md` §6 ke Rumahweb; validasi ulang dengan checklist `network-repair.md` §5 |
| P2 | Domain final (mis. `api.tanimart.id` / `app.tanimart.id`) A/AAAA → `103.247.10.222` | ❌ Belum ada DNS (`api.tanimart.id` NXDOMAIN; `tanimart.*` → IP AWS) | Pemilik DNS membuat record A ke IP publik tani-lb; tunggu propagasi |
| P3 | Ketersediaan PHP 8.3 (composer butuh `^8.3`) | ⚠️ AppStream AlmaLinux 8 hanya sampai PHP 8.2 | Minta persetujuan memakai repo Remi (`php:remi-8.3`) atau alternatif lain |
| P4 | Keputusan shared uploads (NFS VPS 1 vs object storage S3) | ⚠️ Belum diputuskan | Lihat `deployment-architecture.md` §5; NFS paling sedikit mengubah kode tapi butuh P1 |
| P5 | Persetujuan instalasi paket & aturan firewall aplikasi | ⚠️ Belum | Approval terpisah; backup firewalld/konfigurasi sebelum perubahan |
| P6 | Perubahan kode kecil (trustProxies, Android cleartext) | ⚠️ Belum | Commit terpisah yang direview; lihat §3.4 dan `deployment-architecture.md` §6.2 |
| P7 | `.env` produksi & rotasi secret (APP_KEY, DB, Midtrans, RajaOngkir) | ⚠️ Belum | Siapkan di luar repo; jangan pernah commit/print secret |
| P8 | Backup & maintenance window (update OS 8.9 → terbaru) | ⚠️ Belum | Backup `/root/backups/tanimart-20261220` sudah ada; jadwalkan window |

## 2. Ringkasan peran server & paket

| Server | Peran | Paket utama |
|---|---|---|
| tani-laravel (VPS 1) | Database + queue worker (+ opsional Redis/NFS) | `mariadb-server`, (opsional `redis`, `nfs-utils`), `php-cli`/`php` 8.3 + ekstensi untuk worker (atau worker di app1 — pilih satu node) |
| tani-app1 (VPS 2) | Replica Laravel + queue worker | `nginx`, PHP 8.3 (`php-fpm`, `php-cli`, `php-mysqlnd`, `php-mbstring`, `php-xml`, `php-curl`, `php-zip`, `php-gd`, `php-intl`, `php-bcmath`, `php-opcache`), `composer`, `git`/`rsync`, `nfs-utils` (jika NFS) |
| tani-app2 (VPS 3) | Replica Laravel | Sama dengan app1 (tanpa worker) |
| tani-lb (VPS 4) | Load balancer + TLS | `nginx`, `certbot`, `python3-certbot-nginx` |

Semua VPS sudah memiliki EPEL (`epel-release`) dari instalasi fail2ban; `certbot` tersedia di EPEL. Verifikasi ulang ketersediaan paket sebelum instalasi.

## 3. Langkah persiapan aplikasi (sebelum menyentuh server)

### 3.1 Build & artefak
- Deploy dari commit Git yang sama ke app1 & app2 (`B/`), mis. ke `/var/www/tanimart`.
- Jalankan `composer install --no-dev --optimize-autoloader --no-interaction` di server (butuh PHP 8.3 + ekstensi).
- Jangan menyalin `vendor/` dari Windows; jangan menyalin `.env` lokal (berisi konfigurasi dev SQLite & secret dev).

### 3.2 Template `.env` produksi (nilai rahasia diisi manual, JANGAN ditulis di dokumen/commit)

```dotenv
APP_NAME=TaniMart
APP_ENV=production
APP_KEY=            # base64:... — generate SEKALI di satu mesin, salin IDENTIK ke app1 & app2
APP_DEBUG=false
APP_URL=https://<domain-final>
APP_LOCALE=id

DB_CONNECTION=mysql
DB_HOST=10.0.171.185
DB_PORT=3306
DB_DATABASE=tanimart
DB_USERNAME=tanimart_app
DB_PASSWORD=        # secret dari pembuatan user DB
# DB_CONNECTION=sqlite / database/database.sqlite HANYA untuk dev, JANGAN di produksi

SESSION_DRIVER=database
SESSION_LIFETIME=120
SESSION_ENCRYPT=false
SESSION_SECURE_COOKIE=true
SESSION_SAME_SITE=lax
SESSION_DOMAIN=<domain-final>

CACHE_STORE=database
QUEUE_CONNECTION=database
FILESYSTEM_DISK=local
BROADCAST_CONNECTION=log

LOG_CHANNEL=stack
LOG_LEVEL=warning
MAIL_MAILER=log       # ganti ke smtp jika email transaksional dipakai

DELIVERY_SIMULATION_ENABLED=false
DELIVERY_SIMULATION_SECONDS=5

RAJAONGKIR_ENABLED=true
RAJAONGKIR_API_KEY=   # key produksi/rotasi dari dashboard Komerce (jangan key lama)
RAJAONGKIR_BASE_URL=https://rajaongkir.komerce.id/api/v1
RAJAONGKIR_ORIGIN_ID=46776   # sesuai README (TANJUNGREJO, SUKUN, MALANG) — verifikasi ulang
RAJAONGKIR_TIMEOUT=15
RAJAONGKIR_CACHE_TTL=600

MIDTRANS_IS_PRODUCTION=true
MIDTRANS_BASE_URL=https://api.midtrans.com
MIDTRANS_MERCHANT_ID=
MIDTRANS_SERVER_KEY=
MIDTRANS_ENABLED_BANKS=bca,bni,bri,mandiri,permata,qris,gopay,shopeepay
MIDTRANS_EXPIRY_HOURS=24
MIDTRANS_TIMEOUT=20
```

Catatan:
- `MIDTRANS_NOTIFICATION_SECRET` di `.env` lokal tidak dipakai kode/config (verifikasi webhook memakai `MIDTRANS_SERVER_KEY` + `MIDTRANS_MERCHANT_ID`); tidak perlu diisi.
- Jika memakai S3 untuk gambar, konfigurasi disk & kode harus diubah dulu (bukan sekadar env `FILESYSTEM_DISK=s3`), karena upload & route `/storage/{path}` memakai disk `public` lokal.
- Jangan pernah menampilkan isi `.env` ke log/dokumentasi; `chmod 600`, owner user deploy/nginx.
- `APP_KEY` dan `DB_*` harus sama di app1 & app2; jika berbeda, session/CSRF Filament dan cookie akan gagal.

### 3.3 Placeholder `<domain-final>`
Ganti `api.tanimart.id` (dari README) atau domain lain yang disepakati. Semua konfigurasi Nginx, `APP_URL`, `SESSION_DOMAIN`, build Flutter, dan webhook Midtrans harus memakai domain yang sama.

### 3.4 Perubahan kode (commit terpisah, belum dilakukan)
1. `B/bootstrap/app.php` — tambahkan trusted proxies:
```php
->withMiddleware(function (Middleware $middleware): void {
    $middleware->trustProxies(at: ['10.0.174.205']); // IP private tani-lb
    $middleware->alias([
        'admin' => \App\Http\Middleware\EnsureUserIsAdmin::class,
    ]);
})
```
2. `M/android/app/src/main/AndroidManifest.xml` — hapus `android:usesCleartextTraffic="true"` setelah HTTPS siap.

## 4. Instalasi tani-laravel (VPS 1) — Database (+ opsional Redis/NFS/worker)

> Jalankan hanya setelah P1 (private network) beres dan approval. Semua perintah sebagai `root` atau `tanimart` dengan `sudo`.

### 4.1 Instalasi MariaDB
```bash
dnf -y install mariadb-server mariadb
systemctl enable --now mariadb
mysql_secure_installation
```

Buat database & user aplikasi (ganti password dengan secret kuat dari password manager):
```sql
CREATE DATABASE tanimart CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'tanimart_app'@'10.0.173.135' IDENTIFIED BY '<strong-password>';
CREATE USER 'tanimart_app'@'10.0.181.63'  IDENTIFIED BY '<strong-password>';
GRANT ALL PRIVILEGES ON tanimart.* TO 'tanimart_app'@'10.0.173.135';
GRANT ALL PRIVILEGES ON tanimart.* TO 'tanimart_app'@'10.0.181.63';
FLUSH PRIVILEGES;
```
- Catatan: MariaDB 10.3 AppStream — verifikasi kompatibilitas dengan Laravel 13; jika tidak kompatibel, gunakan repo resmi MariaDB (butuh approval).
- Jika worker juga dijalankan di tani-laravel, tambahkan user `'tanimart_app'@'10.0.171.185'` atau `'localhost'`.
- Bind hanya ke IP private: di `/etc/my.cnf.d/99-tanimart.cnf`:
```ini
[mysqld]
bind-address = 10.0.171.185
innodb_buffer_pool_size = 512M
```
lalu `systemctl restart mariadb` dan verifikasi `ss -tlnp | grep 3306` hanya `10.0.171.185:3306`.
- Firewall (setelah approval, lihat `firewall-matrix.md` §4.2):
```bash
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.173.135/32" port port="3306" protocol="tcp" accept'
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.181.63/32" port port="3306" protocol="tcp" accept'
firewall-cmd --reload
```
- **Jangan** membuka 3306 di zone `public`/eth0.

### 4.2 Redis (opsional — tidak wajib)
Laravel sudah dikonfigurasi memakai `database` untuk session/cache/queue. Redis hanya diperlukan bila ingin performa lebih baik/cache terpisah. Jika dipakai:
```bash
dnf -y install redis
# /etc/redis.conf: bind 10.0.171.185 127.0.0.1, requirepass <secret>, protected-mode yes
systemctl enable --now redis
```
lalu ubah `.env`: `CACHE_STORE=redis`, `SESSION_DRIVER=redis` (jika diinginkan), `QUEUE_CONNECTION=redis`; `REDIS_HOST=10.0.171.185`, `REDIS_PASSWORD=<secret>`. Firewall 6379 hanya dari app1/app2. Untuk tahap awal disarankan tetap `database` agar lebih simpel.

### 4.3 NFS untuk shared uploads (opsional — pilih salah satu dengan S3)
Jika opsi NFS dipilih:
```bash
dnf -y install nfs-utils
# Di tani-laravel, setelah kode ter-deploy di /var/www/tanimart (atau direktori khusus):
mkdir -p /srv/tanimart-storage
# Salin isi storage/app/public dari artefak rilis ke /srv/tanimart-storage
cat > /etc/exports.d/tanimart.exports <<'EOF'
/srv/tanimart-storage 10.0.173.135(rw,sync,no_subtree_check,root_squash,all_squash,anonuid=<uid-nginx>,anongid=<gid-nginx>)
/srv/tanimart-storage 10.0.181.63(rw,sync,no_subtree_check,root_squash,all_squash,anonuid=<uid-nginx>,anongid=<gid-nginx>)
EOF
systemctl enable --now nfs-server
exportfs -rav
```
- Di app1 & app2: mount `/srv/tanimart-storage` ke `/var/www/tanimart/storage/app/public` (via `/etc/fstab`, opsi `_netdev`).
- Pastikan user Nginx (`nginx`) di app1/app2 bisa menulis (uid/gid sama di semua AlmaLinux: cek `id nginx`).
- Buka port 2049 hanya untuk IP app1/app2 (lihat `firewall-matrix.md` §4.2). SELinux sedang disabled di semua VPS, jadi tidak perlu label `nfs_t`/`httpd_sys_rw_content_t` (jika nanti SELinux diaktifkan, label harus diatur).
- Uji: upload gambar di admin via LB beberapa kali, pastikan file muncul di mount kedua app server dan dapat diakses via `/storage/...`.

### 4.4 Queue worker (pilih satu node — disarankan app1)
> Unit ini baru dibuat **setelah langkah §5 selesai di app1** (kode & `.env` ada di `/var/www/tanimart` dan PHP 8.3 terpasang).

Buat unit systemd `/etc/systemd/system/tanimart-queue.service`:
```ini
[Unit]
Description=TaniMart Laravel queue worker
After=network-online.target
Wants=network-online.target

[Service]
User=nginx
Group=nginx
WorkingDirectory=/var/www/tanimart
ExecStart=/usr/bin/php artisan queue:work --sleep=1 --tries=3 --timeout=90 --queue=default
ExecReload=/usr/bin/php artisan queue:restart
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
```
```bash
systemctl daemon-reload
systemctl enable --now tanimart-queue
systemctl status tanimart-queue --no-pager
```
Dengan `DELIVERY_SIMULATION_ENABLED=false`, job `DeliverOrderSimulation` akan selesai tanpa mengubah status (sesuai komentar config), tetapi worker tetap membersihkan antrean. Jika simulasi ingin dipakai di staging, ubah env dan restart worker/config cache.

## 5. Instalasi tani-app1 & tani-app2 (Nginx + PHP 8.3)

> Lakukan identik di kedua server (kecuali worker). Butuh persetujuan untuk repo Remi/ekstensi PHP 8.3.

### 5.1 Paket
```bash
# Opsi PHP 8.3 (butuh approval): repo Remi
dnf -y install https://rpms.remirepo.net/enterprise/remi-release-8.rpm
dnf -y module reset php
dnf -y module enable php:remi-8.3
dnf -y install nginx php php-cli php-fpm php-mysqlnd php-mbstring php-xml php-curl php-zip php-gd php-intl php-bcmath php-opcache php-pecl-redis5
```
- Alternatif bila tidak memakai Redis: hapus `php-pecl-redis5` dan set `REDIS_CLIENT=predis` tidak perlu (tidak dipakai).
- Verifikasi: `php -v` harus `8.3.x`; `php -m` memuat `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `xml`, `ctype`, `fileinfo`, `curl`, `zip`, `gd`, `intl`, `bcmath`.
- Composer: unduh `composer.phar` resmi (verifikasi checksum) ke `/usr/local/bin/composer`.
- Nginx AppStream (`1.14.1`) terpasang via `dnf -y install nginx` (atau aktifkan module stream lebih baru bila tersedia & disetujui).

### 5.2 Deploy kode
```bash
mkdir -p /var/www/tanimart
# Contoh: clone repo (deploy key read-only) atau rsync artefak rilis dari mesin build
# git clone <repo-url> /var/www/tanimart  (lalu checkout commit yang sama di kedua app server)
cd /var/www/tanimart
# jika app/ adalah root repo (B/ ada di dalam repo, sesuaikan path menjadi /var/www/tanimart/B):
#   WorkingDirectory & root Nginx diarahkan ke /var/www/tanimart/B
composer install --no-dev --optimize-autoloader --no-interaction
cp .env.production.example .env   # file .env produksi yang sudah diisi manual, bukan dari repo
php artisan key:generate --show   # JALANKAN SEKALI di satu mesin; salin nilai yang sama ke app1 & app2
```
- **Struktur repo:** root repo berisi `B/` (Laravel) dan `M/` (Flutter). Di server, arahkan `root` Nginx ke `<deploy>/B/public` dan `WorkingDirectory` worker ke `<deploy>/B`. Dokumen ini menulis `/var/www/tanimart` sebagai path Laravel (`B/`) setelah disesuaikan.
- Permission:
```bash
chown -R nginx:nginx /var/www/tanimart/storage /var/www/tanimart/bootstrap/cache
chmod -R 775 /var/www/tanimart/storage /var/www/tanimart/bootstrap/cache
chmod 600 /var/www/tanimart/.env; chown nginx:nginx /var/www/tanimart/.env
```
- Jangan jalankan `php artisan storage:link` (alasan: `public/storage` adalah direktori ter-track; route `/storage/{path}` sudah melayani file).

### 5.3 Migrasi & admin
Jalankan dari salah satu node (mis. app1) setelah koneksi DB VPS 1 berhasil:
```bash
php artisan migrate --force
# Jangan jalankan seeder demo di produksi; buat admin interaktif:
php artisan admin:password
```
- Jika perlu mengisi data awal non-demo (mis. `ExternalCouriersSeeder` sesuai README), lakukan dengan persetujuan dan setelah verifikasi DB.
- Backup DB sebelum migrasi: `mysqldump --single-transaction ... > /root/backups/...sql`.

### 5.4 Konfigurasi Nginx app (`/etc/nginx/conf.d/tanimart.conf`)
```nginx
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    root /var/www/tanimart/public;
    index index.php;

    charset utf-8;
    client_max_body_size 12m;

    # LB berada di private network (10.0.174.205) — ambil IP klien asli dari X-Forwarded-For
    set_real_ip_from 10.0.174.205;
    real_ip_header X-Forwarded-For;
    real_ip_recursive on;

    add_header X-Content-Type-Options "nosniff" always;

    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    location = /favicon.ico { access_log off; log_not_found off; }
    location = /robots.txt  { access_log off; log_not_found off; }

    location ~ \.php$ {
        include fastcgi_params;
        fastcgi_pass unix:/run/php-fpm/www.sock;
        fastcgi_param SCRIPT_FILENAME $realpath_root$fastcgi_script_name;
        fastcgi_param DOCUMENT_ROOT $realpath_root;
        fastcgi_read_timeout 60s;
    }

    location ~ /\.(?!well-known).* {
        deny all;
    }
}
```
- Hapus/ubah konfigurasi default Nginx yang mendengarkan port 80 dengan `server_name` lain agar tidak bentrok (`/etc/nginx/nginx.conf` default server). Verifikasi dengan `nginx -t`.
- Jika app hanya listen di private IP eth1 (lebih ketat), ubah `listen 80` → `listen 10.0.173.135:80;` (app1) / `listen 10.0.181.63:80;` (app2). Pastikan health check LB memakai IP private tersebut.

### 5.5 PHP-FPM & PHP
Edit `/etc/php-fpm.d/www.conf`:
```ini
user = nginx
group = nginx
listen = /run/php-fpm/www.sock
listen.owner = nginx
listen.group = nginx
listen.mode = 0660
pm = dynamic
pm.max_children = 15
pm.start_servers = 3
pm.min_spare_servers = 2
pm.max_spare_servers = 5
pm.max_requests = 500
```
Edit `/etc/php.ini` (atau `/etc/php.d/99-tanimart.ini`):
```ini
expose_php = Off
memory_limit = 256M
upload_max_filesize = 10M
post_max_size = 12M
```
Aktifkan OPcache (bawaan paket `php-opcache`; atur `opcache.memory_consumption=128`, `opcache.validate_timestamps=0` di produksi, reset via reload FPM saat deploy).

### 5.6 Cache konfigurasi Laravel (setelah `.env` final)
```bash
php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan filament:optimize   # jika tersedia di versi Filament ini; opsional
```
Setiap mengubah `.env`: `php artisan config:clear && php artisan config:cache`.

### 5.7 Firewall app (setelah approval)
```bash
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.174.205/32" port port="80" protocol="tcp" accept'
firewall-cmd --reload
firewall-cmd --zone=internal --list-rich-rules
```
- **Jangan** membuka 80/443 di zone public app server.
- Uji koneksi dari LB: `curl -sS -o /dev/null -w '%{http_code}\n' -H 'Host: <domain-final>' http://10.0.173.135/up` → `200`. (Belum bisa dilakukan sebelum app ter-deploy.)

### 5.8 Service
```bash
systemctl enable --now php-fpm nginx
systemctl status php-fpm nginx --no-pager
```

## 6. Instalasi tani-lb (Nginx + TLS)

> Hanya setelah DNS P2 mengarah ke 103.247.10.222 dan P5 (firewall) disetujui.

### 6.1 Paket
```bash
dnf -y install nginx certbot python3-certbot-nginx
systemctl enable --now nginx
```

### 6.2 Konfigurasi Nginx LB (`/etc/nginx/conf.d/tanimart-lb.conf`)
Tahap awal (HTTP) untuk menerbitkan sertifikat:
```nginx
upstream tanimart_app {
    server 10.0.173.135:80 max_fails=3 fail_timeout=15s;
    server 10.0.181.63:80  max_fails=3 fail_timeout=15s;
    keepalive 16;
}

server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name <domain-final>;

    location /.well-known/acme-challenge/ {
        root /var/www/html;
    }
    location / {
        return 301 https://$host$request_uri;
    }
}
```
Terbitkan sertifikat (pastikan port 80 publik terbuka di firewall LB dan DNS sudah mengarah ke LB):
```bash
firewall-cmd --permanent --zone=public --add-service=http --add-service=https
firewall-cmd --reload
certbot certonly --webroot -w /var/www/html -d <domain-final> --agree-tos --email <email-admin>
systemctl enable --now certbot-renew.timer 2>/dev/null || true
```
Setelah sertifikat ada, tambahkan blok HTTPS:
```nginx
server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name <domain-final>;

    ssl_certificate     /etc/letsencrypt/live/<domain-final>/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/<domain-final>/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers off;

    client_max_body_size 12m;

    access_log /var/log/nginx/tanimart-access.log;
    error_log  /var/log/nginx/tanimart-error.log;

    location / {
        proxy_pass http://tanimart_app;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_connect_timeout 5s;
        proxy_read_timeout 60s;
        proxy_next_upstream error timeout http_502 http_503 http_504;
    }
}
```
- Verifikasi `nginx -t && systemctl reload nginx`.
- Failover pasif: `max_fails=3 fail_timeout=15s`; health check aktif bisa ditambahkan jika Nginx Plus/tool tambahan tidak tersedia → cukup health check pasif + synthetic monitor eksternal ke `https://<domain-final>/up`.
- Cache/rate limit aplikasi dikelola Laravel (`throttle:*`), bukan Nginx; pastikan `trustProxies` aplikasi sudah diatur (P6) agar limiter melihat IP klien.
- Firewall LB: hanya 22 (sudah), 80, 443. Tidak ada port lain.

## 7. Konfigurasi eksternal

| Layanan | Aksi |
|---|---|
| DNS | A record `<domain-final>` → `103.247.10.222` (dan AAAA hanya jika IPv6 LB siap). Jangan arahkan ke IP AWS lama. |
| Midtrans | Dashboard produksi → Notification URL: `https://<domain-final>/api/midtrans/notification`; samakan `MIDTRANS_SERVER_KEY`, `MIDTRANS_MERCHANT_ID`, `MIDTRANS_IS_PRODUCTION=true`. |
| RajaOngkir | Rotasi API key di dashboard Komerce; isi `RAJAONGKIR_API_KEY` produksi; verifikasi `GET /api/shipping/status` → `configured: true`; uji satu perhitungan ongkir nyata. |
| Flutter | `flutter build apk --dart-define=API_BASE_URL=https://<domain-final>/api`; pastikan cleartext dimatikan (P6). |

## 8. Prosedur rilis/update berikutnya

1. Build/commit rilis yang sama untuk app1 & app2; backup DB (`mysqldump`) sebelum migrasi.
2. Di app1 & app2: tarik kode, `composer install --no-dev --optimize-autoloader`, `php artisan migrate --force`, `php artisan config:cache && php artisan route:cache && php artisan view:cache`, `systemctl reload php-fpm`.
3. Di worker node (app1): `systemctl reload tanimart-queue` (atau `php artisan queue:restart`).
4. Reload Nginx bila konfigurasi berubah; verifikasi `/up` dan endpoint publik.
5. Rollback: checkout commit sebelumnya + `composer install` + reload FPM; restore dump DB bila migrasi destruktif (migrasi saat ini aditif, tetapi tetap backup).

## 9. Checklist validasi & tes akhir (Phase 10 — belum dijalankan)

| # | Tes | Perintah / cara | Kriteria lulus | Status |
|---|---|---|---|---|
| 1 | Private network VPS 1 | `ping -c2 -I eth1 10.0.171.185` dari app1/app2/lb; `ping -c2 -I eth1 10.0.173.135` dari VPS1 | 0% loss dua arah; ARP menampilkan MAC asli | ❌ BLOCKED (provider) |
| 2 | TCP DB dari app server | `nc -vz 10.0.171.185 3306` (atau socket Python) dari app1/app2 | Terbuka hanya dari app1/app2; dari internet timeout/refused | ⏳ belum ada DB |
| 3 | App health lokal | `curl -sS -H 'Host: <domain>' http://10.0.173.135/up` (dari LB) dan app2 | HTTP 200 | ⏳ |
| 4 | LB health & routing | `curl -sS https://<domain>/up`; `curl -sS https://<domain>/api/produk` | HTTP 200 JSON API | ⏳ |
| 5 | HTTPS & redirect | `curl -I http://<domain>/` → 301 ke HTTPS; `curl -I https://<domain>/` | Redirect benar, sertifikat valid | ⏳ |
| 6 | Failover LB | Hentikan sementara Nginx di app1 (`systemctl stop nginx`), `curl https://<domain>/up` berulang | Tetap 200 dari app2; hidupkan kembali app1 | ⏳ |
| 7 | Session/admin lintas replica | Login `/admin`, refresh beberapa kali (kena app1 & app2), cek `storage/logs` | Tidak logout/419/CSRF error | ⏳ |
| 8 | Upload & akses media | Upload produk via admin melalui LB; akses `https://<domain>/storage/<path>` | File tampil; tersedia di kedua app server (shared storage) | ⏳ |
| 9 | Queue worker | Buat order status `dikirim` (dengan simulasi aktif di staging) atau cek job; `systemctl status tanimart-queue`; `php artisan queue:failed` | Worker aktif, tidak ada job gagal menumpuk; di produksi simulasi nonaktif | ⏳ |
| 10 | Rate limit & IP klien | Cek access log app1/app2 & Laravel log | IP klien asli (bukan IP LB); `throttle` tidak memblokir semua user bersamaan | ⏳ |
| 11 | Flutter → API | Build dengan `API_BASE_URL=https://<domain>/api`, login, katalog, keranjang, checkout | Semua alur utama berhasil via HTTPS | ⏳ |
| 12 | Webhook Midtrans | Kirim notifikasi uji dari dashboard/sandbox ke URL produksi; cek log & status pembayaran | Signature valid, status transaksi ter-update; duplikat notifikasi tidak menggandakan | ⏳ |
| 13 | RajaOngkir | `GET /api/shipping/status`; `POST /api/shipping/cost` | `configured:true`, tarif nyata muncul; kegagalan API → 502/503 bukan gratis | ⏳ |
| 14 | Firewall publik | Scan `nmap`/socket dari luar ke 4 IP publik | Hanya port yang direncanakan (LB 80/443, semua 22) | ⏳ |
| 15 | DB tidak terekspos publik | Cek `203.194.115.190:3306` dari internet | Timeout/refused | ⏳ |
| 16 | SSH tetap sehat | Login key `tanimart` + `sudo -n whoami` di 4 VPS | OK | ✅ (sudah diverifikasi 2026-12-20) |
| 17 | Rollback backup tersedia | `ls /root/backups/tanimart-20261220` di 4 VPS | Ada | ✅ (sudah diverifikasi) |

## 10. Hal yang secara sengaja TIDAK dilakukan

- Tidak menginstal paket aplikasi/stack web sebelum approval & perbaikan private network.
- Tidak mengubah konfigurasi jaringan VPS 1, tidak membuat tunnel WireGuard, tidak menambah static route untuk menutupi isolasi provider.
- Tidak mengubah kode aplikasi (termasuk `trustProxies` dan manifest Android) — hanya direkomendasikan.
- Tidak menampilkan/menulis secret apa pun ke dokumen; tidak menghapus data/konfigurasi lama (termasuk WireGuard failed unit dan log template).
