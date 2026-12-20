# TaniMart — Firewall Matrix

Tanggal: **2026-12-20**  
Status: **current state terverifikasi**; aturan untuk stack aplikasi (bagian 4) berstatus **RENCANA — belum diterapkan**, menunggu instalasi stack, perbaikan private network VPS 1, dan persetujuan.

Bukti mentah: `infrastructure/audit/raw/<host>-fw-cleanup.txt`, `<host>-final-state.txt`, `<host>-fail2ban-setup.txt`, `<host>-backup-20261220.txt`.

## 1. Service firewalld & zone aktif (identik di keempat VPS)

| Server | firewalld | Zone `public` (eth0) | Zone `internal` (eth1) |
|---|---|---|---|
| tani-laravel | running, enabled | `ssh`; target default | `ssh`; target default |
| tani-app1 | running, enabled | `ssh`; target default | `ssh`; target default |
| tani-app2 | running, enabled | `ssh`; target default | `ssh`; target default |
| tani-lb | running, enabled | `ssh`; target default | `ssh`; target default |

- Default zone: `public`.
- Tidak ada `ports`, `protocols`, `source-ports`, `icmp-blocks`, `forward-ports`, `masquerade`, atau rich rule permanen di kedua zone.
- Paket yang tidak cocok dengan aturan zone ditolak oleh target `default` firewalld.
- ICMP echo **tidak diblokir** (`icmp_echo_ignore_all = 0`); ping internal VPS 2↔3↔4 terbukti bekerja setelah pembersihan zone. Pembatasan ICMP belum dilakukan (opsional, butuh persetujuan).

## 2. Aturan masuk (inbound) — kondisi sekarang

| Port | Protokol | Interface / zone | Sumber | Layanan | Status | Alasan |
|---|---|---|---|---|---|---|
| 22 | TCP | eth0 / public | Internet (semua IP, dibatasi fail2ban) | sshd | **ALLOW (aktif)** | Administrasi; autentikasi key-only (`PasswordAuthentication no`, `PermitRootLogin prohibit-password`, `AllowUsers tanimart root`) |
| 22 | TCP | eth1 / internal | Subnet private 10.0.160.0/19 | sshd | **ALLOW (aktif)** | Administrasi via private network (saat ini efektif hanya app1/app2/lb karena isolasi VPS 1) |
| 323 | UDP | loopback (`127.0.0.1`, `::1`) | lokal | chronyd | lokal saja | Sinkronisasi waktu; bukan port firewall |
| lainnya | semua | eth0 & eth1 | — | — | **DENY/REJECT (default target)** | Tidak ada port lain yang dibuka |

Tidak ada port aplikasi (80/443/3306/6379/8000) yang listen **maupun** dibuka di firewall saat ini. Hanya `sshd:22` dan `chronyd:323` (loopback) yang listen.

## 3. Aturan inbound sementara yang dibuat fail2ban (runtime, otomatis)

Fail2ban memakai `banaction = firewallcmd-rich-rules` (paket `fail2ban-firewalld`), menambahkan rich rule **runtime** ke default zone (`public`):

```text
rule family="ipv4" source address="<IP penyerang>" port port="ssh" protocol="tcp" reject type="icmp-port-unreachable"
```

| Parameter | Nilai |
|---|---|
| Jail | `sshd` (`backend = systemd`, filter `sshd`) |
| Ambang | `maxretry = 4`, `findtime = 10m`, `bantime = 1h` (default), `maxretry = 5` default |
| Konfigurasi | `/etc/fail2ban/jail.d/99-tanimart-ssh.local` (semua VPS) |
| Sifat | Runtime saja (tidak permanen). `firewall-cmd --reload` menghapus rich rule runtime; fail2ban akan menambahkannya lagi saat ban berikutnya / setelah `systemctl restart fail2ban`. |
| Verifikasi | Uji ban `192.0.2.123` → rich rule muncul → unban → rule hilang; IP nyata sudah ter-ban otomatis di semua VPS. |

Contoh daftar IP ter-ban saat validasi (2026-12-20): VPS 1 `189.24.0.223`, `8.213.197.216`; VPS 2 `115.220.2.156`, `45.232.73.84`, `2.57.121.25`; VPS 3 `177.75.235.46`, `202.165.25.8`; VPS 4 `64.202.191.109`.

