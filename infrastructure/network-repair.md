# TaniMart — Network Repair Log

Tanggal: **2026-12-20**

## 1. Kondisi sebelum perubahan (ringkas)

| Server | Public IP | Private IP aktual | eth1 | Route private | Firewall | Ping ke peer private |
|---|---|---|---|---|---|---|
| tani-laravel | 203.194.115.190 | 10.0.171.185/19 | UP | `10.0.160.0/19 dev eth1` | identik, tanpa drop | ❌ semua |
| tani-app1 | 103.253.212.3 | 10.0.173.135/19 | UP | sama | identik | ❌ ke VPS 1, ✅ ke app2/lb |
| tani-app2 | 80.43.2.37 | 10.0.181.63/19 | UP | sama | identik | ❌ ke VPS 1, ✅ ke app1/lb |
| tani-lb | 103.247.10.222 | 10.0.174.205/19 | UP | sama | identik | ❌ ke VPS 1, ✅ ke app1/app2 |

Detail bukti ada di `network-audit.md`.

## 2. Tindakan yang dilakukan (sisi VPS)

**Tidak ada perubahan konfigurasi jaringan (NetworkManager, IP, route, gateway, sysctl, sysctl forwarding) yang dilakukan.** Alasannya:
- Konfigurasi keempat VPS sudah benar dan identik secara relevan (subnet /19 sama, interface UP, route on-link ada).
- Paket VPS 1 tidak pernah mencapai eth1 VPS 2–4, dan paket VPS 2–4 tidak pernah mencapai eth1 VPS 1; ARP VPS 1 dijawab oleh proxy-ARP MAC `00:16:3e:86:26:5e`. Ini indikasi kuat masalah segmentasi L2 di sisi provider.
- Menambah static route, mengganti prefix, atau membuat tunnel WireGuard hanya akan menutupi masalah dan melanggar aturan (tidak boleh mengubah prefix/gateway tanpa bukti topologi; jangan menutupi masalah provider).

Yang dilakukan hanya **pengamanan & dokumentasi**:
1. Backup konfigurasi network/firewall/ssh di `/root/backups/tanimart-20261220/` pada keempat VPS (lihat `vps-inventory.md` §6).
2. Menyiapkan laporan teknis untuk Rumahweb (`network-audit.md` §6) berisi IP, interface, route, MAC, hasil ping/TCP, capture L2, dan dugaan titik gagal.
3. Validasi ulang setelah hardening firewall: komunikasi VPS 2↔3↔4 tetap normal (`ping` sukses, TCP/22 sukses); isolasi VPS 1 tetap seperti sebelumnya (tidak berubah).

## 3. Temuan sisa di VPS 1: WireGuard (warisan percobaan sebelumnya)

| Item | Nilai |
|---|---|
| Unit | `wg-quick@wg0.service` — `enabled`, status **failed** (`Result: exit-code`) |
| Sebab gagal | `ip link add wg0 type wireguard` → `Error: Unknown device type` / `Protocol not supported` (modul kernel WireGuard tidak tersedia di kernel 4.18.0-513.9.1.el8_9) |
| Config | `/etc/wireguard/wg0.conf`: `[Interface] Address = 10.10.0.1/24`, `ListenPort = 51820`, `PrivateKey = <disembunyikan>`, **tanpa `[Peer]`** |
| File kunci | `/etc/wireguard/private.key`, `/etc/wireguard/public.key` (mode 600, tidak pernah ditampilkan) |
| Dampak | Tidak ada interface `wg0`; unit gagal muncul di `systemctl --failed`; tidak memengaruhi eth1. |

**Belum diubah** karena berisi konfigurasi/kunci lama milik pengguna dan aturan melarang menghapus tanpa persetujuan. Rekomendasi (perlu persetujuan terpisah):
```bash
# di tani-laravel
systemctl disable --now wg-quick@wg0
mkdir -p /root/backups/tanimart-20261220/wireguard && cp -a /etc/wireguard/. /root/backups/tanimart-20261220/wireguard/
rm -f /etc/wireguard/wg0.conf /etc/wireguard/private.key /etc/wireguard/public.key
systemctl reset-failed wg-quick@wg0
```
(Jika WireGuard memang dibutuhkan sebagai fallback, modul/kernel yang mendukung diperlukan dan itu perubahan besar — bukan bagian perbaikan minimal.)

## 4. Yang harus dilakukan Rumahweb (BLOCKED di sisi kita)

1. Kirim laporan di `network-audit.md` §6 ke support Rumahweb.
2. Minta pengecekan: private network attachment eth1 `server1.tanimart.com` (203.194.115.190 / 10.0.171.185) — apakah port berada di bridge/VLAN yang sama dengan `server2/3/4` (10.0.173.135, 10.0.181.63, 10.0.174.205) atau ada ACL/security policy yang memblokir.
3. Jika Rumahweb menyatakan desain private network memang terpisah per segmen, minta topologi/gateway resmi sebelum kita menambah route.

## 5. Validasi setelah perbaikan provider (checklist)

Jalankan dari server masing-masing setelah ada konfirmasi perbaikan:
```bash
# Dari tani-laravel
ip neigh show dev eth1
ping -c 3 -W 2 -I eth1 10.0.173.135
ping -c 3 -W 2 -I eth1 10.0.181.63
ping -c 3 -W 2 -I eth1 10.0.174.205
# Dari tani-app1 / tani-app2 / tani-lb
ping -c 3 -W 2 -I eth1 10.0.171.185
```
Kriteria sukses:
- ARP 10.0.173.135 di VPS 1 menghasilkan MAC `00:16:3e:77:8e:c2` (app1), bukan `00:16:3e:86:26:5e`.
- ARP 10.0.171.185 di app1/app2/lb menghasilkan MAC `00:16:3e:0e:14:83` (bukan `FAILED`).
- Ping dua arah sukses dan `TCP 22` dua arah sukses (uji dengan `/dev/tcp` atau `nc`).
- Setelah itu baru port aplikasi (80/443/8080/dst.) diuji & aturan firewall internal ditambahkan (lihat `firewall-matrix.md`).

## 6. Rollback

Tidak ada perubahan jaringan yang perlu di-rollback. Untuk firewall/SSH, lihat bagian rollback di `security-audit.md` dan `firewall-matrix.md`.
