# TaniMart — Network Audit & Diagnosis Jaringan Private

Tanggal: **2026-12-20**  
Bukti mentah: `infrastructure/audit/raw/tani-*-inventory.txt`, `tani-*-final-state.txt`.  
Catatan alat: `tcpdump` tidak terpasang di VPS; capture L2 dilakukan dengan raw `AF_PACKET` socket memakai `/usr/libexec/platform-python` (script sementara di `/tmp`, sudah dihapus setelah audit). Hasilnya setara `tcpdump -i eth1 -e arp or icmp`.

## 1. Matriks ping private (IP aktual, `ping -I eth1 -c 2 -W 2`)

| Source → Destination | 10.0.171.185 (laravel) | 10.0.173.135 (app1) | 10.0.181.63 (app2) | 10.0.174.205 (lb) |
|---|---|---|---|---|
| **tani-laravel** (10.0.171.185) | (self) | ❌ 100% loss | ❌ 100% loss | ❌ 100% loss |
| **tani-app1** (10.0.173.135) | ❌ 100% loss | (self) | ✅ 0% loss | ✅ 0% loss |
| **tani-app2** (10.0.181.63) | ❌ 100% loss | ✅ 0% loss | (self) | ✅ 0% loss |
| **tani-lb** (10.0.174.205) | ❌ 100% loss | ✅ 0% loss | ✅ 0% loss | (self) |

## 2. Matriks TCP port 22 private (socket Python bind ke IP sumber, timeout 3 s)

| Source | Destination:22 | Hasil |
|---|---|---|
| 10.0.171.185 (VPS 1) | 10.0.173.135 | ❌ timeout |
| 10.0.171.185 (VPS 1) | 10.0.181.63 | ❌ timeout |
| 10.0.171.185 (VPS 1) | 10.0.174.205 | ❌ timeout |
| 10.0.173.135 (VPS 2) | 10.0.171.185 | ❌ timeout |
| 10.0.173.135 (VPS 2) | 10.0.181.63 / 10.0.174.205 | ✅ OK |
| 10.0.181.63 (VPS 3) | 10.0.171.185 | ❌ timeout |
| 10.0.181.63 (VPS 3) | 10.0.173.135 / 10.0.174.205 | ✅ OK |
| 10.0.174.205 (VPS 4) | 10.0.171.185 | ❌ timeout |
| 10.0.174.205 (VPS 4) | 10.0.173.135 / 10.0.181.63 | ✅ OK |

Kegagalan bukan hanya ICMP — **semua trafik TCP ke/dari VPS 1 lewat private network juga gagal**.

## 3. Perbandingan konfigurasi langsung (semua sudah benar secara lokal)

| Pemeriksaan | tani-laravel | tani-app1 | tani-app2 | tani-lb |
|---|---|---|---|---|
| eth1 state | UP, LOWER_UP | UP, LOWER_UP | UP, LOWER_UP | UP, LOWER_UP |
| IP eth1 | 10.0.171.185/19 | 10.0.173.135/19 | 10.0.181.63/19 | 10.0.174.205/19 |
| Prefix subnet | /19 (10.0.160.0/19) | /19 (10.0.160.0/19) | /19 (10.0.160.0/19) | /19 (10.0.160.0/19) |
| Route ke subnet private | ada, dev eth1 | ada, dev eth1 | ada, dev eth1 | ada, dev eth1 |
| `ip route get 10.0.x.x` | dev eth1 src 10.0.171.185 | dev eth1 | dev eth1 | dev eth1 |
| `ip rule` | hanya main/local/default | sama | sama | sama |
| NM profile eth1 | System eth1, autoconnect yes | sama | sama | sama |
| `icmp_echo_ignore_all` | 0 | 0 | 0 | 0 |
| `ip_forward` | 0 | 0 | 0 | 0 |
| Firewalld zones | public=eth0, internal=eth1 | sama | sama | sama |
| Layanan zone internal (saat diagnosis) | cockpit, dhcpv6-client, mdns, samba-client, ssh | **identik** | **identik** | **identik** |
| Status firewalld | active, enabled | active, enabled | active, enabled | active, enabled |

Tidak ditemukan aturan pemblokiran kustom: `firewall-cmd --list-all` semua zone tidak memuat `rich rules`/`icmp-blocks` dan hanya berisi layanan default yang sama dengan VPS 2–4; `iptables -S` di VPS 1 hanya menampilkan kebijakan `ACCEPT`; `nft list ruleset` yang diperiksa tidak menunjukkan aturan drop untuk ICMP/trafik internal. (Rule penolakan baru muncul belakangan dari fail2ban setelah hardening, khusus port SSH publik.)

## 4. Bukti L2 (ARP/neighbor & packet capture)

### 4.1 ARP/neighbor