## 4. Aturan yang DIRENCANAKAN untuk stack aplikasi (BELUM diterapkan)

> **Prasyarat:** (1) private network VPS 1 sudah diperbaiki Rumahweb sehingga 10.0.171.185 reachable dari app1/app2/lb; (2) paket aplikasi terpasang; (3) persetujuan pengguna. Jangan menjalankan perintah di bagian ini sebelum prasyarat terpenuhi.

### 4.1 Rencana port & sumber

| Server | Zone | Port | Protokol | Sumber yang diizinkan | Tujuan |
|---|---|---|---|---|---|
| tani-lb (10.0.174.205 / 103.247.10.222) | public (eth0) | 80 | TCP | Internet | Redirect HTTP→HTTPS + ACME HTTP-01 |
| tani-lb | public (eth0) | 443 | TCP | Internet | HTTPS (Nginx TLS termination) |
| tani-app1 (10.0.173.135) | internal (eth1) | 80 | TCP | **hanya** `10.0.174.205/32` (tani-lb) | Nginx menerima request dari LB |
| tani-app2 (10.0.181.63) | internal (eth1) | 80 | TCP | **hanya** `10.0.174.205/32` (tani-lb) | Nginx menerima request dari LB |
| tani-laravel (10.0.171.185) | internal (eth1) | 3306 | TCP | **hanya** `10.0.173.135/32`, `10.0.181.63/32` (dan opsional `10.0.174.205/32` hanya jika perlu) | MariaDB/MySQL — **tidak pernah** di eth0/public |
| tani-laravel | internal (eth1) | 2049 | TCP | **hanya** `10.0.173.135/32`, `10.0.181.63/32` | NFS untuk shared uploads **jika** opsi NFS dipilih (lihat `deployment-architecture.md` §5) |
| tani-laravel | internal (eth1) | 6379 | TCP | **hanya** app1/app2 | Redis — **opsional**; tidak perlu jika tetap memakai driver `database` |
| tani-laravel | internal (eth1) | 443/80 | — | — | **Tidak direncanakan** jika app berjalan di app1/app2; akses publik hanya lewat LB |
| tani-app1/app2 | public (eth0) | 80/443 | — | — | **Tidak dibuka**; semua trafik web lewat LB (kecuali ada keputusan lain) |
| semua | public (eth0) | 22 | TCP | Internet (fail2ban) | SSH administrasi (sudah aktif) |
| semua | internal (eth1) | 22 | TCP | 10.0.160.0/19 | SSH internal (sudah aktif) |

Catatan:
- Port `8000` (dev server Laravel) **tidak** dibuka di mana pun.
- PHP-FPM hanya mendengar Unix socket (`/run/php-fpm/www.sock`), bukan TCP.
- Queue worker tidak membuka port.
- Bila LB juga butuh health check ke app1/app2, itu koneksi **outbound** dari LB ke port 80 app1/app2; app1/app2 hanya perlu mengizinkan sumber `10.0.174.205`.

### 4.2 Perintah firewalld yang akan dipakai (setelah approval)

**tani-app1 dan tani-app2:**
```bash
# Hanya LB yang boleh mengakses Nginx di eth1
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.174.205/32" port port="80" protocol="tcp" accept'
firewall-cmd --reload
firewall-cmd --zone=internal --list-rich-rules
```

**tani-laravel:**
```bash
# Database hanya untuk app server
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.173.135/32" port port="3306" protocol="tcp" accept'
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.181.63/32" port port="3306" protocol="tcp" accept'
# NFS (hanya jika opsi NFS dipakai)
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.173.135/32" port port="2049" protocol="tcp" accept'
firewall-cmd --permanent --zone=internal --add-rich-rule='rule family="ipv4" source address="10.0.181.63/32" port port="2049" protocol="tcp" accept'
firewall-cmd --reload
firewall-cmd --zone=internal --list-rich-rules
```

**tani-lb:**
```bash
firewall-cmd --permanent --zone=public --add-service=http --add-service=https
firewall-cmd --reload
firewall-cmd --zone=public --list-all
```

