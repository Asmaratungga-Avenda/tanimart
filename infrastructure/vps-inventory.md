# TaniMart — VPS Inventory

Tanggal audit: **2026-12-20** (WIB)  
Metode: SSH langsung dari Windows (alias `tani-laravel`, `tani-app1`, `tani-app2`, `tani-lb`) menggunakan key ED25519 yang sudah ada (dimuat ke ssh-agent Git for Windows; private key ber-passphrase, tidak pernah ditampilkan/dicatat).  
Bukti mentah: `infrastructure/audit/raw/<host>-inventory.txt`, `<host>-final-state.txt`, `<host>-secstats.txt`, `<host>-backup-20261220.txt`.

## 1. Ringkasan server (kondisi aktual hasil pemeriksaan)

| Alias SSH | Hostname | Fungsi | Public IP (eth0) | Private IP **aktual** (eth1) | Private IP di inventory awal | Status |
|---|---|---|---|---|---|---|
| tani-laravel | server1.tanimart.com | Laravel Backend/API | 203.194.115.190/24 | **10.0.171.185/19** | 10.0.171.185 | Sesuai |
| tani-app1 | server2.tanimart.com | Application Server 1 | 103.253.212.3/24 | **10.0.173.135/19** | 10.0.174.205 | **TIDAK sesuai** |
| tani-app2 | server3.tanimart.com | Application Server 2 | 80.43.2.37/24 | **10.0.181.63/19** | 10.0.173.135 | **TIDAK sesuai** |
| tani-lb | server4.tanimart.com | Load Balancer | 103.247.10.222/24 | **10.0.174.205/19** | 10.0.181.63 | **TIDAK sesuai** |

> Koreksi penting: IP private VPS 2, 3, 4 pada tabel inventory awal tertukar/berputar. Data di atas adalah hasil `ip -br addr` langsung dari server. Semua komunikasi harus memakai IP aktual ini.

## 2. Detail per server

| Item | tani-laravel (VPS 1) | tani-app1 (VPS 2) | tani-app2 (VPS 3) | tani-lb (VPS 4) |
|---|---|---|---|---|
| OS (`/etc/os-release`) | **AlmaLinux 8.10 (Cerulean Leopard)** | AlmaLinux 8.9 (Midnight Oncilla) | AlmaLinux 8.9 (Midnight Oncilla) | AlmaLinux 8.9 (Midnight Oncilla) |
| Kernel | 4.18.0-513.9.1.el8_9.x86_64 | 4.18.0-513.9.1.el8_9.x86_64 | 4.18.0-513.9.1.el8_9.x86_64 | 4.18.0-513.9.1.el8_9.x86_64 |
| openssh-server | 8.0p1-35.el8_10 | 8.0p1-19.el8_8 | 8.0p1-19.el8_8 | 8.0p1-19.el8_8 |
| NetworkManager | 1.40.16-21.el8_10 | 1.40.16-9.el8 | 1.40.16-9.el8 | 1.40.16-9.el8 |
| firewalld | 0.9.11-13.el8_10.alma.1 | 0.9.11-13.el8_10.alma.1 | 0.9.11-13.el8_10.alma.1 | 0.9.11-13.el8_10.alma.1 |
| RAM / Swap | 2.2 GiB / 255 MiB | 2.2 GiB / 255 MiB | 2.2 GiB / 255 MiB | **950 MiB** / 255 MiB |
| Disk `/` | 40 GB, 4.3 GB terpakai (12%) | 40 GB, 2.8 GB terpakai (8%) | 40 GB, 2.8 GB terpakai (8%) | 20 GB, 2.7 GB terpakai (15%) |
| Uptime saat audit | 4 hari 34 menit | ±17 jam | ±17 jam | ±16 jam |
| MAC eth1 | 00:16:3e:0e:14:83 | 00:16:3e:77:8e:c2 | 00:16:3e:35:de:74 | 00:16:3e:5e:95:e5 |
| SELinux | **Disabled** (sudah demikian sejak awal) | Disabled | Disabled | Disabled |
| `net.ipv4.icmp_echo_ignore_all` | 0 | 0 | 0 | 0 |
| `net.ipv4.ip_forward` | 0 | 0 | 0 | 0 |
| `systemctl --failed` | **wg-quick@wg0.service (failed, enabled)** | tidak ada | tidak ada | tidak ada |
| Time sync | chronyd aktif, NTP synchronized | sama | sama | sama |

## 3. Interface, alamat, route, gateway

Semua server memiliki pola interface yang sama: `lo`, `eth0` (public), `eth1` (private). Kedua interface **UP / LOWER_UP / connected** di semua server.

