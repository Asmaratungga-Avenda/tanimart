# PRD TERPADU TANIMART

## Fresh Harvest UI/UX Redesign + Offline-First + Fitur Tambahan

**Dokumen sumber:** `PRD_TokoTani-2.md` dan
`PRD_TaniMart_Offline_First.md`\
**Frontend:** Flutter/Dart \| **Backend:** Laravel REST API\
**Tujuan:** Menyatukan kebutuhan kedua PRD tanpa menghilangkan fungsi
penting, mengubah arsitektur existing, atau merusak fitur yang sudah
berjalan.

------------------------------------------------------------------------

# 0. ATURAN UTAMA DAN PRIORITAS

Dokumen ini menjadi instruksi utama implementasi. Semua kebutuhan dari
kedua PRD tetap berlaku, kecuali keputusan penyelarasan berikut
menjelaskan cara menghindari konflik.

Urutan prioritas: 1. Pertahankan data, fitur, API, autentikasi,
pembayaran, dan order lifecycle existing. 2. Jangan merombak Home yang
sudah disetujui. 3. Terapkan seluruh redesign halaman selain Home. 4.
Tambahkan fitur ringan dari PRD_TokoTani-2. 5. Terapkan Offline-First
dengan batas transaksi yang aman. 6. Optimalkan performa dan buktikan
hasil melalui pengujian.

**Home:** layout, susunan section, navigasi, dan desain Home tidak boleh
dirombak. Pengecualian hanya counter ringan dan ikon lonceng notifikasi
beserta badge unread count. Widget tambahan harus terisolasi dan tidak
memicu rebuild seluruh Home.

**Offline-First bukan berarti transaksi boleh dinyatakan berhasil tanpa
server.** Katalog, kategori, detail, keranjang, notifikasi, profil yang
aman, dan riwayat terakhir boleh dibaca dari cache. Validasi stok/harga
final, ongkir terbaru, pembuatan order, pembuatan transaksi pembayaran,
dan konfirmasi status final wajib melalui backend. Saat offline,
tampilkan informasi cache dan status offline/stale; jangan membuat
order, tarif, VA, Bill Key, stok, atau status pembayaran palsu.

**Sumber kebenaran:** Laravel/database adalah sumber kebenaran
transaksi, stok, harga final, promo, ongkir, order, dan pembayaran. Hive
adalah cache untuk pengalaman baca/offline, bukan pengganti validasi
server. Frontend boleh menghitung estimasi subtotal keranjang, tetapi
backend wajib menghitung ulang nilai transaksi.

Jika fitur sudah tersedia, gunakan dan perbaiki implementasi existing.
Jangan membuat ulang fitur, endpoint, tabel, komponen, atau package
tanpa audit.

------------------------------------------------------------------------

# 1. AUDIT WAJIB SEBELUM CODING

## 1.1 Audit Flutter

Periksa struktur folder, entry point, routing, Provider/ChangeNotifier,
model, repository, service, API client, autentikasi/token, Hive
box/adapter, cart state, checkout flow, theme, reusable components,
halaman Home, serta loading/error/empty state.

## 1.2 Audit Laravel

Periksa `routes/api.php`, controller, Form Request/Validator, model,
resource/transformer, migration, relasi tabel, middleware autentikasi,
endpoint produk/kategori/profil/cart/checkout, validasi stok dan harga,
admin panel, RajaOngkir Komerce, Leaflet, Midtrans Core API, webhook,
payment history, order lifecycle, promo, theme, dan notifikasi.

## 1.3 Laporan audit

Buat tabel: area, kondisi existing, kebutuhan perubahan, file terkait,
risiko, dan apakah fitur sudah tersedia. Catat baseline
`flutter analyze` dan test sebelum mengubah kode. Jangan menganggap nama
file, route, tabel, atau endpoint; verifikasi di repository.

------------------------------------------------------------------------

# 2. IDENTITAS VISUAL FRESH HARVEST

Konsep: **Fresh Harvest --- Playful Grocery Commerce**. Karakter: fresh,
colorful, bold, rounded, friendly, modern, clean, product-focused.