**Semua server (backup sebelum perubahan):**
```bash
mkdir -p /root/backups/tanimart-20261220/$(date +%F)-appfw
firewall-cmd --list-all-zones > /root/backups/tanimart-20261220/$(date +%F)-appfw/zones.before.txt
```

**Rollback:**
```bash
# app servers
firewall-cmd --permanent --zone=internal --remove-rich-rule='rule family="ipv4" source address="10.0.174.205/32" port port="80" protocol="tcp" accept'
# laravel
firewall-cmd --permanent --zone=internal --remove-rich-rule='rule family="ipv4" source address="10.0.173.135/32" port port="3306" protocol="tcp" accept'
firewall-cmd --permanent --zone=internal --remove-rich-rule='rule family="ipv4" source address="10.0.181.63/32" port port="3306" protocol="tcp" accept'
# lb
firewall-cmd --permanent --zone=public --remove-service=http --remove-service=https
firewall-cmd --reload
```

## 5. Outbound / egress

Tidak ada pembatasan outbound di firewalld (kebijakan outbound default ACCEPT). Egress yang dibutuhkan:

| Tujuan | Port | Dari | Fungsi | Status bukti |
|---|---|---|---|---|
| DNS resolver `103.253.213.134`, `203.175.8.227`, `2001:4860:4860::8888/8844` | 53 | semua | Resolusi nama | Terkonfigurasi di semua server |
| NTP (chronyd) | 123/UDP | semua | Sinkronisasi waktu; status `NTP synchronized` | Aktif di semua server |
| Repo AlmaLinux/EPEL (dnf) | 443 | semua | Update OS/paket | `dnf` berhasil memasang fail2ban |
| `api.sandbox.midtrans.com` / `api.midtrans.com` | 443 | app1/app2 | Midtrans Core API & notifikasi | Teruji DNS + HTTPS egress (HTTP 404 dari root = jalur lancar) |
| `rajaongkir.komerce.id` | 443 | app1/app2 | Cek ongkir (jika `RAJAONGKIR_ENABLED=true`) | Egress HTTPS umum teruji; pengujian API nyata belum dilakukan |
| Let's Encrypt (ACME + OCSP) | 80/443 | tani-lb | Penerbitan/perpanjangan sertifikat TLS | Belum dilakukan (domain belum diarahkan) |
| `api.tanimart.id` (domain aplikasi) | — | — | **Belum ada DNS** | Lihat `deployment-architecture.md` §6 |

## 6. Prosedur perubahan firewall selanjutnya

1. Minta persetujuan eksplisit sebelum membuka/menutup port.
2. Backup `firewall-cmd --list-all-zones` dan `/etc/firewalld` (sudah ada baseline 2026-12-20 di `/root/backups/tanimart-20261220/firewalld`).
3. `--permanent` lalu `--reload`; verifikasi dengan sesi SSH baru **sebelum** menutup sesi lama.
4. Uji dari sumber yang diizinkan dan dari sumber yang tidak diizinkan (harus ditolak).
5. Catat di dokumen ini dan `infrastructure/audit/raw/`.

## 7. Checklist verifikasi firewall saat ini

| # | Uji | Ekspektasi | Hasil |
|---|---|---|---|
| 1 | SSH publik ke 4 VPS setelah `firewall-cmd --reload` | Sukses | ✅ `PUBLIC_SSH_OK` (4/4) |
| 2 | Login password SSH | Ditolak `Permission denied (publickey)` | ✅ 4/4 |
| 3 | Ping internal app1↔app2, app1↔lb, lb↔app1/app2 | 0% loss | ✅ |
| 4 | TCP/22 internal app1/app2/lb | OK | ✅ (`TCP_OK`) |
| 5 | Ping VPS 1 ↔ lainnya lewat eth1 | Masih gagal (isolasi provider) | ❌ tetap BLOCKED (bukan karena firewall; lihat `network-audit.md`) |
| 6 | Port 80/443/3306/6379/8000 terbuka | Tidak ada yang listen/buka | ✅ `ss -tulpn` hanya 22 & 323; zone hanya `ssh` |
| 7 | Fail2ban ban → rich rule → unban | Rule muncul lalu hilang | ✅ 4/4 |
