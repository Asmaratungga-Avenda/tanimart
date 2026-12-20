# TaniMart — Troubleshooting Guide

Tanggal: **2026-12-20**  
Dokumen ini merangkum masalah yang sudah ditemui saat audit/hardening, cara verifikasinya, serta panduan diagnosis untuk deployment berikutnya.

## 1. Akses SSH

### 1.1 Login SSH meminta passphrase / gagal non-interaktif di Windows
- Private key `~/.ssh/id_ed25519` ber-passphrase dan **tidak boleh** diganti/dibuat ulang.
- Di Windows, `ssh.exe` bawaan (OpenSSH for Windows) tidak memakai socket ssh-agent MSYS/Git for Windows. Gunakan `C:\Program Files\Git\usr\bin\ssh.exe` dengan `SSH_AUTH_SOCK` yang benar (lihat `tr.ps1` di folder temp) atau jalankan dari Git Bash:
  ```bash
  eval "$(ssh-agent -s)"
  ssh-add ~/.ssh/id_ed25519   # masukkan passphrase sekali
  ssh tani-laravel
  ```
- Jika proses `ssh-agent.exe` mati, ulangi `ssh-add` dengan socket yang sama; tidak perlu mengubah server.

### 1.2 "Permission denied (publickey)" padahal key benar
1. Pastikan login memakai user yang diizinkan: `AllowUsers tanimart root` (root hanya key, `tanimart` key + sudo).
2. Cek `sshd -T | grep -E 'allowusers|permitrootlogin|passwordauthentication|pubkeyauthentication'` → harus `allowusers tanimart root`, `permitrootlogin without-password`, `pubkeyauthentication yes`.
3. Pastikan key ada di `~/.ssh/authorized_keys` user yang benar dan fingerprint-nya `SHA256:0Rt6qv40o/otVbsfvKvTsRTDKgMfQirSs86pFBlbT7w`.
4. Cek apakah IP Anda ter-ban fail2ban: `fail2ban-client status sshd`; bila ada di daftar, `fail2ban-client set sshd unbanip <IP_ANDA>`.
5. **Jangan** menyalakan kembali password auth sebagai jalan pintas. Jika terkunci total, gunakan console/VNC dari panel Rumahweb lalu login root key atau restore:
   ```bash
   cp -a /root/backups/tanimart-20261220/ssh/sshd_config.pre-hardening /etc/ssh/sshd_config
   sshd -t && systemctl reload sshd
   ```
   (Rollback penuh juga mengembalikan akses password; lakukan hanya situasi darurat dan catat.)

### 1.3 Sesi SSH terputus / perintah remote menggantung
- Jangan matikan proses ssh lokal untuk semua sesi (bisa memutus sesi pengguna lain). Gunakan timeout di sisi klien (`ConnectTimeout`, socket Python untuk tes TCP) daripada `/dev/tcp` yang bisa menggantung.

### 1.4 Fail2ban memblokir IP admin sendiri
- fail2ban hanya menambah rich rule runtime di zone `public` untuk port SSH. Unban:
  ```bash
  fail2ban-client status sshd
  fail2ban-client set sshd unbanip <IP>
  firewall-cmd --list-rich-rules
  ```
- Jika IP admin statis, pertimbangkan `ignoreip` di `/etc/fail2ban/jail.d/99-tanimart-ssh.local` (butuh persetujuan/perubahan config).
- `firewall-cmd --reload` menghapus rich rule runtime; setelah reload, restart fail2ban atau tunggu ban berikutnya untuk memulihkan aturan:
  ```bash
  systemctl restart fail2ban && fail2ban-client status sshd
  ```

## 2. Private network & VPS 1 terisolasi

### 2.1 Gejala
- Ping/TCP dari VPS 1 ke `10.0.173.135`, `10.0.181.63`, `10.0.174.205` 100% loss/timeout; dari ketiga VPS lain ke `10.0.171.185` juga gagal.
- `ip neigh` di VPS 1 menampilkan ketiga IP tujuan dengan **satu MAC sama** `00:16:3e:86:26:5e`; di app1/app2/lb `10.0.171.185` berstatus `FAILED`/`INCOMPLETE`.

