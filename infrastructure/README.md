# TaniMart — Infrastructure Audit, Hardening & Deployment Prep

Tanggal: **2026-12-20 (WIB)**  
Lokasi bukti mentah: `infrastructure/audit/raw/`.  
Dokumen ini adalah indeks dan ringkasan status. Detail ada di masing-masing dokumen.

## Daftar dokumen

| Dokumen | Isi |
|---|---|
| [`vps-inventory.md`](vps-inventory.md) | Inventaris aktual 4 VPS (OS, IP private **aktual**, resource, layanan, DNS/egress, backup, selisih dengan data awal) |
| [`network-audit.md`](network-audit.md) | Diagnosis jaringan private: matriks ping/TCP, bukti L2 (ARP, packet capture), analisis penyebab, **laporan siap kirim ke Rumahweb** |
| [`network-repair.md`](network-repair.md) | Log perbaikan jaringan (tidak ada perubahan konfigurasi jaringan; kenapa), temuan WireGuard gagal, langkah Rumahweb, checklist validasi setelah perbaikan |
| [`security-audit.md`](security-audit.md) | Audit keamanan (statistik brute-force, verifikasi login, indikasi kompromi, log template), perubahan yang diterapkan (akun admin `tanimart`, sshd hardening, fail2ban, firewalld cleanup), rollback, risiko tersisa |
| [`firewall-matrix.md`](firewall-matrix.md) | Matriks port/zone sekarang, aturan fail2ban runtime, rencana aturan aplikasi (belum diterapkan), egress, checklist verifikasi, prosedur perubahan |
| [`deployment-architecture.md`](deployment-architecture.md) | Audit kesiapan aplikasi Laravel/Flutter, arsitektur target 4 VPS, matriks komunikasi, shared-state & blocker, temuan env/DNS/TLS |
| [`deployment-guide.md`](deployment-guide.md) | Panduan langkah demi langkah deployment (BELUM dijalankan): paket, `.env` produksi (tanpa secret), Nginx app/LB, PHP-FPM, MariaDB, NFS/opsional, queue worker, Certbot, prosedur rilis, checklist tes akhir |
| [`troubleshooting.md`](troubleshooting.md) | Panduan diagnosis masalah SSH, jaringan private, firewall/fail2ban, DNS/TLS, Laravel/queue/webhook/RajaOngkir/media, catatan SELinux/log template/WireGuard |

## Ringkasan status per fase

| Fase | Status | Catatan |
|---|---|---|
| 1. Akses SSH | ✅ Selesai | Key ED25519 yang sudah ada terpasang di 4 VPS; verifikasi key login OK. Tidak ada key baru. |
| 2. Inventori | ✅ Selesai | Fakta aktual tercatat; IP private VPS 2–4 berbeda dari tabel awal; VPS 1 AlmaLinux 8.10 (lainnya 8.9) |
| 3. Diagnosis jaringan | ✅ Selesai | Penyebab: isolasi L2 sisi provider untuk `eth1` VPS 1 (`10.0.171.185`); bukti lengkap tersedia |
| 4. Perbaikan jaringan | ⛔ **BLOCKED** | Tidak ada perubahan konfigurasi jaringan yang dilakukan (konfigurasi VPS sudah benar). Butuh Rumahweb memperbaiki segmentasi private network VPS 1 |
| 5. Audit keamanan | ✅ Selesai | Brute-force tinggi terverifikasi; tidak ada bukti kompromi setelah handover; log era template terdokumentasi |
| 6. Hardening SSH/firewall/fail2ban | ✅ Selesai & terverifikasi | Disetujui pengguna: akun `tanimart` + sudo, sshd key-only, firewall least-privilege, fail2ban aktif |
| 7. Validasi | ✅ Selesai untuk perubahan yang diterapkan | SSH key root & `tanimart` + sudo OK, password ditolak, SSH publik OK, ping/TCP internal app1/app2/lb OK, fail2ban ban/unban OK |
| 8. Audit aplikasi | ✅ Selesai (read-only) | Laravel 13/PHP ^8.3, SQLite dev, queue job, upload lokal (shared-state blocker), DNS belum ke VPS, dll. |
| 9. Deployment prep | ✅ Dokumen & template siap | **Belum ada paket/stack aplikasi yang diinstal**; menunggu blocker & persetujuan |
| 10. Tes akhir end-to-end | ⛔ **BLOCKED** | Menunggu private network VPS 1, DNS/TLS, dan instalasi stack |

## Perubahan yang sudah diterapkan di server (2026-12-20)

