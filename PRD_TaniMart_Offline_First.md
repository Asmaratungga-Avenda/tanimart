# PRODUCT REQUIREMENTS DOCUMENT (PRD)
# TANIMART — FULL UI/UX REDESIGN
## Scope: All Pages Except Home

---

# 1. PROJECT OBJECTIVE

Lakukan redesign menyeluruh pada seluruh halaman aplikasi TaniMart selain Home.

Gunakan gambar referensi yang dilampirkan sebagai VISUAL SOURCE OF TRUTH.

Home saat ini sudah selesai diperbarui dan harus dipertahankan sebagai standar identitas visual. Seluruh halaman lain harus mengikuti bahasa desain, warna, komponen, proporsi, dan karakter visual Home serta gambar referensi.

Tujuan redesign:

- Membuat seluruh halaman lebih colorful dan tegas.
- Memiliki karakter Fresh Harvest yang konsisten.
- Menghilangkan tampilan kaku dan monoton.
- Menggunakan layout rounded, modern, dan friendly.
- Memperjelas hierarki informasi.
- Meningkatkan kenyamanan pengguna saat berbelanja.
- Memperbaiki fungsi keranjang dengan sistem pemilihan produk.
- Menyempurnakan UX checkout.

PENTING:
Jangan membuat ulang halaman Home. Jangan mengubah desain Home yang sudah disetujui kecuali ditemukan bug yang benar-benar perlu diperbaiki.

Project sudah tersedia. Implementasikan langsung pada project yang ada.

---

# 2. DESIGN REFERENCE

Gunakan gambar referensi yang dilampirkan sebagai acuan utama untuk halaman:

1. Kategori.
2. Katalog produk.
3. Detail produk.
4. Keranjang.
5. Checkout.
6. Instruksi pembayaran.
7. Riwayat pesanan.
8. Profil.

Jangan hanya mengambil inspirasi warna. Ikuti juga:

- Komposisi layout.
- Ukuran elemen.
- Padding dan spacing.
- Proporsi foto produk.
- Bentuk kartu.
- Bentuk tombol.
- Penempatan informasi.
- Visual hierarchy.
- Navigasi.
- Penggunaan warna kategori.
- Posisi CTA.

Hasil akhir harus terlihat sebagai satu aplikasi yang sama, bukan kumpulan halaman dengan desain berbeda.

---

# 3. DESIGN IDENTITY

Nama konsep:

**Fresh Harvest — Playful Grocery Commerce**

Karakter:
- Fresh.
- Colorful.
- Bold.
- Rounded.
- Friendly.
- Modern.
- Clean.
- Product-focused.

Hindari:
- AI-generated generic dashboard.
- Card identik yang bertumpuk.
- Glassmorphism.
- Background transparan.
- Shadow berlebihan.
- Gradient dekoratif yang tidak diperlukan.
- Emoji sebagai pengganti ikon UI.
- Tombol terlalu besar.
- Layout terlalu padat.
- Elemen dekoratif yang mengganggu produk.

---

# 4. DESIGN SYSTEM

Pertahankan sistem warna Fresh Harvest yang telah disepakati.

## Brand palette

| Nama | Hex | Penggunaan |
|---|---|---|
| Farm Green | #176B45 | Primary brand dan CTA |
| Fresh Leaf | #1E7A4E | Secondary dan interactive state |
| Harvest Yellow | #F2B544 | Highlight dan promo |
| Tomato Coral | #E76F51 | Diskon dan aksen kategori |

## Supporting palette

| Nama | Hex |
|---|---|
| Page background | #F7F9EF |
| Surface | #FFFFFF |
| Soft green | #EAF1DF |
| Border | #E5E9E0 |
| Primary text | #18221B |
| Secondary text | #5C6A5F |

## Category color

| Kategori | Warna |
|---|---|
| Sayuran | #176B45 |
| Buah-buahan | #E76F51 |
| Bahan pokok | #F2B544 |
| Protein | #76A9D0 |
| Bumbu dapur | #A68AC7 |
| Kebutuhan rumah | #65BDB0 |

Setiap warna kategori harus konsisten pada tile, filter, dan label foto produk.

## Contrast rules

