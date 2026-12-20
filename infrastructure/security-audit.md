# TaniMart — Security Audit & SSH Hardening

Tanggal: **2026-12-20**  
Bukti mentah: `infrastructure/audit/raw/<host>-security.txt`, `<host>-secstats.txt`, `<host>-logdetail.txt`, `<host>-sshd-hardening.txt`, `<host>-admin-setup.txt`, `<host>-fail2ban-install.txt`, `<host>-fail2ban-setup.txt`, `<host>-final-state.txt`.

## 1. Audit log autentikasi — percobaan login gagal (terverifikasi)

Sumber: `/var/log/secure*` (arsip tersedia mencakup 13–20 Des 2026) + `journalctl -u sshd`. Pola dihitung dengan `grep -a` agar baris biner dalam log tetap terhitung.

| Server | Angka yang dilaporkan sebelumnya | Failed password (aktual, `/var/log/secure*`) | Failed auth total | Invalid user | IP sumber unik | Journal `Failed password` | Cakupan log |
|---|---|---|---|---|---|---|---|
| tani-laravel (VPS 1) | 5 | **23.299** | 23.318 | 10.330 | 131 | 21.009 | secure: 13–20 Des; journal sejak 16 Des 23:49 |
| tani-app1 (VPS 2) | 2.359 | **42.940** | 42.959 | 13.187 | 314 | 6.396 | secure: 13–20 Des; journal sejak 19 Des 17:43 |
| tani-app2 (VPS 3) | 1.069 | **15.628** | 15.641 | 7.645 | 61 | 2.995 | secure: 13–20 Des; journal sejak 19 Des 17:43 |
| tani-lb (VPS 4) | 716 | **2.108** | 2.109 | 1.141 | 59 | 2.107 | secure: 13–20 Des; journal sejak 19 Des 18:36 |

**Angka laporan awal tidak dapat direproduksi** — jumlah aktual di log jauh lebih besar. Kemungkinan angka lama berasal dari filter/window yang berbeda. Yang pasti: brute-force SSH masif terjadi di keempat VPS (jauh lebih banyak dari laporan).

- Distribusi per hari (`Failed password`): puncak 17–18 Des (mis. app1: 17 Des 10.403; 18 Des 19.009).
- Username yang dicoba didominasi `root`, lalu `admin`, `ubuntu`, `user`, `test`, `oracle`, `deploy`, dll.
- Top IP sumber gagal (semua `/var/log/secure*`):
  - VPS 1: 151.185.58.214 (8.151), 91.236.116.50 (2.145), 223.123.92.81 (1.446), 162.35.37.153 (1.446), 103.214.74.137 (1.028).
  - VPS 2: 151.185.58.214 (7.930), 154.12.32.49 (6.688), 152.32.205.148 (4.169), 77.239.124.228 (3.093), 203.167.15.85 (2.045).
  - VPS 3: 34.136.94.153 (2.685), 77.239.124.241 (2.093), 77.239.124.153 (2.093), 202.165.25.8 (1.809), 177.75.235.46 (1.624).
  - VPS 4: 77.239.124.217 (999), 77.239.124.145 (997), 93.123.109.181 (125), 195.178.110.228 (42), 92.118.39.71 (37).

## 2. Login berhasil — apakah ada kompromi?

Rekap `Accepted (password|publickey)` di `/var/log/secure*`:

| Server | Total accepted | Dari IP 125.166.13.31 (IP admin saat ini) | Selain itu (lihat penjelasan) |
|---|---|---|---|
| tani-laravel | 52 | 38 (password sebelum hardening + publickey SHA256:0Rt6…) | 14 baris era template |
| tani-app1 | 48 | 34 | 14 baris era template |
| tani-app2 | 36 | 22 | 14 baris era template |
| tani-lb | 37 | 23 | 14 baris era template |