Hindari dashboard generik, kartu identik bertumpuk, glassmorphism,
background transparan yang mengganggu keterbacaan, shadow berlebihan,
gradient dekoratif, emoji sebagai ikon UI, tombol terlalu besar, layout
padat, dan dekorasi yang mengalihkan fokus dari produk.

## 2.1 Palet warna

  Token             Hex         Penggunaan
  ----------------- ----------- -----------------------------------
  Farm Green        `#176B45`   Primary/CTA, teks putih
  Fresh Leaf        `#1E7A4E`   Secondary/interactive, teks putih
  Harvest Yellow    `#F2B544`   Highlight/promo, teks gelap
  Tomato Coral      `#E76F51`   Diskon/aksen, teks gelap
  Page background   `#F7F9EF`   Latar Light
  Surface           `#FFFFFF`   Kartu
  Soft green        `#EAF1DF`   Highlight lembut
  Border            `#E5E9E0`   Border
  Primary text      `#18221B`   Teks utama
  Secondary text    `#5C6A5F`   Teks sekunder

Warna kategori: Sayuran `#176B45`, Buah-buahan `#E76F51`, Bahan pokok
`#F2B544`, Protein `#76A9D0`, Bumbu dapur `#A68AC7`, Kebutuhan rumah
`#65BDB0`. Warna konsisten pada tile, filter, badge, dan label produk.

Aturan kontras: Farm Green/Fresh Leaf menggunakan teks putih; Harvest
Yellow/Tomato Coral menggunakan teks gelap. Pastikan kontras memadai di
Light dan Dark.

## 2.2 Ukuran acuan

-   Padding horizontal: 16--20 px.
-   Jarak section: 20--26 px.
-   Radius card: 16--22 px.
-   Radius container besar: 22--28 px.
-   Tinggi input: 46--50 px.
-   Tinggi primary button: 48--54 px.
-   Tinggi small action: 34--40 px.
-   Radius category badge: 7--9 px.

Gunakan design tokens Home jika sesuai. Jangan membuat token system
kedua yang bertentangan.

------------------------------------------------------------------------

# 3. SPESIFIKASI HALAMAN

## 3.1 Category Page

-   AppBar dengan back, judul Kategori, search action.
-   Grid dua kolom dengan gambar representatif.
-   Background pastel sesuai warna kategori.
-   Nama kategori tegas, kartu rounded, spacing cukup.
-   Klik kategori membuka katalog dengan kategori terpilih.
-   Selected state harus jelas.
-   Search mengikuti fungsi existing.
-   Data dari API/cache, bukan dummy.
-   Saat offline tampilkan cache terakhir dan indikator stale bila
    diperlukan.

## 3.2 Product Catalog

-   AppBar, search, filter kategori horizontal, sorting, jumlah produk,
    grid dua kolom.
-   Product card: foto dominan, pastel kategori, badge kategori,
    favorite jika tersedia, nama, harga, harga promo, satuan, tombol
    tambah kecil, stok jika relevan.
-   Dukung search, filter, sorting, pagination/loading sesuai
    implementasi existing, add-to-cart, dan detail.
-   Sediakan loading, empty, error, retry state.
-   Gunakan API sebenarnya. Saat offline tampilkan cache terakhir dengan
    keterangan bahwa stok/harga mungkin berubah.

## 3.3 Product Detail

-   Foto besar dengan background pastel, back, favorite/share jika
    tersedia.
-   Informasi kategori, nama, rating hanya jika tersedia, harga
    normal/promo, satuan, stok, deskripsi.
-   Quantity selector tidak boleh melebihi stok terakhir yang diketahui.
-   Tombol Tambah ke Keranjang dan Beli Sekarang.
-   Sticky bottom action bar solid, tidak menutupi konten dan safe area.
-   Shared element transition jika struktur existing mendukung.
-   Offline boleh melihat data cache dan mengubah cart lokal; order
    tetap butuh validasi online.

## 3.4 Cart --- pemilihan produk wajib

Setiap item menampilkan checkbox, thumbnail, nama, kategori jika
relevan, harga satuan/promo, satuan, quantity selector, hapus, dan
subtotal.