- Farm Green menggunakan teks putih.
- Fresh Leaf menggunakan teks putih.
- Harvest Yellow menggunakan teks gelap.
- Tomato Coral menggunakan teks gelap.
- Pastikan teks pada semua permukaan memiliki kontras memadai.
- Jangan menggunakan teks putih pada background kuning atau coral jika kontrasnya tidak mencukupi.

## Shape and spacing

| Elemen | Ukuran |
|---|---:|
| Page horizontal padding | 16–20 px |
| Section spacing | 20–26 px |
| Card radius | 16–22 px |
| Large container radius | 22–28 px |
| Input height | 46–50 px |
| Primary button | 48–54 px |
| Small action button | 34–40 px |
| Category badge radius | 7–9 px |

Gunakan design tokens yang sudah ada jika masih sesuai. Jangan membuat sistem token kedua yang bertentangan dengan sistem Home.

---

# 5. PAGE REQUIREMENTS

## A. CATEGORY PAGE

### Tujuan
Memudahkan pengguna menemukan produk berdasarkan kategori.

### Layout

- AppBar dengan tombol kembali dan judul Kategori.
- Search icon di kanan.
- Grid kategori dua kolom.
- Setiap kategori memiliki gambar produk representatif.
- Setiap kategori mempunyai background pastel sesuai identitas warna.
- Nama kategori bold dan mudah dibaca.
- Kartu kategori rounded.
- Berikan jarak antar-kartu yang cukup.

### Interaksi

- Klik kategori membuka katalog dengan kategori terpilih.
- Kategori aktif mempunyai visual state yang jelas.
- Search dapat mencari kategori atau mengarahkan ke pencarian produk sesuai fungsi existing.
- Jangan membuat kategori statis jika data kategori tersedia dari API.

### Visual direction
Ikuti halaman Kategori pada gambar referensi: colorful category tiles dengan gambar besar, background berbeda, dan teks yang tegas.

---

## B. PRODUCT CATALOG PAGE

### Tujuan
Menyediakan pengalaman pencarian dan penjelajahan produk yang mudah.

### Layout

1. AppBar.
2. Search field.
3. Filter kategori horizontal.
4. Sorting dropdown.
5. Jumlah produk.
6. Grid produk dua kolom.

### Product card

- Foto produk dominan.
- Background foto mengikuti warna pastel kategori.
- Label kategori di kiri atas foto.
- Favorite button di kanan atas.
- Nama produk.
- Harga bold.
- Satuan produk.
- Tombol tambah kecil.
- Informasi stok jika diperlukan.

### Interaksi

- Search produk.
- Filter kategori.
- Sorting.
- Pagination atau loading sesuai implementasi existing.
- Tambah ke keranjang.
- Buka detail produk.

### Ketentuan
Gunakan data API sebenarnya. Jangan membuat produk dummy.

---

## C. PRODUCT DETAIL PAGE

### Tujuan
Memberikan informasi produk secara lengkap dan membantu pengguna mengambil keputusan pembelian.

### Layout

Bagian atas:
- Foto produk besar.
- Background pastel kategori.
- Tombol kembali.
- Favorite button.
- Share action jika tersedia.

Bagian informasi:
- Label kategori.
- Nama produk.
- Rating jika tersedia dari data sebenarnya.
- Harga.
- Satuan.
- Status stok.
- Deskripsi produk.

Bagian pembelian:
- Quantity selector.
- Tombol tambah ke keranjang.
- Tombol beli sekarang.

### Interaksi

- Shared element transition dari foto product card menuju foto detail.
- Quantity selector tidak boleh melebihi stok.
- Tombol tambah memberikan feedback.
- Beli sekarang menggunakan alur checkout existing.
- Foto produk tidak tertutup tombol.

### Bottom action
Gunakan bottom action bar yang solid, rapi, dan tidak menutupi konten scroll.

---

# 6. CART PAGE — MAJOR FUNCTIONAL IMPROVEMENT

Bagian ini bukan sekadar redesign visual. Fungsi keranjang harus ditingkatkan.

## A. Konsep

Terapkan konsep pemilihan produk seperti Shopee.

Keranjang bukan hanya tempat menampung barang, tetapi tempat pengguna menentukan produk mana yang ingin dibeli.