### 2.2 Cara verifikasi ulang (read-only)
```bash
# Di tani-laravel
ip -br addr show eth1
ip route get 10.0.173.135
ip neigh show dev eth1
ping -c 2 -W 2 -I eth1 10.0.173.135

# Di tani-app1/app2/lb
ip neigh show dev eth1
ping -c 2 -W 2 -I eth1 10.0.171.185
```
Hasil benar setelah perbaikan provider:
| Pasangan | MAC yang harus terlihat |
|---|---|
| 10.0.173.135 | `00:16:3e:77:8e:c2` (app1) |
| 10.0.181.63 | `00:16:3e:35:de:74` (app2) |
| 10.0.174.205 | `00:16:3e:5e:95:e5` (lb) |
| 10.0.171.185 | `00:16:3e:0e:14:83` (laravel) |

Jika VPS 1 masih melihat `00:16:3e:86:26:5e` untuk semua tujuan → masih di segmen proxy-ARP berbeda; eskalasi ke Rumahweb dengan bukti `network-audit.md` §6.

### 2.3 Yang JANGAN dilakukan
- Jangan menambah static route/`ip route add`/gateway/prefix baru atau mengubah `ifcfg-eth1` untuk "memaksa" koneksi — konfigurasi sudah benar dan ini menutupi masalah provider.
- Jangan mencoba WireGuard sebagai workaround: modul kernel tidak tersedia di kernel ini (`Error: Unknown device type`), dan unit `wg-quick@wg0` di VPS 1 gagal. Pembersihan unit/kunci lama butuh persetujuan (lihat `network-repair.md` §3).
- Jangan mengubah IP public atau subnet/gateway.

### 2.4 Selama VPS 1 masih terisolasi
- Jangan mengarahkan DB/NFS aplikasi ke `10.0.171.185` dari app1/app2 (akan timeout).
- Jangan menerapkan aturan firewall aplikasi di `firewall-matrix.md` §4 sebelum konektivitas terverifikasi; aturan itu akan sia-sia/menyulitkan diagnosis.

## 3. Firewall & paket

### 3.1 Cek kondisi firewall
```bash
firewall-cmd --state
firewall-cmd --get-active-zones
firewall-cmd --zone=public --list-all
firewall-cmd --zone=internal --list-all
```
Ekspektasi saat ini: only `ssh` di kedua zone, tanpa ports/rich rules permanen. Rich rules yang muncul hanya dari fail2ban (runtime, source IP tertentu, port ssh).

### 3.2 Rollback perubahan firewall/sshd/fail2ban
Semua backup ada di `/root/backups/tanimart-20261220/`:
```bash
# sshd
cp -a /root/backups/tanimart-20261220/ssh/sshd_config.pre-hardening /etc/ssh/sshd_config
sshd -t && systemctl reload sshd

# firewalld (kembalikan layanan default)
firewall-cmd --permanent --zone=public --add-service=cockpit --add-service=dhcpv6-client
firewall-cmd --permanent --zone=internal --add-service=cockpit --add-service=dhcpv6-client --add-service=mdns --add-service=samba-client
firewall-cmd --reload
# atau salin kembali /etc/firewalld dari backup lalu reload

# fail2ban
systemctl disable --now fail2ban
rm -f /etc/fail2ban/jail.d/99-tanimart-ssh.local
# opsional hapus paket: dnf remove -y fail2ban fail2ban-firewalld epel-release
```
Catatan: setelah `firewall-cmd --reload`, rule runtime fail2ban hilang sampai fail2ban restart/ban berikutnya.

### 3.3 Fail2ban tidak jalan
```bash
systemctl status fail2ban --no-pager
fail2ban-client -t
fail2ban-client status sshd
journalctl -u fail2ban -n 50 --no-pager
```
Penyebab umum: config test gagal (cek `/etc/fail2ban/jail.d/99-tanimart-ssh.local`), `backend = systemd` tetapi journal tidak terbaca, atau rich rule tidak bisa ditambah karena firewalld bermasalah.

## 4. DNS, domain, dan TLS

### 4.1 Gejala domain tidak mengarah ke VPS
Cek:
```powershell
Resolve-DnsName <domain> -Type A
Resolve-DnsName <domain> -Type AAAA
```
Kondisi saat audit (2026-12-20):
- `api.tanimart.id` → NXDOMAIN (padahal README Flutter menyarankan domain ini).
- `tanimart.com`, `www.tanimart.com`, `api.tanimart.com` → `13.223.25.84`, `54.243.117.197` + IPv6 AWS, **bukan** `103.247.10.222`.

Perbaikan: buat A record `<domain>` → `103.247.10.222` di pengelola DNS. Jangan lanjut ke certbot sebelum propagasi (`dig +short <domain>` menampilkan IP LB).
- Jika ada AAAA record lama ke AWS, hapus atau arahkan dengan benar; Let's Encrypt memilih alamat yang di-resolve dan bisa gagal jika AAAA salah.