Fungsi: 1. Checkbox tiap item. 2. Pilih Semua dan Batalkan Semua. 3.
Indeterminate state jika hanya sebagian dipilih. 4. Selected item count.
5. Selected quantity count. 6. Selected subtotal. 7. Perubahan quantity
memperbarui subtotal. 8. Penghapusan item memperbarui ringkasan dan
selection. 9. Empty state jika cart kosong.

Bottom summary sticky: Pilih Semua, jumlah produk terpilih, subtotal
terpilih, tombol `Checkout (N)`. Checkout disabled jika tidak ada item
dipilih. Jangan menutupi konten.

Aturan bisnis: - Hanya item terpilih yang diteruskan ke checkout. - Item
tidak terpilih tetap berada di cart. - Setelah order sukses, hapus hanya
item yang benar-benar masuk order sesuai mekanisme backend. - Jangan
menghapus seluruh cart. - Backend memvalidasi stok, harga, promo,
quantity; subtotal frontend bukan nilai final. - Persist cart dan
selection dengan Provider/ChangeNotifier dan mekanisme lokal existing. -
Jangan mengganti state management.

Offline: cart lokal boleh dibaca/diedit jika mekanisme mendukung. Simpan
perubahan lokal. Saat online kembali, tangani konflik produk tidak
tersedia/stok berubah. Jangan mengirim operasi berulang tanpa
perlindungan duplikasi.

## 3.5 Checkout

Jangan tampilkan semua informasi sebagai satu card panjang. Susun
bagian:

1.  **Progress:** Alamat → Kurir → Pembayaran → Ringkasan. Selesai Farm
    Green, aktif Fresh Leaf, belum neutral.
2.  **Alamat:** ikon lokasi, label, nama penerima, telepon, alamat
    lengkap, Ubah/Tambah Alamat.
3.  **Lokasi:** pertahankan Leaflet preview/pemilihan existing;
    koordinat dan alamat harus konsisten; jangan menambah langkah
    duplikatif.
4.  **Kurir:** option tile, pisahkan internal/eksternal bila memang
    demikian, nama, layanan, estimasi, ongkir. Pertahankan RajaOngkir
    Komerce dan tarif internal. Jangan membuat tarif palsu.
5.  **Layanan:** pilihan berdasarkan kurir, harga, estimasi,
    loading/error/retry. Jangan menyajikan tarif lama sebagai tarif
    terbaru tanpa penjelasan.
6.  **Pembayaran:** pertahankan Midtrans dan metode existing, termasuk
    BCA, BNI, BRI, Mandiri, Permata jika tersedia. Jangan mengubah
    kontrak/payment mechanism.
7.  **Ringkasan:** item terpilih, thumbnail, nama, quantity, harga,
    subtotal, ongkir, promo, total. Total final harus sesuai backend.
8.  **Sticky CTA:** total dan Bayar Sekarang, loading, disable saat
    request, cegah double submission, error jelas, safe area.

Offline: ringkasan lokal hanya pratinjau. Pembuatan order/pembayaran
harus meminta koneksi. Jika harga, ongkir, stok, atau promo berubah
ketika online kembali, tampilkan perubahan dan minta konfirmasi ulang.

## 3.6 Payment Instruction

-   AppBar/back, status, label VA, nominal, kartu VA, Salin, countdown
    dari `expiry_time` backend, instruksi, riwayat pembayaran.
-   Mandiri: Biller Code dan Bill Key terpisah sesuai respons Midtrans.
-   Status: Pending, Settlement, Expired, Cancelled, Denied, Failed.
-   Copy VA/Bill Key, refresh status endpoint existing, tampilkan semua
    payment attempts.
-   Jangan membuat VA/Bill Key/status dummy.
-   Pertahankan Midtrans Core API dan webhook.
-   Offline: tampilkan instruksi tersimpan dengan waktu update; status
    terbaru perlu refresh online.

## 3.7 Order History

-   Header Pesanan Saya, filter status horizontal, kartu pesanan.
-   Nomor, tanggal, status chip, thumbnail, total, CTA sesuai status.
-   Filter harus berdasarkan status backend.
-   Aksi: detail, lacak, bayar kembali jika valid, konfirmasi diterima
    sesuai aturan existing.