## B. Cart item layout

Setiap item harus memiliki:

- Checkbox di sisi kiri.
- Thumbnail produk.
- Nama produk.
- Kategori jika relevan.
- Harga satuan.
- Satuan produk.
- Quantity selector.
- Tombol hapus.
- Subtotal item.

Contoh susunan:

[✓] [Foto Produk] Nama Produk
                     Rp12.000 / 500 gr
                     [-] 1 [+]

## C. Selection functionality

Implementasikan:

1. Checkbox setiap produk.
2. Pilih semua.
3. Batalkan semua pilihan.
4. Status selected dan unselected.
5. Selected item count.
6. Selected quantity count.
7. Selected subtotal.

Aturan:

- Hanya produk terpilih yang masuk ke perhitungan subtotal checkout.
- Produk yang tidak dipilih tetap tersimpan di keranjang.
- Mengubah jumlah produk yang dipilih harus memperbarui subtotal.
- Menghapus produk harus memperbarui seluruh ringkasan.
- Jika produk terpilih dihapus, state selection harus diperbarui.
- Jika keranjang kosong, tampilkan empty state yang menarik.

## D. Select all

Checkbox Pilih Semua harus:

- Memilih seluruh produk yang tersedia.
- Membatalkan seluruh pilihan saat ditekan kembali.
- Mendukung kondisi sebagian produk dipilih.
- Menampilkan selected count yang benar.

## E. Bottom cart summary

Gunakan sticky bottom action bar dengan:

- Checkbox Pilih Semua.
- Total produk terpilih.
- Subtotal produk terpilih.
- Tombol Checkout.

Contoh:

Pilih Semua

Total (2 produk)
Rp37.000

[Checkout (2)]

Tombol checkout menampilkan jumlah produk yang dipilih, bukan seluruh produk dalam keranjang.

## F. Checkout behavior

- Jika tidak ada produk yang dipilih, tombol checkout disabled.
- Jika pengguna menekan checkout, hanya produk terpilih yang diteruskan.
- Produk yang tidak dipilih tetap berada di keranjang.
- Jangan menghapus seluruh keranjang setelah checkout.
- Setelah order berhasil dibuat, hapus hanya item yang benar-benar masuk ke pesanan sesuai mekanisme existing.
- Pastikan quantity dan stock divalidasi kembali oleh backend.
- Jangan mempercayai subtotal dari frontend sebagai nilai final transaksi.

## G. State persistence

Periksa mekanisme cart persistence yang sudah ada.

Pastikan selection state tidak menyebabkan data cart rusak ketika:
- Pengguna berpindah halaman.
- Aplikasi mengalami rebuild.
- Pengguna kembali ke halaman keranjang.
- Jumlah produk berubah.
- Produk dihapus.

Gunakan Provider/ChangeNotifier existing. Jangan mengganti state management.

---

# 7. CHECKOUT PAGE — MAJOR UX IMPROVEMENT

Checkout harus dibuat lebih terstruktur dan mudah dipahami.

Jangan hanya menampilkan seluruh informasi dalam satu card panjang.

## A. Checkout progress

Tampilkan progress step:

1. Alamat.
2. Kurir.
3. Pembayaran.
4. Ringkasan.

Gunakan garis progress dan warna state:
- Selesai: Farm Green.
- Aktif: Fresh Leaf.
- Belum dikerjakan: neutral.

## B. Shipping address

Tampilkan:
- Ikon lokasi.
- Label alamat.
- Nama penerima.
- Nomor telepon.
- Alamat lengkap.
- Tombol Ubah.

Jika alamat belum tersedia, tampilkan CTA Tambah Alamat.

## C. Location preview

Jika sistem existing menggunakan Leaflet:

- Pertahankan pemilihan lokasi.
- Tampilkan preview lokasi.
- Pastikan koordinat dan alamat yang digunakan sama.
- Jangan menambahkan langkah pemilihan tujuan yang duplikatif.
- Jangan mengganti sistem lokasi existing tanpa alasan teknis.

## D. Courier selection

Tampilkan pilihan kurir dalam bentuk option tile yang jelas.