**Semua login berhasil SETELAH server diprovisikan (hostname `server1`–`server4`) berasal dari `125.166.13.31`**:
- Login password root dari IP tersebut pada 19–20 Des (aktivitas admin sebelum hardening).
- Setelah 20 Des ±10:44: login `publickey for root ... ED25519 SHA256:0Rt6qv40o/otVbsfvKvTsRTDKgMfQirSs86pFBlbT7w` (key ED25519 milik admin yang sudah ada).

**Baris "Accepted" lain (masing-masing 14 baris, identik di keempat server)** berasal dari **log yang terbawa di image/template Rumahweb**, bukan aktivitas setelah handover:
- Hostname pada baris tersebut `New-Template-alma-8` (11 Jun) dan `localhost` (5–17 Des), bukan `server1`–`server4`.
- Sumber: `103.156.236.12`, `.57`, `.88`, `.116`, `42.111.98.20`, `103.157.70.19`, `10.0.0.1` — subnet provisioning Rumahweb.
- Timestamp-nya persis sama di semua VPS (mis. `Dec 13 04:36:08 localhost sshd[4904] ... 103.156.236.12`) → tidak mungkin login keempat VM berbeda pada detik yang sama; ini file log template yang dikloning.
- ⚠️ Rekomendasi: konfirmasi ke Rumahweb bahwa image template memang berisi log build tersebut; jangan menganggapnya sebagai bukti kompromi, tetapi juga jangan diabaikan.

**Pemeriksaan lain untuk indikasi kompromi (semua server):**
- Akun dengan login shell sebelum hardening: hanya `root`. Tidak ada akun UID 0 tambahan.
- Password hash: hanya `root` yang punya hash aktif; akun sistem lain `!`/`*`.
- `/root/.ssh/authorized_keys`: hanya 1 key — fingerprint `SHA256:0Rt6qv40o/otVbsfvKvTsRTDKgMfQirSs86pFBlbT7w` (key admin). Tidak ada `authorized_keys` lain di `/home`.
- `rpm -Vf /usr/sbin/sshd /usr/bin/sudo /usr/bin/passwd /usr/sbin/useradd`: tidak ada output → binary utama tidak berubah.
- Cron: tidak ada crontab user; hanya `/etc/cron.d/0hourly` standar; systemd timer hanya `dnf-makecache`, `systemd-tmpfiles-clean`, `unbound-anchor` (bawaan).
- Proses: hanya layanan standar OS + qemu-guest-agent; tidak ada proses mencurigakan.
- Port listening sebelum hardening: hanya `sshd:22` dan `chronyd:323` (loopback).
- `last`/`lastlog`: login terakhir hanya `root` dari `125.166.13.31`.
- `lastb`: puluhan ribu entri gagal (sesuai statistik brute-force), tidak ada bukti password berhasil ditebak.

**Kesimpulan:** tidak ditemukan bukti kompromi/akses tidak sah setelah handover. Brute-force gagal adalah noise serangan internet, **tetapi** konfigurasi awal (`PasswordAuthentication yes`, `PermitRootLogin yes`, password root aktif, tanpa fail2ban) memang berisiko tinggi. Hardening di bawah menutup risiko tersebut.

## 3. Perubahan yang diterapkan

### 3.1 Akun administrator non-root `tanimart` (semua VPS)

| Item | Nilai |
|---|---|
| User | `tanimart` (uid 1000, grup `tanimart` + `wheel`), shell `/bin/bash` |
| Autentikasi | Hanya SSH key: `~tanimart/.ssh/authorized_keys` berisi public key ED25519 yang sama (`SHA256:0Rt6qv40o/otVbsfvKvTsRTDKgMfQirSs86pFBlbT7w`), mode 600, owner `tanimart`; password dikunci (`passwd -S`: `LK`) |
| Sudo | `/etc/sudoers.d/90-tanimart-admin` (mode 440): `tanimart ALL=(ALL) NOPASSWD:ALL`, lolos `visudo -cf` |
| Alasan | Alternatif akses administrasi terverifikasi sebelum mematikan password auth; root tetap ada untuk break-glass |
| Verifikasi | Dari laptop: `ssh -l tanimart <alias> 'id -un; sudo -n whoami'` → `tanimart`, `root` (OK di 4 VPS) |
| Rollback | `rm -f /etc/sudoers.d/90-tanimart-admin && userdel -r tanimart` |