-   Jangan membuat status baru.
-   Offline: tampilkan riwayat cache dengan penanda belum tentu terbaru;
    jangan mengubah status menjadi final secara lokal.

## 3.8 Order Detail

Kelompokkan status/timeline, pengiriman, produk, ringkasan harga, metode
pembayaran, transaksi, dan action sesuai status. CTA harus mengikuti
backend. Cache boleh ditampilkan offline dengan waktu sinkronisasi.

## 3.9 Profile

-   Header Farm Green, avatar, nama, email/informasi akun, edit.
-   Saldo hanya jika benar-benar tersedia; jangan membuat dummy.
-   Menu Pesanan Saya, Keranjang, Alamat Saya, Pengaturan, Bantuan,
    Tentang TaniMart.
-   Semua menu menuju halaman benar.
-   Logout dengan konfirmasi.
-   Theme selector Light/Dark/System.

## 3.10 Login/Register

Background cream, logo, form putih rounded, border lembut, CTA Farm
Green, validasi, loading/error, toggle password. Jangan mengubah
authentication flow atau menyimpan password secara tidak aman.

------------------------------------------------------------------------

# 4. FITUR TAMBAHAN DARI PRD_TOKOTANI-2

## 4.1 Counter Home

Tambahkan counter total produk tersedia, badge jumlah item cart, dan
jumlah kategori jika data tersedia. Ambil dari state in-memory/cache.
Jangan membuat request API khusus counting. Gunakan Selector/Consumer
hanya pada widget angka. Jangan memicu rebuild seluruh Home. Jika data
tidak tersedia, sembunyikan atau gunakan fallback yang tidak
menyesatkan.

## 4.2 Promo otomatis dari Web Admin

Audit tabel produk dan admin panel dahulu. Jika belum tersedia,
tambahkan field nullable: - `harga_diskon` - `promo_mulai` -
`promo_selesai`

Backend: - Form admin untuk harga diskon dan periode. - Validasi harga
diskon positif dan di bawah harga normal. - Validasi periode. - Evaluasi
aktif di server menggunakan waktu server. - API mengembalikan
`harga_akhir` dan `is_promo`. - Promo tidak aktif/kedaluwarsa
menggunakan harga normal. - Field baru backward-compatible. - Backend
menghitung ulang harga ketika checkout.

Flutter: - Cukup baca `is_promo` dan `harga_akhir`. - Jangan menghitung
tanggal promo per product card. - Harga normal dicoret; harga promo
menggunakan Tomato Coral atau Farm Green dengan kontras cukup. - Cache
promo boleh ditampilkan offline dengan label harga dapat berubah. -
Checkout tetap meminta harga final ke backend.

## 4.3 Theme Light/Dark/System

-   Audit ThemeProvider existing.
-   Gunakan Provider/ChangeNotifier bila sesuai.
-   Simpan lokal via Hive atau storage existing; jangan menambah
    dependency tanpa kebutuhan.
-   Perubahan tema instan tanpa loading.
-   Pasang melalui `MaterialApp.theme`, `darkTheme`, `themeMode`.
-   Semua halaman/component mengikuti tema.
-   Backend `theme_preference` dan `PATCH /api/user/theme` bersifat
    opsional, hanya jika sinkronisasi antarperangkat diperlukan dan
    belum tersedia.
-   Endpoint harus terautentikasi dan hanya mengubah preferensi user
    terkait.
-   Saat offline, preferensi lokal tetap berlaku. Sinkronisasi gagal
    tidak boleh menghapus pilihan lokal.

## 4.4 Notifikasi in-app

Audit Laravel Notifications dan webhook existing sebelum membuat tabel
baru.

Jika belum tersedia, struktur yang diusulkan: - `id`, `user_id`,
`title`, `message`, `type` (`order`, `payment`, `promo`), `reference_id`
nullable, `is_read`, `created_at`.

Backend: - Notifikasi dibuat saat status order/payment berubah. -
Perhatikan webhook Midtrans berulang agar tidak terjadi duplikasi. -
User hanya dapat membaca notifikasinya sendiri. - Jangan memasukkan data
sensitif pembayaran. - Gunakan pagination jika diperlukan. - Endpoint
usulan `GET /api/notifications` (daftar + `unread_count`) dan
`PATCH /api/notifications/{id}/read`. Sesuaikan konvensi route existing.