Pisahkan kurir internal dan eksternal jika memang demikian pada sistem existing.

Informasi yang ditampilkan:
- Nama kurir.
- Layanan.
- Estimasi.
- Ongkir.

Selected state harus jelas menggunakan warna brand.

Pertahankan RajaOngkir Komerce dan tarif internal yang sudah berjalan.

Jangan membuat tarif ongkir palsu.

## E. Shipping service

Tampilkan layanan pengiriman berdasarkan kurir yang dipilih.

- Radio/selection state.
- Harga ongkir.
- Estimasi pengiriman.
- Loading saat mengambil tarif.
- Error state jika tarif gagal diambil.

Jangan menggunakan tarif lama atau tarif palsu ketika request gagal.

## F. Payment method

Tampilkan metode pembayaran dengan visual grouping yang rapi.

Pertahankan metode pembayaran existing termasuk integrasi Midtrans.

Untuk pilihan bank:
- BCA.
- BNI.
- BRI.
- Mandiri.
- Permata.

Jangan mengubah kontrak API atau mekanisme pembayaran.

## G. Order summary

Tampilkan:
- Daftar produk terpilih.
- Thumbnail.
- Nama produk.
- Quantity.
- Harga.
- Subtotal.
- Ongkir.
- Total pembayaran.

Total harus sesuai hasil validasi backend.

## H. Sticky checkout action

Gunakan bottom action bar:

Total Pembayaran
Rp xxx

[Bayar Sekarang]

Ketentuan:
- CTA tidak menutupi konten.
- Safe area diperhatikan.
- Tombol memiliki loading state.
- Cegah double submission.
- Tampilkan error dengan jelas.
- Jangan membuat order ganda akibat klik berulang.

---

# 8. PAYMENT INSTRUCTION PAGE

Ikuti komposisi halaman instruksi pembayaran pada gambar referensi.

### Layout

- AppBar dengan tombol kembali.
- Status pembayaran.
- Label Pembayaran VA.
- Nominal pembayaran besar.
- Kartu Virtual Account.
- Tombol Salin.
- Countdown pembayaran.
- Langkah pembayaran.
- Tombol riwayat pembayaran.

### Mandiri
Tampilkan Biller Code dan Bill Key secara terpisah sesuai respons Midtrans.

### Status
Dukung:
- Pending.
- Settlement.
- Expired.
- Cancelled.
- Denied.
- Failed.

### Functional requirements

- Copy VA/Bill Key berfungsi.
- Countdown berdasarkan expiry_time backend.
- Refresh status menggunakan endpoint existing.
- Riwayat menampilkan seluruh payment attempts.
- Status tidak boleh dibuat berdasarkan asumsi frontend.
- Tidak boleh membuat nomor VA atau Bill Key dummy.

Pertahankan Midtrans Core API dan webhook.

---

# 9. ORDER HISTORY PAGE

### Layout

- Header Pesanan Saya.
- Filter status horizontal.
- Daftar kartu pesanan.
- Nomor pesanan.
- Tanggal.
- Status chip.
- Thumbnail produk.
- Total pembayaran.
- CTA sesuai status.

### Filter
Gunakan status pesanan yang benar-benar tersedia pada backend.

### Card design
- Surface putih solid.
- Border lembut.
- Radius besar.
- Status badge berwarna.
- Produk ditampilkan secara ringkas.
- Informasi total jelas.

### Interaksi
- Filter pesanan.
- Lihat detail.
- Lacak pesanan.
- Bayar kembali jika status memungkinkan.
- Konfirmasi pesanan diterima sesuai aturan existing.

Jangan membuat status pesanan baru tanpa dukungan backend.

---

# 10. ORDER DETAIL PAGE

Tampilkan informasi secara berkelompok:

1. Status pesanan dan timeline.
2. Informasi pengiriman.
3. Daftar produk.
4. Ringkasan harga.
5. Metode pembayaran.
6. Informasi transaksi.
7. Action sesuai status.

Gunakan status color yang konsisten dan mudah dibedakan.

CTA harus mengikuti state pesanan sebenarnya.

---

# 11. PROFILE PAGE

Ikuti halaman profil pada gambar referensi.

### Header