### 4.2 Certbot gagal
- HTTP-01 butuh `http://<domain>/.well-known/acme-challenge/...` bisa diakses dari internet: pastikan DNS sudah ke LB, firewall LB membuka 80, Nginx webroot benar, tidak ada proxy/CDN yang mengintervensi.
- Cek log: `/var/log/letsencrypt/letsencrypt.log`.
- Perpanjangan: `certbot renew --dry-run`.

### 4.3 Flutter tidak bisa mengakses API
- Pastikan build memakai `--dart-define=API_BASE_URL=https://<domain>/api`; default tanpa define adalah `http://10.0.2.2:8000/api` (emulator) / `http://127.0.0.1:8000/api` (web/desktop).
- Pastikan HTTPS valid (bukan self-signed) dan domain mengarah ke LB.
- Setelah HTTPS aktif, matikan `usesCleartextTraffic` agar build tidak diam-diam memakai HTTP.
- Error 502 dari LB → cek Nginx/PHP-FPM app server (bagian 5).

## 5. Laravel / deployment

### 5.1 502 Bad Gateway dari LB
1. Cek kesehatan app langsung dari LB: `curl -sS -o /dev/null -w '%{http_code}\n' -H 'Host: <domain>' http://10.0.173.135/up` (dan app2).
2. Di app server: `systemctl status nginx php-fpm`, `nginx -t`, `journalctl -u php-fpm -n 50`, `/var/log/nginx/error.log`, `storage/logs/laravel.log`.
3. Cek firewall internal app: rule hanya mengizinkan source `10.0.174.205/32` port 80.
4. Cek permission `storage/` dan `bootstrap/cache/` dapat ditulis user `nginx`.

### 5.2 419 / CSRF / logout sendiri saat refresh (Filament admin)
- `APP_KEY` berbeda antara app1 & app2 → session/cookie tidak bisa didekripsi silang. Pastikan `APP_KEY` identik.
- `SESSION_DOMAIN` tidak cocok dengan domain yang diakses atau `SESSION_SECURE_COOKIE=true` diakses lewat HTTP → set domain benar dan akses selalu HTTPS lewat LB.
- Database session harus tabel `sessions` ada (migrasi awal sudah membuat).

### 5.3 Semua user kena 429 (rate limit)
- Gejala: di belakang LB, Laravel melihat semua request dari IP LB (`10.0.174.205`). Perbaiki `trustProxies` di `bootstrap/app.php` dan `set_real_ip_from` Nginx app; reload PHP-FPM dan clear config cache.
- Cek log akses app: kolom client IP harus IP asli pengguna.

### 5.4 Gambar hasil upload 404 di server lain
- Upload disimpan lokal di `storage/app/public` server yang menerima request. Dengan 2 replica tanpa shared storage, file tidak ada di replica lain.
- Diagnosis: upload via admin, cek `ls -l /var/www/tanimart/storage/app/public/products` di app1 vs app2.
- Solusi: NFS mount bersama (butuh private network VPS 1) atau migrasi penyimpanan ke S3 + perubahan kode (lihat `deployment-architecture.md` §5).

### 5.5 Queue job tidak berjalan (`DeliverOrderSimulation` / pesanan tidak berubah status)
```bash
systemctl status tanimart-queue --no-pager
journalctl -u tanimart-queue -n 100 --no-pager
php artisan queue:failed
php artisan queue:work --once -v   # debug manual (hentikan sementara service bila perlu)
```
- Pastikan `QUEUE_CONNECTION=database` dan koneksi DB sama di worker & web.
- Pastikan hanya satu worker node agar tidak membingungkan operasional (database queue aman untuk multi-worker, tetapi tidak perlu).
- Di produksi `DELIVERY_SIMULATION_ENABLED=false` membuat job selesai tanpa mengubah status (sesuai desain `config/delivery.php`); jika ingin perilaku otomatis, ubah env dan restart worker.

### 5.6 Config/env tidak berubah setelah edit `.env`
Jalankan:
```bash
php artisan config:clear
php artisan config:cache
systemctl reload php-fpm
systemctl restart tanimart-queue   # worker memuat config saat start
```
Jika `config:cache` aktif, perubahan `.env` tidak terbaca sampai cache dibangun ulang.