Flutter: - Ikon lonceng dan badge di Home tanpa merombak layout. - Fetch
saat aplikasi dibuka, Home dibuka, pull-to-refresh, atau
`AppLifecycleState.resumed`. - Hindari polling agresif. - Cache
notifikasi terakhir di Hive. - Daftar dengan kartu rounded dan
StatusChip. - Sediakan loading, empty, error, retry, offline. -
Mark-read offline boleh dicatat sebagai intent lokal jika aman; jangan
menganggap server sudah mengonfirmasi sebelum respons berhasil. -
Implementasi ini adalah in-app notification dengan refresh terkontrol,
bukan push real-time. Jangan mengklaim notifikasi tiba saat aplikasi
tertutup. - Jangan menambah Firebase/FCM kecuali ada keputusan terpisah.

------------------------------------------------------------------------

# 5. STRATEGI OFFLINE-FIRST DAN CACHE

Buat matriks untuk setiap data: sumber server, cache lokal, boleh dibaca
offline, waktu refresh, aturan stale, dan apakah mutasi butuh online.

  -----------------------------------------------------------------------
  Data              Cache             Baca offline      Aksi yang perlu
                                                        online
  ----------------- ----------------- ----------------- -----------------
  Kategori          Ya                Ya                Mutasi admin

  Katalog/detail    Ya                Ya, label stale   Validasi checkout

  Cart              Ya                Ya                Sinkronisasi
                                                        sesuai API

  Profil            Sesuai keamanan   Data terakhir     Perubahan profil
                                                        sesuai API

  Theme             Ya                Ya                Sinkronisasi
                                                        opsional

  Notifikasi        Ya                Ya, data terakhir Mark read server

  Order history     Ya                Ya, data terakhir Aksi order

  Ongkir            Referensi saja    Bukan tarif final Ya

  Payment           Instruksi sah     Baca data         Status final
                    tersimpan         terakhir          
  -----------------------------------------------------------------------

Aturan: - Gunakan Hive/cache existing. - Jangan menyimpan data sensitif
tanpa perlindungan. - Tetapkan expiry/refresh yang sederhana. -
Tampilkan waktu terakhir sinkronisasi jika relevan. - Jangan menimpa
cache berguna dengan respons error kosong. - Bedakan loading, offline,
stale, empty, server error. - Cache harus terisolasi per akun dan
dibersihkan/diamankan saat logout sesuai kebijakan. - Sinkronisasi saat
aplikasi kembali online atau layar dibuka; hindari request berulang. -
Konflik stok/harga harus ditinjau pengguna sebelum checkout. - Jangan
otomatis mengirim transaksi yang nilainya berubah tanpa konfirmasi.

------------------------------------------------------------------------

# 6. KOMPONEN, ANIMASI, DAN PERFORMA

Audit dan reuse: AppBar, AppSearchField, CategoryTile, CategoryBadge,
ProductCard, ProductRailCard, QuantitySelector, AppButton, AppCard,
BottomActionBar, StatusChip, PaymentInfoRow, PaymentCodeField,
PaymentCountdown, EmptyState, Skeleton, ErrorState.

Animasi yang boleh diprioritaskan: shared element foto produk, spring
toggle/bottom sheet, stagger 30--50 ms jika performa cukup, animated
checkbox, item removal, layout quantity, filter transition, feedback Add
to Cart, page transition konsisten.

Aturan: - Exit animation lebih cepat daripada entrance. - Hindari
animasi dekoratif berulang. - Hormati Reduce Motion. - Hindari nested
Consumer luas dan kalkulasi berat di build. - Gunakan list builder dan
state update terlokalisasi. - Tidak menambah dependency tanpa alasan
teknis kuat.

------------------------------------------------------------------------

# 7. BATASAN TEKNIS

Pertahankan Flutter/Dart, Laravel REST API, Provider/ChangeNotifier,
routing, model/repository/service, API contract, authentication, Hive,
checkout, RajaOngkir Komerce, Leaflet, Midtrans Core API, payment
history, dan order lifecycle.