- Di **tani-app1, tani-app2, tani-lb**:
  ```
  10.0.171.185 dev eth1  FAILED / INCOMPLETE
  10.0.173.135 dev eth1 lladdr 00:16:3e:77:8e:c2 REACHABLE   (app1)
  10.0.181.63  dev eth1 lladdr 00:16:3e:35:de:74 REACHABLE   (app2)
  10.0.174.205 dev eth1 lladdr 00:16:3e:5e:95:e5 REACHABLE   (lb)
  ```
  Ketiga server yang berfungsi saling belajar MAC asli satu sama lain → berada di **satu segmen L2 yang sama**.
- Di **tani-laravel**, tetangga untuk ketiga IP tujuan semuanya memiliki **MAC yang sama**:
  ```
  10.0.173.135 lladdr 00:16:3e:86:26:5e STALE
  10.0.181.63  lladdr 00:16:3e:86:26:5e STALE
  10.0.174.205 lladdr 00:16:3e:86:26:5e STALE
  ```
  MAC `00:16:3e:86:26:5e` bukan MAC milik app1 (…77:8e:c2), app2 (…35:de:74), maupun lb (…5e:95:e5). Ini adalah perangkat pihak ketiga (proxy-ARP router) yang menjawab ARP atas nama semua alamat tujuan di segmen VPS 1.

### 4.2 Capture paket (VPS 1 → app1)

Di **tani-laravel** eth1 (flush neigh dulu, lalu `ping -c 2 10.0.173.135`):
```
OUT ARP op=1 sender=10.0.171.185(00:16:3e:0e:14:83) target=10.0.173.135(00:00:00:00:00:00)
IN  ARP op=2 sender=10.0.173.135(00:16:3e:86:26:5e) target=10.0.171.185(00:16:3e:0e:14:83)
OUT ICMP type=8 code=0 10.0.171.185 -> 10.0.173.135
OUT ICMP type=8 code=0 10.0.171.185 -> 10.0.173.135
```
→ VPS 1 mengirim ARP request & ICMP echo ke eth1, ARP dijawab oleh proxy-ARP `00:16:3e:86:26:5e`, **tidak ada satu pun paket balasan (ARP/ICMP) yang masuk kembali**.

Di **tani-app1** eth1 pada saat yang sama (VPS 1 ping ke 10.0.173.135):
```
sniff start on eth1 for 8s
sniff done
```
→ **Nol paket** dari VPS 1 yang mencapai eth1 app1 (tidak ada ARP request/ICMP masuk).

### 4.3 Capture paket (app1 → VPS 1)

Di **tani-laravel** eth1 saat app1 `ping -c 3 -I eth1 10.0.171.185`:
```
sniff start on eth1 for 8s
sniff done
```
→ **Nol paket** dari app1 yang mencapai eth1 VPS 1.

Di app1, ARP untuk 10.0.171.185 tetap `FAILED/INCOMPLETE` → broadcast ARP request app1 **tidak pernah sampai/terjawab** di segmen VPS 1.

### 4.4 Kontrol (memastikan alat ukur bekerja)

Capture di **tani-app1** eth1 saat app1 ping app2:
```
OUT ICMP type=8 code=0 10.0.173.135 -> 10.0.181.63
IN  ICMP type=0 code=0 10.0.181.63 -> 10.0.173.135   (x2)
```
→ Alat capture valid; antar-app1/app2/lb lalu lintas L2 berjalan normal.

## 5. Analisis penyebab (checklist)

| # | Kemungkinan | Status | Bukti |
|---|---|---|---|
| 1 | IP private belum terpasang | ❌ Bukan | 10.0.171.185/19 ada di eth1 VPS 1 |
| 2 | Interface down | ❌ Bukan | eth1 UP/LOWER_UP di semua |
| 3 | Prefix subnet tidak sesuai | ❌ Bukan | Semua /19 di 10.0.160.0/19 |
| 4 | Gateway salah | ❌ Bukan | Private on-link; tidak ada gateway private; default via eth0 benar |
| 5 | Routing table salah | ❌ Bukan | `10.0.160.0/19 dev eth1` ada; `ip route get` benar di semua |
| 6 | NetworkManager profile salah | ❌ Bukan | Profil aktif & autoconnect benar; konfigurasi VPS 1 valid |
| 7 | Firewall VPS blokir ICMP/internal | ❌ Bukan | Firewalld identik dengan VPS 2–4 yang saling ping; tidak ada drop rule; ICMP tidak diblokir; TCP juga gagal total (bahkan sebelum ada perubahan) |
| 8 | **Provider private network tidak menghubungkan VPS 1** | ✅ **Paling sesuai bukti** | ARP VPS 1 dijawab proxy-ARP berbeda; paket tidak pernah masuk ke eth1 app1 dan sebaliknya; capture nol di kedua arah; VPS 2–4 saling lihat MAC asli |
| 9 | Security policy panel Rumahweb | ⚠️ Mungkin bersamaan | Perlu dicek panel/network ACL; secara teknis tampak seperti port eth1 VPS 1 berada di bridge/VLAN/segmen berbeda atau terfilter di sisi provider |
| 10 | Penyebab lain | — | Tidak ada indikasi di dalam VPS (tidak ada egress/ingress filter lokal, tidak ada routing aneh, tidak ada VLAN tagging pada interface) |