Catatan: `NOPASSWD` dipilih karena akun ini key-only (tanpa password) dan private key admin ber-passphrase; risiko diimbangi dengan key-only login + passphrase key. Bila diinginkan sudo berpassword: `passwd tanimart` lalu ubah sudoers menjadi `tanimart ALL=(ALL) ALL`.

### 3.2 Hardening sshd (semua VPS) — disetujui pengguna

Backup: `/root/backups/tanimart-20261220/ssh/sshd_config.pre-hardening` (dan `sshd_config.orig`).  
Diterapkan dengan edit `/etc/ssh/sshd_config` → `sshd -t` → `systemctl reload sshd` (**reload**, bukan restart) satu per satu, lalu diverifikasi dengan sesi SSH baru.

| Parameter | Sebelum | Sesudah |
|---|---|---|
| PermitRootLogin | `yes` | `prohibit-password` (`sshd -T`: `without-password`) |
| PasswordAuthentication | `yes` | `no` |
| PubkeyAuthentication | `yes` | `yes` (tetap) |
| GSSAPIAuthentication | `yes` | `no` |
| X11Forwarding | `yes` | `no` |
| MaxAuthTries | 6 (default) | `4` |
| ClientAliveInterval / CountMax | 0 / 3 | `300` / `2` |
| AllowUsers | (tidak ada) | `tanimart root` |
| ChallengeResponse / KbdInteractive | no | no |
| PermitEmptyPasswords | no | no |

Baris tambahan ditandai blok `# TANIMART-HARDENING-BEGIN` … `# TANIMART-HARDENING-END`.

Hasil verifikasi tiap server (dicatat di `raw/<host>-sshd-hardening.txt`):
- `sshd -t`: OK; `systemctl reload sshd` sukses.
- Root key login (sesi baru): `ROOT_KEY_OK`.
- `tanimart` key login + `sudo -n whoami`: `ADMIN_KEY_SUDO_OK` (root).
- Login dengan metode password (`-o PubkeyAuthentication=no -o PreferredAuthentications=password`): `Permission denied (publickey).` → password auth benar-benar nonaktif.
- `PasswordAuthentication no` diterapkan **setelah** semua syarat: key teruji di 4 VPS, akun admin + sudo teruji di 4 VPS.

Rollback:
```bash
cp -a /root/backups/tanimart-20261220/ssh/sshd_config.pre-hardening /etc/ssh/sshd_config
sshd -t && systemctl reload sshd
```

### 3.3 Fail2ban (semua VPS) — disetujui pengguna

| Item | Nilai |
|---|---|
| Paket | `epel-release` (8-21/8-22.el8), `fail2ban`, `fail2ban-server`, `fail2ban-firewalld` versi `1.0.2-3.el8` (EPEL) |
| Config | `/etc/fail2ban/jail.d/99-tanimart-ssh.local`: `[DEFAULT] bantime=1h, findtime=10m, maxretry=5, backend=systemd`; `[sshd] enabled=true, port=ssh, filter=sshd, maxretry=4` |
| Aksi ban | `firewallcmd-rich-rules` (default paket `fail2ban-firewalld`): menambah rich rule runtime di zone `public` (`source address=<ip> port ssh protocol tcp reject`) |
| Status | `active`, `enabled` di 4 VPS |
| Verifikasi | `fail2ban-client -t` OK; `fail2ban-client status sshd` menampilkan jail aktif; uji ban IP dummy `192.0.2.123` → rich rule muncul di `firewall-cmd --list-rich-rules` → unban → rule hilang. Sudah ada IP penyerang nyata yang otomatis ter-ban. |
| Rollback | `systemctl disable --now fail2ban; rm -f /etc/fail2ban/jail.d/99-tanimart-ssh.local` (rule runtime hilang saat fail2ban berhenti/unban); opsional `dnf remove -y fail2ban fail2ban-firewalld epel-release` |