- Background Farm Green.
- Foto/avatar pengguna.
- Nama pengguna.
- Email atau informasi akun.
- Edit profile action.

### Saldo atau informasi akun
Jika fitur saldo TaniMart benar-benar tersedia, tampilkan dengan card hijau yang menonjol.

Jangan membuat saldo dummy jika belum tersedia.

### Menu

Kelompokkan:
- Pesanan Saya.
- Keranjang.
- Alamat Saya.
- Pengaturan.
- Bantuan.
- Tentang TaniMart.

### Interaksi
Semua menu harus mengarah ke halaman yang benar.

Logout harus menggunakan konfirmasi.

Theme selector tetap mendukung:
- Light.
- Dark.
- System.

---

# 12. LOGIN AND REGISTER

Pertahankan desain Home sebagai acuan identitas.

- Background cream.
- Logo TaniMart.
- Form putih rounded.
- Input dengan border lembut.
- CTA Farm Green.
- Validasi jelas.
- Loading state.
- Error state.
- Toggle password.

Jangan mengubah authentication flow.

---

# 13. REUSABLE COMPONENTS

Audit komponen yang sudah tersedia sebelum membuat komponen baru.

Gunakan atau sesuaikan:
- AppBar.
- AppSearchField.
- CategoryTile.
- CategoryBadge.
- ProductCard.
- ProductRailCard.
- QuantitySelector.
- AppButton.
- AppCard.
- BottomActionBar.
- StatusChip.
- PaymentInfoRow.
- PaymentCodeField.
- PaymentCountdown.
- EmptyState.
- Skeleton.
- ErrorState.

Jangan membuat implementasi duplikat apabila komponen existing masih dapat digunakan.

Semua komponen menggunakan design tokens yang sama dengan Home.

---

# 14. ANIMATION AND INTERACTION

Gunakan animasi yang halus dan memiliki fungsi.

Prioritas:
- Shared element product image transition.
- Spring untuk toggle dan bottom sheet.
- Stagger 30–50 ms untuk daftar produk.
- Animated selection checkbox.
- Animated item removal di keranjang.
- Animated layout ketika jumlah item berubah.
- Smooth filter transition.
- Morph button pada Add to Cart.
- Page transition yang konsisten.

Exit animation harus lebih cepat daripada entrance animation.

Jangan menggunakan animasi dekoratif yang terus berulang.

Perhatikan performa dan Reduce Motion.

---

# 15. TECHNICAL CONSTRAINTS

Pertahankan arsitektur existing:

- Flutter.
- Laravel API.
- Provider/ChangeNotifier.
- Existing routing.
- Existing models.
- Existing repositories/services.
- Existing API contract.
- Existing authentication.
- Existing Hive cache.
- Existing checkout.
- RajaOngkir Komerce.
- Leaflet.
- Midtrans Core API.
- Payment history.
- Order lifecycle.

DILARANG:
- Migrasi Provider ke GetX.
- Membuat project baru.
- Mengganti API dengan dummy data.
- Mengubah backend tanpa kebutuhan yang jelas.
- Mengubah payment state machine.
- Menghapus fitur existing.
- Mengubah kontrak API hanya demi tampilan.
- Menghapus perubahan lokal yang tidak berkaitan.
- Menambahkan dependency tanpa alasan teknis yang kuat.

Perubahan backend hanya boleh dilakukan jika memang dibutuhkan untuk mendukung fungsi pemilihan produk di keranjang. Audit terlebih dahulu apakah backend sudah mendukung alur tersebut.

Jika diperlukan perubahan backend, jelaskan alasan dan dampaknya sebelum mengubah kontrak API.

---

# 16. IMPLEMENTATION WORKFLOW

Kerjakan seluruh scope secara bertahap:

PHASE 1 — AUDIT
- Audit seluruh halaman selain Home.
- Audit design tokens dan reusable components.
- Audit cart state management.
- Audit checkout data flow.
- Audit API dan order creation.

PHASE 2 — DESIGN SYSTEM
- Samakan seluruh halaman dengan identitas Home.
- Perbaiki komponen reusable.
- Pastikan light dan dark mode konsisten.