| Server | Public (eth0) | Gateway default | Private (eth1) | Subnet private | Route private | Gateway private |
|---|---|---|---|---|---|---|
| tani-laravel | 203.194.115.190/24 + IPv6 | 203.194.115.1 | 10.0.171.185/19 | 10.0.160.0/19 | `10.0.160.0/19 dev eth1 proto kernel scope link src 10.0.171.185 metric 101` | tidak ada (on-link) |
| tani-app1 | 103.253.212.3/24 + IPv6 | 103.253.212.1 | 10.0.173.135/19 | 10.0.160.0/19 | `10.0.160.0/19 dev eth1 ... metric 101` | tidak ada |
| tani-app2 | 80.43.2.37/24 + IPv6 | 80.43.2.1 | 10.0.181.63/19 | 10.0.160.0/19 | `10.0.160.0/19 dev eth1 ... metric 101` | tidak ada |
| tani-lb | 103.247.10.222/24 + IPv6 | 103.247.10.1 | 10.0.174.205/19 | 10.0.160.0/19 | `10.0.160.0/19 dev eth1 ... metric 101` | tidak ada |

- `ip rule` identik di semua server: hanya tabel `local`, `main`, `default` (tidak ada policy routing khusus).
- Keempat IP private berada dalam subnet yang sama: **10.0.160.0/19** (netmask 255.255.224.0, prefix /19) — satu broadcast domain yang seharusnya on-link.
- NetworkManager profile aktif: `System eth0` (UUID 5fb06bd0-…, autoconnect yes) dan `System eth1` (UUID 9c92fad9-…, autoconnect yes). Tidak ada file di `/etc/NetworkManager/system-connections/`; profil dibaca dari `/etc/sysconfig/network-scripts/ifcfg-eth0` dan `ifcfg-eth1`.
- Perbedaan konfigurasi VPS 1 vs lainnya:
  - `ifcfg-eth1` VPS 1: `DEFROUTE=no`, `BOOTPROTO=none` (VPS 2–4: `DEFROUTE=yes`, `BOOTPROTO=none`; tidak berpengaruh karena default route berasal dari eth0).
  - VPS 1 memiliki sisa percobaan WireGuard: `/etc/wireguard/{wg0.conf,private.key,public.key}`, `wg-quick@wg0.service` **enabled + failed** (`ip link add wg0 type wireguard` → `Error: Unknown device type`; modul kernel wireguard tidak tersedia). `wg0.conf` berisi `Address = 10.10.0.1/24`, `ListenPort = 51820`, tanpa peer. **Tidak berfungsi dan bukan penyebab masalah; belum dihapus (menunggu persetujuan).**
  - VPS 1 sudah upgrade ke AlmaLinux 8.10; VPS 2–4 masih 8.9. Kernel sama (el8_9).

## 4. Port & layanan yang berjalan

| Server | Listening sockets (sebelum perubahan) | Layanan running utama |
|---|---|---|
| Semua | `0.0.0.0:22` & `[::]:22` (sshd), `127.0.0.1:323` & `[::1]:323` (chronyd) | auditd, chronyd, crond, dbus, firewalld, getty, NetworkManager, polkit, qemu-guest-agent, rsyslog, sshd, systemd-journald, systemd-logind, systemd-udevd, tuned (+ wg-quick@wg0 failed di VPS 1) |

**Tidak ada stack aplikasi yang terpasang** di keempat VPS: `nginx`, `php`, `php-fpm`, `php-cli`, `mariadb-server`, `mysql-server`, `redis`, `composer` semuanya tidak terpasang (dicek dengan `rpm -q`). Port 80/443/3306/6379/8000 tidak ada yang listen.

## 5. DNS & egress dari VPS

- Resolver sama di semua server: `103.253.213.134`, `203.175.8.227`, `2001:4860:4860::8888`, `2001:4860:4860::8844`.
- Resolusi DNS bekerja (`api.sandbox.midtrans.com` ter-resolve ke 8.215.152.185).
- Egress HTTPS bekerja (HTTP 404 dari endpoint root Midtrans sandbox = jalur jaringan lancar).

## 6. Backup konfigurasi sebelum perubahan

Dibuat di setiap server: `/root/backups/tanimart-20261220/` (mode `umask 077`, checksum `SHA256SUMS`), berisi salinan `ifcfg-eth0/eth1`, direktori `/etc/NetworkManager`, `/etc/firewalld`, `/etc/ssh/sshd_config.orig`, dump `ip addr/route/rule/neigh`, `nmcli`, `firewall-cmd --list-all-zones`, `nft list ruleset`, `ss -tulpn`, `sshd -T`, daftar service running. Bukti: `infrastructure/audit/raw/<host>-backup-20261220.txt`.

## 7. Selisih dengan informasi awal

| Klaim awal | Fakta hasil audit |
|---|---|
| Semua server AlmaLinux 8.9 | VPS 1 (tani-laravel) **AlmaLinux 8.10**; VPS 2–4 8.9 |
| VPS 2 = 10.0.174.205, VPS 3 = 10.0.173.135, VPS 4 = 10.0.181.63 | Aktual: VPS 2 = **10.0.173.135**, VPS 3 = **10.0.181.63**, VPS 4 = **10.0.174.205** |
| VPS 2–4 saling ping | Benar (dengan IP aktual); VPS 1 terisolasi (lihat `network-audit.md`) |
| Banyak percobaan login SSH gagal: 5 / 2359 / 1069 / 716 | Tidak cocok dengan log. Jumlah aktual jauh lebih besar (lihat `security-audit.md`) |