Dilarang: - Migrasi Provider ke GetX. - Membuat project baru. -
Mengganti API/database dengan dummy. - Mengubah backend tanpa kebutuhan
jelas. - Mengubah payment state machine. - Menghapus fitur existing. -
Mengubah kontrak API secara breaking. - Menghapus perubahan lokal tim. -
Menambah dependency tanpa alasan kuat. - Mengklaim fitur berhasil tanpa
pengujian.

Perubahan backend hanya jika audit membuktikan perlu: selected checkout,
promo, theme preference opsional, notifications. Setiap perubahan harus
memiliki alasan, dampak API, migration jika perlu, validasi, otorisasi,
backward compatibility, dan test.

------------------------------------------------------------------------

# 8. WORKFLOW IMPLEMENTASI

## Phase 1 --- Audit dan baseline

Periksa branch/working tree, keamanan perubahan lokal, struktur
Flutter/Laravel, halaman, route, provider, model, service, endpoint,
tabel, cache. Jalankan baseline `flutter analyze` dan test. Catat issue
lama.

## Phase 2 --- Design system dan theme

Selaraskan token halaman dengan Home. Implementasikan Light/Dark/System.
Rapikan reusable components. Jangan merombak Home.

## Phase 3 --- Data/cache/backend

Audit API, cache, promo, admin, notifications, webhook, theme, selected
checkout. Implementasikan hanya yang belum ada dan jaga backward
compatibility.

## Phase 4 --- Redesign halaman

Category → Catalog → Product Detail → Cart → Checkout → Payment
Instruction → Order History → Order Detail → Profile → Login/Register.

Setiap halaman harus memiliki state loading, empty, error, retry, dan
offline/stale yang sesuai.

## Phase 5 --- Cart dan checkout

Checkbox, select all, indeterminate, selected count, subtotal, persist,
selected checkout, pertahankan item tidak dipilih, validasi backend,
cegah double submit.

## Phase 6 --- Fitur tambahan

Counter Home, promo Web Admin, theme, notifikasi in-app, cache
notifikasi, refresh saat resumed. Jangan merombak Home.

## Phase 7 --- QA

Unit/widget/API tests, cart/checkout end-to-end, payment,
offline/online, Light/Dark/System, responsive, regression.

## Phase 8 --- Final review

Periksa diff, file build/cache, dependency, migration, test, dan
laporan. Jangan menyatakan selesai jika ada bagian belum diverifikasi.

------------------------------------------------------------------------

# 9. QUALITY ASSURANCE

Jalankan dari folder Flutter yang benar:

``` bash
flutter pub get
flutter analyze
flutter test
```

Jika backend berubah, jalankan test Laravel terkait dan uji migration di
environment development. Jangan menjalankan migration destruktif di
production.

Ukuran layar minimal: 360×640, 390×844, 400×800, dan 1280×800 jika
didukung. Periksa overflow, teks terpotong, tombol menutupi konten, safe
area, grid, gambar, sticky CTA, Light/Dark.

Test Cart: - Pilih satu/beberapa, select all, deselect all, partial
selection. - Ubah quantity, hapus item selected/unselected. - Pindah
halaman dan restart aplikasi. - Checkout selected items saja. - Item
tidak terpilih tetap ada. - Uji stok tidak cukup dan harga berubah.

Test Checkout: - Ubah alamat/lokasi/kurir/layanan/metode. - Ongkir
berhasil/gagal. - Total sesuai backend. - Double tap CTA. - Koneksi
terputus saat submit. - Tidak ada order ganda.

Test Payment: - BCA, BNI, BRI, Mandiri, Permata jika tersedia. - Copy
VA/Biller Code/Bill Key. - Countdown, refresh, payment history. -
Webhook berulang. - Semua status payment yang didukung. - Offline saat
membuka instruksi.

Test Promo: - Belum mulai, aktif, berakhir, harga invalid, tanpa
promo. - Cache promo offline. - Harga berubah sebelum checkout.