| Perubahan | Server | Bukti |
|---|---|---|
| Backup konfigurasi `/root/backups/tanimart-20261220/` (network, firewalld, ssh, daftar service/port, SHA256SUMS) | 4 VPS | `raw/<host>-backup-20261220.txt` |
| Akun admin `tanimart` (grup `wheel`, shell bash, password dikunci, key ED25519 admin, sudoers `90-tanimart-admin`) | 4 VPS | `raw/<host>-admin-setup.txt`; uji login `-l tanimart` + `sudo -n whoami` → root |
| sshd: `PermitRootLogin prohibit-password`, `PasswordAuthentication no`, `GSSAPIAuthentication no`, `X11Forwarding no`, `MaxAuthTries 4`, `ClientAliveInterval 300`, `ClientAliveCountMax 2`, `AllowUsers tanimart root` (reload, bukan restart) | 4 VPS | `raw/<host>-sshd-hardening.txt`; login key root/tanimart OK, password ditolak |
| firewalld: `public` → hanya `ssh`; `internal` → hanya `ssh` (hapus cockpit, dhcpv6-client, mdns, samba-client) | 4 VPS | `raw/<host>-fw-cleanup.txt`; SSH publik & internal tetap OK |
| Fail2ban (EPEL) + jail sshd (`backend=systemd`, `maxretry=4`, `findtime=10m`, `bantime=1h`, aksi `firewallcmd-rich-rules`) | 4 VPS (VPS 1 paket sudah ada sebelumnya) | `raw/<host>-fail2ban-install.txt`, `<host>-fail2ban-setup.txt` |
| Pembersihan file sementara audit `/tmp/tanimart-*`, `/tmp/sniff*.txt` | 4 VPS | — |

Tidak ada perubahan pada: konfigurasi IP/route/NetworkManager/sysctl, kode aplikasi (`B/`, `M/`), DNS, paket aplikasi, data pengguna, atau reboot. Tidak ada commit Git yang dibuat; satu-satunya perubahan repo adalah folder `infrastructure/` (untracked).

## BLOCKED / butuh tindakan pihak lain

1. **Rumahweb (kritis):** eth1 `tani-laravel` (`10.0.171.185`) tidak berada di L2 segment yang sama dengan eth1 VPS 2–4. Laporan siap kirim: `network-audit.md` §6. Setelah perbaikan, validasi dengan `network-repair.md` §5.
2. **Pemilik DNS:** `api.tanimart.id` NXDOMAIN; `tanimart.com`/`api.tanimart.com` mengarah ke IP AWS. Perlu A record ke `103.247.10.222` (LB) dan TLS via Certbot.
3. **Persetujuan paket PHP 8.3:** AppStream AlmaLinux 8 hanya menyediakan sampai PHP 8.2, sedangkan `B/composer.json` butuh `^8.3` → perlu repo Remi atau alternatif.
4. **Keputusan shared storage** untuk 2 replica app (NFS dari VPS 1 vs object storage S3 + perubahan kode) — upload gambar saat ini tersimpan lokal di tiap server.
5. **Persetujuan instalasi stack & firewall aplikasi:** ikuti `deployment-guide.md` dan `firewall-matrix.md` §4.
6. **Perubahan kode kecil (belum dilakukan):** `trustProxies` di `B/bootstrap/app.php` (IP LB `10.0.174.205`) dan hapus `usesCleartextTraffic` di Android manifest.
7. **Secret produksi:** rotasi/isi `.env` produksi (APP_KEY sama di app1/app2, DB, Midtrans produksi, RajaOngkir) di luar repo.
8. **Opsional / menunggu persetujuan:** bersihkan `wg-quick@wg0` gagal + kunci WireGuard lama di VPS 1; pertimbangkan aktifkan SELinux bertahap; update OS VPS 2–4 (8.9 → 8.10) pada maintenance window; pembatasan ICMP/SSH per-IP.

## Fakta kunci yang paling sering salah diasumsikan

| Item | Nilai benar |
|---|---|
| Public IP | tani-laravel `203.194.115.190`; tani-app1 `103.253.212.3`; tani-app2 `80.43.2.37`; tani-lb `103.247.10.222` |
| Private IP aktual (eth1) | tani-laravel `10.0.171.185/19`; tani-app1 **`10.0.173.135/19`**; tani-app2 **`10.0.181.63/19`**; tani-lb **`10.0.174.205/19`** |
| Akses SSH sekarang | Hanya key: `root` (key-only) atau `tanimart` (key + sudo); password ditolak; `AllowUsers tanimart root`; fail2ban aktif |
| OS | VPS 1 AlmaLinux 8.10; VPS 2–4 AlmaLinux 8.9 (kernel sama `4.18.0-513.9.1.el8_9`) |
| SELinux | Disabled di semua VPS (kondisi awal; tidak ada tindakan menonaktifkan) |
| Stack aplikasi | Belum ada yang terpasang di VPS mana pun |
| Backup konfigurasi | `/root/backups/tanimart-20261220/` di setiap VPS |

## Alat bantu lokal (di luar repo)

Semua skrip bantu dan raw helper ada di folder temp OpenCode (`C:\Users\WINDOWS 11\AppData\Local\Temp\opencode\`): `tr.ps1`, `prep.sh`, `admin.sh`, `sshd-hardening.sh`, `fw-cleanup.sh`, `fail2ban-setup.sh`, `finalstate.sh`, `sniff.py`, `tcpcheck.py`, `secstats.sh`, `logdetail.sh`. Private key tidak pernah disalin/dicetak; ssh-agent dijalankan sementara dengan socket di folder temp tersebut.