### 5.7 Webhook Midtrans ditolak (400 / 403 / signature tidak valid)
- `POST /api/midtrans/notification` memverifikasi `signature_key = SHA512(order_id + status_code + gross_amount + server_key)` dan `merchant_id` di payload harus sama dengan `MIDTRANS_MERCHANT_ID`.
- Pastikan `MIDTRANS_SERVER_KEY`, `MIDTRANS_MERCHANT_ID`, `MIDTRANS_IS_PRODUCTION=true` dan `MIDTRANS_BASE_URL=https://api.midtrans.com` konsisten dengan akun Midtrans produksi. Jangan mencampur key sandbox dengan `is_production=true`.
- Pastikan URL notifikasi di dashboard Midtrans `https://<domain>/api/midtrans/notification` dan dapat diakses publik lewat LB (bukan URL sandbox/localhost).
- `MIDTRANS_NOTIFICATION_SECRET` tidak dipakai kode — jangan mengandalkannya.
- Cek log `storage/logs/laravel.log` untuk alasan (`Signature notifikasi tidak valid`, `transaction_not_found`, `amount_mismatch`).

### 5.8 RajaOngkir error 502/503 atau tarif 0
- 503 = integrasi belum dikonfigurasi (`RAJAONGKIR_ENABLED`, key placeholder, `RAJAONGKIR_ORIGIN_ID` kosong/tidak valid).
- 502 = API gagal/timeout (cek egress HTTPS, key valid, `RAJAONGKIR_TIMEOUT`).
- Tarif 0 bukan gratis: kurir eksternal wajib punya quote; tanpa quote checkout ditolak 422.
- Uji: `GET /api/shipping/status` (harus `configured: true`), lalu `POST /api/shipping/cost`; cek cache (`php artisan cache:clear` jika perlu setelah mengubah config).
- Jangan menaruh API key RajaOngkir di Flutter/`.env.example`/dokumentasi.

### 5.9 Database tidak bisa diakses dari app server
- Gejala: `SQLSTATE[HY000] [2002] Connection timed out` → kemungkinan besar **isolasi private network VPS 1** (bagian 2), bukan masalah kredensial.
- Jika koneksi jalan tetapi access denied: cek host grant user DB (`'tanimart_app'@'10.0.173.135'`, `'tanimart_app'@'10.0.181.63'`), `bind-address=10.0.171.185`, dan firewall rich rule port 3306.
- Pastikan `DB_CONNECTION=mysql` (bukan `sqlite` sisa `.env` dev).

### 5.10 `storage:link` gagal "link already exists"
`public/storage` di repo adalah direktori biasa berisi gambar seed yang ter-track (bukan symlink). Jangan hapus. Tidak perlu `storage:link`; route `/storage/{path}` di `routes/web.php` sudah melayani `storage/app/public`. Jika ingin memakai symlink, putuskan dulu penanganan file ter-track tersebut (perubahan repo terpisah).

### 5.11 PHP versi salah / composer gagal
- `composer.json` meminta PHP `^8.3`; AppStream AlmaLinux 8 hanya sampai PHP 8.2. Jika `php -v` menunjukkan 7.2/8.2 setelah install, module stream belum benar; ikuti langkah Remi di `deployment-guide.md` §5.1 (butuh persetujuan). Cek `dnf module list php`.
- Composer gagal karena ekstensi kurang: cek `php -m` terhadap daftar di guide.

## 6. Lain-lain

### 6.1 Log berisi login dari `103.156.236.x` / `New-Template-alma-8`
Ini log era template Rumahweb yang identik di keempat VPS (timestamp sama persis, hostname template), bukan bukti kompromi setelah handover. Jangan panik dan jangan hapus tanpa backup; konfirmasi ke provider bila perlu. Login setelah handover hanya dari IP admin `125.166.13.31` / key admin.

### 6.2 `wg-quick@wg0` failed di tani-laravel
Warisan percobaan WireGuard; kernel tidak mendukung WireGuard (`Unknown device type`). Tidak memengaruhi jaringan. Pembersihan sesuai persetujuan di `network-repair.md` §3.

### 6.3 SELinux Disabled
Semua VPS: `getenforce` → `Disabled` (kondisi awal image). Jangan menganggap SELinux melindungi layanan. Jika nanti diaktifkan (butuh reboot & approval), siapkan label untuk Nginx/PHP-FPM/MariaDB/NFS dan uji dalam mode permissive lebih dulu. Selama disabled, permission file Unix adalah kontrol utama.

### 6.4 Waktu tidak sinkron
Cek `timedatectl status` / `chronyc tracking`; semua server memakai chronyd dan sebelumnya `NTP synchronized`. Selisih waktu bisa memengaruhi signature/expiry Midtrans dan TLS.