Test Notification: - Order/payment/promo. - Unread count, mark read. -
User tidak dapat membaca notifikasi user lain. - Webhook duplikat tidak
menggandakan notifikasi. - Cache offline dan refresh resumed.

Test Offline: - Katalog/detail cache. - Cart lokal. - Notifikasi dan
riwayat cache. - Checkout offline tidak dianggap berhasil. - Online
kembali dan refresh. - Konflik stok/harga. - Cache akun tidak bocor
setelah logout/login akun lain.

------------------------------------------------------------------------

# 10. DEFINITION OF DONE

Pekerjaan selesai hanya jika: - Semua halaman selain Home konsisten
dengan Fresh Harvest dan referensi. - Home tetap utuh kecuali
counter/lonceng yang terisolasi. - Light/Dark/System konsisten. - Cart
memiliki checkbox/select all/selected subtotal. - Checkout hanya membawa
item terpilih. - Item tidak terpilih tetap di cart. - Backend
memvalidasi stok, harga, promo, ongkir, dan total. - Tidak ada order
ganda. - Promo dikelola admin dan dievaluasi backend. - Theme tersimpan
lokal dan sinkronisasi opsional aman. - Notifikasi order/payment/promo,
unread count, mark read, cache berjalan. - Data baca tersedia offline
jika pernah tersimpan. - Transaksi tidak dianggap berhasil tanpa
validasi backend. - RajaOngkir, Leaflet, Midtrans, webhook,
authentication, dan order lifecycle tidak regresi. - Responsive dan
tidak overflow. - `flutter analyze` dan `flutter test` lulus, atau issue
lama/kegagalan dijelaskan dengan bukti. - Semua fitur yang diklaim
selesai benar-benar diuji.

------------------------------------------------------------------------

# 11. LAPORAN AKHIR WAJIB

Laporkan: 1. Ringkasan. 2. Halaman yang diperbarui. 3. Komponen
reusable. 4. Perubahan design system. 5. Cart selection dan checkout. 6.
Promo/Web Admin. 7. Theme. 8. Notification. 9. Offline/cache. 10.
Perubahan backend: migration/model/controller/endpoint. 11. Daftar file
berubah. 12. Dependency baru dan alasan. 13. Hasil `flutter analyze`.
14. Hasil `flutter test`. 15. Hasil API/backend test. 16. Hasil
responsive test. 17. Hasil offline/online test. 18. Fitur belum selesai
dan alasan. 19. Risiko dan tindak lanjut.

Bedakan secara jujur: sudah diimplementasikan, sudah diuji dan lulus,
diimplementasikan tetapi belum diuji, atau belum diimplementasikan.
Jangan mengklaim test berhasil jika belum dijalankan.

------------------------------------------------------------------------

# 12. FINAL EXECUTION INSTRUCTION

Implementasikan langsung pada project TaniMart yang sudah ada. Baca
dokumen ini seluruhnya dan audit project sebelum coding. Pastikan branch
dan working tree aman; jangan menghapus pekerjaan anggota tim.

Pertahankan fitur existing, Home, Provider/ChangeNotifier, API contract,
autentikasi, RajaOngkir, Leaflet, Midtrans, webhook, payment state
machine, dan order lifecycle. Jangan memakai dummy data. Jangan menambah
dependency tanpa alasan kuat. Terapkan Offline-First pada data yang aman
dibaca; transaksi tetap membutuhkan validasi backend.

Jika menemukan konflik: 1. Jelaskan kondisi existing. 2. Jelaskan
kebutuhan PRD. 3. Pilih perubahan paling kecil risikonya. 4. Jaga
backward compatibility. 5. Catat dampak dan test. 6. Jangan menghapus
fungsi penting tanpa persetujuan.

Jangan berhenti pada audit, dokumentasi, mockup, atau satu halaman.
Selesaikan seluruh scope, lakukan QA, dan berikan laporan berdasarkan
implementasi serta hasil pengujian nyata.

**Hasil yang diharapkan:** TaniMart memiliki desain Fresh Harvest yang
konsisten, alur belanja dan transaksi tetap utuh, fitur tambahan
berjalan ringan, dan data yang pernah dimuat dapat diakses saat offline
tanpa mengorbankan keakuratan transaksi.