### Kesimpulan

Konfigurasi di dalam **keempat VPS sudah benar dan konsisten**. Kegagalan komunikasi VPS 1 bersifat **L2/segmentasi di sisi provider (Rumahweb)**: eth1 VPS 1 tampak terpasang pada segmen/bridge berbeda (di belakang router proxy-ARP `00:16:3e:86:26:5e`), bukan pada bridge yang sama dengan eth1 VPS 2–4 (yang saling berbagi broadcast domain dan saling belajar MAC asli). Tidak ada perbaikan konfigurasi VPS yang bisa menyelesaikan ini tanpa workaround (static route/VPN) — **tidak dilakukan** sesuai aturan.

## 6. Laporan teknis untuk Rumahweb (siap dikirim)

> **Subjek: Private network VPS — server1.tanimart.com (203.194.115.190 / 10.0.171.185) tidak dapat berkomunikasi L2 dengan 3 VPS private network lainnya**
>
> Mohon pengecekan sisi provider untuk port private (eth1) VPS berikut:
>
> | Peran | Hostname | Public IP | Private IP (eth1) | MAC eth1 |
> |---|---|---|---|---|
> | VPS terdampak | server1.tanimart.com | 203.194.115.190 | 10.0.171.185/19 | 00:16:3e:0e:14:83 |
> | Pembanding (normal) | server2.tanimart.com | 103.253.212.3 | 10.0.173.135/19 | 00:16:3e:77:8e:c2 |
> | Pembanding (normal) | server3.tanimart.com | 80.43.2.37 | 10.0.181.63/19 | 00:16:3e:35:de:74 |
> | Pembanding (normal) | server4.tanimart.com | 103.247.10.222 | 10.0.174.205/19 | 00:16:3e:5e:95:e5 |
>
> - Semua server: AlmaLinux, interface `eth1` UP, IP private `/19` (10.0.171.185, 10.0.173.135, 10.0.181.63, 10.0.174.205 berada di subnet yang sama 10.0.160.0/19), route `10.0.160.0/19 dev eth1` ada, firewalld identik, tidak ada aturan drop.
> - VPS 2, 3, 4 saling ping sukses dan saling melihat MAC asli satu sama lain di `ip neigh`.
> - Dari VPS 2, 3, 4 ke 10.0.171.185: ARP gagal (`FAILED/INCOMPLETE`), ping 100% loss, TCP/22 timeout.
> - Dari VPS 1 ke 10.0.173.135 / 10.0.181.63 / 10.0.174.205: ping 100% loss, TCP/22 timeout.
> - ARP VPS 1 untuk semua IP tujuan dijawab oleh **satu MAC yang sama, 00:16:3e:86:26:5e** (bukan MAC VPS 2/3/4) → VPS 1 tampak berada di segmen yang dilayani proxy-ARP router, berbeda dari bridge VPS 2–4.
> - Raw packet capture di eth1 VPS 1 saat VPS 1 ping 10.0.173.135: hanya terlihat ARP request keluar + ARP reply dari 00:16:3e:86:26:5e + ICMP echo keluar; tidak ada balasan masuk. Capture di eth1 VPS 2 pada saat yang sama: **0 paket** dari VPS 1. Capture saat VPS 2 ping 10.0.171.185: **0 paket** masuk di eth1 VPS 1.
> - Dugaan titik kegagalan: **port/jaringan private eth1 VPS 1 tidak berada pada bridge/VLAN/L2 segment yang sama dengan eth1 VPS 2–4 (atau terfilter oleh security policy/ACL private network di panel/provider)**.
>
> Mohon bantuannya untuk memindahkan/menghubungkan kembali eth1 VPS 1 ke segmen private network yang sama dengan VPS 2–4, atau menginformasikan konfigurasi private network yang benar (mis. VLAN/segment terpisah) bila memang didesain berbeda.

## 7. Konsekuensi arsitektur

Selama masalah ini belum diperbaiki provider:
- VPS 2/3 (application server) **tidak dapat mengakses VPS 1 (Laravel API)** melalui private network.
- Load balancer VPS 4 **tidak dapat menjangkau** layanan di VPS 1 via private network.
- Rencana menempatkan database bersama di VPS 1 **tidak dapat dipakai** oleh VPS 2/3 sampai jaringan private VPS 1 diperbaiki.