Catatan: `tani-laravel` sebelumnya sudah memiliki paket fail2ban terpasang (belum dikonfigurasi); sekarang keempatnya seragam aktif.

### 3.4 Pembersihan firewalld (semua VPS) — disetujui pengguna

| Zone | Sebelum | Sesudah |
|---|---|---|
| public (eth0) | services: cockpit, dhcpv6-client, ssh | services: **ssh** |
| internal (eth1) | services: cockpit, dhcpv6-client, mdns, samba-client, ssh | services: **ssh** |

- Tidak ada port aplikasi yang dibuka (belum ada layanan aplikasi yang listen selain sshd).
- Backup zone sebelum: `/root/backups/tanimart-20261220/firewalld/zones.pre-cleanup.txt`.
- Verifikasi: SSH publik ke 4 VPS tetap jalan setelah `firewall-cmd --reload`; ping & TCP/22 internal VPS 2↔3↔4 tetap sukses; ICMP tetap diizinkan dengan zone default (dibuktikan ping tetap jalan).
- Rollback:
```bash
firewall-cmd --permanent --zone=public --add-service=cockpit --add-service=dhcpv6-client
firewall-cmd --permanent --zone=internal --add-service=cockpit --add-service=dhcpv6-client --add-service=mdns --add-service=samba-client
firewall-cmd --reload
```

### 3.5 SELinux

- Status di keempat VPS: **Disabled** (sudah demikian sebelum audit; file `/etc/selinux/config` bawaan image).
- Tidak ada tindakan menonaktifkan SELinux yang dilakukan (sesuai aturan).
- Rekomendasi (perlu persetujuan + maintenance window + reboot): aktifkan SELinux `permissive` dulu (`selinux=1 enforcing=0` di grubby, `SELINUX=permissive`), relabel (`touch /.autorelabel`), reboot, uji layanan, lalu `enforcing`. Ini tidak dilakukan sekarang karena butuh reboot dan berisiko memengaruhi layanan yang belum teruji.

## 4. Ringkasan keamanan setelah perubahan (per VPS, terverifikasi)

| Pemeriksaan | Hasil |
|---|---|
| `PasswordAuthentication` | `no` |
| `PermitRootLogin` | `without-password` (key-only) |
| `PubkeyAuthentication` | `yes` |
| `MaxAuthTries` | 4 |
| `AllowUsers` | `tanimart root` |
| Listening port | hanya 22/tcp (sshd) + chronyd loopback |
| Firewalld | active; public & internal services: ssh saja |
| Fail2ban | active + enabled, jail sshd, ban bekerja |
| Akun login shell | `root`, `tanimart` |
| `authorized_keys` | hanya key admin `SHA256:0Rt6…` di root dan tanimart |
| `systemctl --failed` | VPS 2–4: 0; VPS 1: `wg-quick@wg0` (warisan, lihat `network-repair.md`) |

## 5. Risiko & rekomendasi lanjutan

1. **SELinux disabled** — pertimbangkan pengaktifan bertahap (lihat §3.5).
2. **VPS 2–4 masih AlmaLinux 8.9** dengan openssh/NetworkManager lebih lama dari VPS 1 (8.10). Jadwalkan `dnf update` pada maintenance window.
3. **SSH belum dibatasi per-IP** — port 22 terbuka ke publik untuk semua IP (perlu untuk administrasi dari IP dinamis). Jika IP admin statis, pertimbangkan rich rule `source address=... accept` + drop SSH lain. Butuh approval.
4. **Log template Rumahweb** — konfirmasi ke provider; jangan hapus log lama tanpa backup (rotasi wajar).
5. **WireGuard gagal di VPS 1** — bersihkan setelah approval (lihat `network-repair.md`).
6. **NOPASSWD sudo untuk `tanimart`** — dapat diganti sudo berpassword kapan saja.
7. Key admin ber-passphrase; di Windows dimuat via ssh-agent (Git for Windows) atau `ssh-agent` service. Tanpa agent, login manual akan meminta passphrase key (password akun sudah tidak bisa dipakai).