PHASE 3 — PAGE REDESIGN
- Category.
- Catalog.
- Product Detail.
- Cart.
- Checkout.
- Payment Instruction.
- Order History.
- Order Detail.
- Profile.
- Login/Register jika masih perlu penyesuaian.

PHASE 4 — CART FUNCTIONALITY
- Checkbox per produk.
- Select all.
- Selected subtotal.
- Selected item count.
- Checkout selected items.
- Pertahankan item yang tidak dipilih.

PHASE 5 — CHECKOUT UX
- Progress indicator.
- Address section.
- Location preview.
- Courier selection.
- Shipping service.
- Payment method.
- Order summary.
- Sticky CTA.

PHASE 6 — TESTING
- Test seluruh interaksi.
- Test cart selection.
- Test checkout.
- Test pembayaran.
- Test responsive.
- Test light/dark mode.

Jangan berhenti setelah audit, dokumentasi, atau satu halaman selesai. Selesaikan seluruh scope.

---

# 17. QUALITY ASSURANCE

Jalankan:

`flutter analyze`

`flutter test`

Uji layout minimal pada:
- 360 × 640.
- 390 × 844.
- 400 × 800.
- 1280 × 800 jika didukung.

Uji khusus keranjang:
- Memilih satu produk.
- Memilih beberapa produk.
- Select all.
- Deselect all.
- Mengubah quantity.
- Menghapus produk terpilih.
- Menghapus produk yang tidak dipilih.
- Checkout hanya produk terpilih.
- Produk tidak terpilih tetap berada di keranjang.

Uji khusus checkout:
- Mengubah alamat.
- Mengubah lokasi.
- Mengubah kurir.
- Mengubah layanan.
- Mengubah metode pembayaran.
- Menghitung ongkir.
- Memastikan total benar.
- Mencegah double submission.
- Memastikan order berhasil dibuat.

Uji pembayaran:
- Kelima pilihan bank.
- Copy VA.
- Copy Biller Code dan Bill Key.
- Countdown.
- Refresh status.
- Riwayat pembayaran.

Pastikan tidak ada:
- Overflow.
- Tombol menutupi konten.
- Teks terpotong.
- Data dummy.
- Total tidak konsisten.
- Navigasi rusak.
- Fungsi yang sebelumnya berjalan menjadi gagal.

---

# 18. DEFINITION OF DONE

Pekerjaan dianggap selesai jika:

- Semua halaman selain Home telah menggunakan desain baru.
- Desain mengikuti referensi visual.
- Seluruh halaman konsisten dengan Home.
- Warna kategori konsisten.
- Product card konsisten.
- Layout lebih colorful dan tegas.
- Keranjang memiliki checkbox dan pemilihan produk.
- Subtotal hanya menghitung produk terpilih.
- Checkout hanya membawa produk terpilih.
- Produk yang tidak dipilih tetap tersimpan.
- Checkout memiliki UX yang lebih baik.
- Integrasi RajaOngkir dan Midtrans tetap berfungsi.
- Semua halaman responsif.
- Tidak ada regresi fitur.
- Flutter analyze berhasil.
- Flutter test berhasil.

---

# 19. FINAL REPORT

Setelah implementasi, berikan laporan:

1. Halaman yang berhasil diperbarui.
2. Komponen yang dibuat atau diperbaiki.
3. Perubahan design system.
4. Perubahan fungsi keranjang.
5. Perubahan UX checkout.
6. File yang berubah.
7. Perubahan backend jika ada.
8. Hasil flutter analyze.
9. Hasil flutter test.
10. Hasil pengujian responsive.
11. Fitur yang belum berhasil dan alasannya.

---

# FINAL EXECUTION INSTRUCTION

Gunakan gambar referensi sebagai standar visual utama.

Home sudah selesai dan disetujui. Jangan merombak ulang Home.

Fokus pada seluruh halaman lainnya, terutama Keranjang dan Checkout.

Saya menginginkan perubahan visual yang nyata, bukan sekadar mengganti warna komponen lama.

**Implementasikan langsung pada project TaniMart yang sudah ada. Jangan hanya memberikan rekomendasi, mockup, atau dokumentasi. Pertahankan semua fitur existing dan pastikan seluruh halaman selesai sebelum menyatakan pekerjaan selesai.**