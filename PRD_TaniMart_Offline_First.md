# PRODUCT REQUIREMENTS DOCUMENT (PRD)
# Pengembangan Offline-First, REST API Reliability, dan Sinkronisasi Data
## TaniMart — Existing Flutter & Laravel E-Commerce Application

**Status:** Proposed  
**Jenis pengembangan:** Penambahan fitur pada aplikasi yang sudah berjalan  
**Platform:** Flutter Mobile Application  
**Backend:** Laravel REST API  
**Admin Panel:** Filament  
**Database:** MySQL  
**Manajemen state:** GetX

---

## 1. Ringkasan Proyek

TaniMart merupakan aplikasi e-commerce kebutuhan pertanian dan kebutuhan sehari-hari yang telah memiliki sistem katalog produk, keranjang belanja, alamat pengguna, checkout, pengiriman, pesanan, serta pengelolaan data melalui panel admin.

Pengembangan ini bertujuan meningkatkan keandalan aplikasi ketika menghadapi koneksi internet yang tidak stabil, memperbaiki pengalaman penggunaan saat mengambil data dari server, mempertahankan data penting di perangkat, serta memastikan transaksi tetap aman ketika terjadi gangguan komunikasi antara aplikasi dan server.

Seluruh pengembangan wajib dilakukan pada project TaniMart yang sudah tersedia. Tidak diperbolehkan membuat project baru, mengganti arsitektur utama tanpa alasan yang terbukti, atau menghilangkan fitur yang sudah berjalan.

## 2. Latar Belakang

Aplikasi e-commerce bergantung pada komunikasi antara aplikasi mobile dan server. Gangguan koneksi dapat menyebabkan katalog tidak tampil, informasi lama sulit dikenali, formulir checkout kehilangan data, atau pengguna tidak mengetahui apakah pesanan sudah berhasil diproses.

Masalah lain dapat terjadi ketika permintaan transaksi berhasil diterima server, tetapi responsnya tidak sampai ke aplikasi. Jika pengguna mencoba mengirim ulang tanpa perlindungan transaksi ganda, satu tindakan dapat menghasilkan lebih dari satu pesanan.

Oleh karena itu, TaniMart membutuhkan pengembangan yang mencakup:
- Pengalaman penggunaan yang lebih informatif saat berkomunikasi dengan server.
- Penyimpanan data yang aman untuk digunakan ketika offline.
- Pengelolaan checkout sementara ketika jaringan terputus.
- Perlindungan terhadap pengiriman transaksi berulang.
- Sinkronisasi dan penanganan perubahan data setelah koneksi kembali.

## 3. Tujuan Pengembangan

1. Memastikan pengguna tetap dapat mengakses informasi yang pernah dimuat ketika koneksi internet terputus.
2. Memberikan informasi yang jelas tentang status data dan transaksi.
3. Mengurangi risiko kehilangan data ketika pengguna sedang melakukan checkout.
4. Mencegah pesanan tercatat lebih dari satu kali akibat pengiriman ulang.
5. Memastikan harga, stok, ongkir, dan total transaksi selalu divalidasi berdasarkan kondisi terbaru.
6. Mempertahankan konsistensi data antara aplikasi mobile dan server.
7. Meningkatkan pengalaman penggunaan tanpa merusak fitur yang sudah tersedia.

## 4. Pengguna Sistem

### 4.1 Customer
- Melihat katalog produk.
- Mengelola keranjang dan alamat.
- Melakukan checkout.
- Melihat riwayat pesanan.
- Memantau status data dan sinkronisasi.
- Melanjutkan checkout yang tertunda.

### 4.2 Admin
- Mengelola produk, harga, stok, kategori, dan pesanan melalui sistem administrasi yang sudah tersedia.
- Melihat transaksi yang berhasil atau gagal.
- Memastikan perubahan data pada server menjadi sumber informasi utama.

### 4.3 Petugas atau pengelola pesanan
Jika peran ini sudah tersedia pada project, pengguna dapat menjalankan tugas sesuai hak akses yang telah berlaku. Pengembangan ini tidak membuat peran baru tanpa kebutuhan yang terverifikasi.

## 5. Ruang Lingkup Fitur

### 5.1 Peningkatan Status dan Keadaan Halaman

Setiap halaman yang mengambil data dari server harus memiliki empat keadaan yang berbeda.

**A. Loading**
- Menampilkan indikator pemuatan.
- Mencegah pengguna mengira halaman tidak merespons.
- Tidak menampilkan pesan kosong sebelum permintaan selesai.

**B. Success**
- Menampilkan data yang berhasil diterima.
- Menampilkan informasi sesuai kondisi terbaru yang tersedia.

**C. Empty**
- Menampilkan pesan bahwa data belum tersedia.
- Dibedakan dari kegagalan komunikasi dengan server.

**D. Error**
- Menampilkan informasi kegagalan yang mudah dipahami.
- Menyediakan tindakan mencoba kembali jika sesuai.
- Tidak menghilangkan data tersimpan yang masih dapat digunakan.

Fitur ini berlaku untuk katalog, detail produk, keranjang yang membutuhkan data server, alamat, riwayat pesanan, dan halaman lain yang relevan.

### 5.2 Penanganan Jenis Kesalahan

Aplikasi harus membedakan jenis kesalahan berikut:

| Jenis kesalahan | Perilaku yang diharapkan |
|---|---|
| Tidak ada koneksi | Menjelaskan bahwa koneksi internet bermasalah |
| Timeout | Memberi informasi bahwa server tidak merespons |
| Validasi (422) | Menampilkan kesalahan pada bagian formulir yang sesuai |
| Konflik transaksi (409) | Menjelaskan bahwa kondisi transaksi sudah berubah atau tidak dapat diproses |
| Kesalahan server (500) | Memberi informasi gangguan server dan opsi mencoba kembali |

Kesalahan pemrograman tidak boleh disamarkan sebagai kesalahan jaringan.

### 5.3 Validasi Formulir dan Checkout

- Setiap formulir memberikan informasi kesalahan yang jelas.
- Kesalahan ditampilkan pada kolom yang relevan.
- Data yang tidak valid tidak boleh masuk ke antrean transaksi.
- Pengguna dapat memperbaiki data tanpa harus mengulang seluruh proses.
- Informasi harga dan total tidak boleh dianggap sah hanya berdasarkan perhitungan aplikasi mobile.

Bagian yang harus mendapat perhatian meliputi:
- Nama penerima.
- Nomor telepon.
- Alamat pengiriman.
- Lokasi tujuan.
- Produk dan jumlah pembelian.
- Pilihan kurir dan layanan.
- Informasi checkout lainnya yang sudah tersedia.

### 5.4 Penyimpanan Katalog secara Offline

Pengguna tetap dapat membuka informasi produk yang pernah berhasil dimuat ketika tidak memiliki koneksi internet.

Cakupan:
- Daftar produk.
- Kategori produk.
- Informasi detail produk.
- Gambar produk yang sebelumnya tersedia di perangkat.

Ketentuan:
- Data tersimpan hanya menjadi salinan informasi server.
- Produk yang tidak lagi tersedia tidak boleh dianggap tersedia hanya karena masih ada di penyimpanan lokal.
- Informasi harga dan stok dari penyimpanan lokal harus diberi penanda bahwa data mungkin sudah tidak terbaru.
- Data lama tidak boleh digunakan sebagai dasar finalisasi transaksi.
- Data tersimpan yang kosong tidak boleh dianggap sebagai katalog berhasil dimuat.

### 5.5 Informasi Kesegaran Data

Aplikasi memberikan informasi kapan data terakhir diperbarui.

Ketentuan:
- Data dari server ditandai sebagai data terbaru setelah berhasil diperbarui.
- Data dari penyimpanan lokal diberi informasi bahwa data berasal dari penyimpanan perangkat.
- Pengguna dapat mengetahui waktu pembaruan terakhir.
- Ketika koneksi kembali dan data berhasil diperbarui, penanda data lama dihilangkan.
- Kegagalan pembaruan tidak boleh menghapus data lokal yang masih valid untuk ditampilkan sebagai informasi.

### 5.6 Penyimpanan Riwayat Pesanan Offline

Pengguna dapat melihat riwayat pesanan yang sebelumnya berhasil diperoleh dari server walaupun sedang offline.

Ketentuan:
- Pesanan yang telah dikonfirmasi server harus dibedakan dari checkout yang belum selesai.
- Informasi pesanan harus menampilkan status terakhir yang diketahui.
- Informasi lama harus memiliki penanda waktu pembaruan.
- Pesanan lokal yang belum memiliki nomor resmi server tidak boleh ditampilkan seolah-olah sudah menjadi pesanan berhasil.
- Ketika online kembali, riwayat diperbarui berdasarkan data server.

### 5.7 Penyimpanan Checkout Sementara

Fitur ini berfungsi melindungi informasi checkout yang telah diisi pengguna ketika koneksi terputus.

Perilaku:
- Pengguna tidak kehilangan data checkout akibat gangguan koneksi.
- Draft checkout dapat dibuka kembali setelah aplikasi dijalankan ulang.
- Draft memiliki status yang berbeda dari pesanan berhasil.
- Pengguna diberi tahu bahwa transaksi belum dikonfirmasi server.
- Ketika koneksi tersedia, pengguna dapat meninjau kembali informasi checkout.
- Sebelum transaksi benar-benar dikirim, harga, stok, alamat, ongkir, dan layanan pengiriman harus diperiksa kembali.
- Jika terjadi perubahan harga, stok, atau ongkir, pengguna wajib memperoleh informasi dan kesempatan untuk menyetujui perubahan tersebut.
- Pembayaran tidak boleh dijalankan secara otomatis ketika pengguna sedang offline.
- Draft yang dibatalkan pengguna tidak boleh dikirim sebagai transaksi.

**Status yang harus dibedakan:**
- Draft tersimpan.
- Menunggu koneksi.
- Menunggu pemeriksaan ulang.
- Menunggu konfirmasi pengguna.
- Berhasil dibuat menjadi pesanan.
- Gagal diproses.
- Dibatalkan.

### 5.8 Perlindungan Transaksi Ganda

Setiap tindakan pembuatan pesanan harus memiliki identitas transaksi yang unik.

Ketentuan:
- Satu tindakan pemesanan hanya menghasilkan satu pesanan resmi.
- Pengiriman ulang akibat timeout harus tetap dikenali sebagai tindakan pemesanan yang sama.
- Menekan tombol checkout berkali-kali tidak boleh membuat pesanan ganda.
- Jika server sudah mencatat pesanan tetapi respons gagal diterima aplikasi, pengiriman ulang tidak boleh menghasilkan pesanan baru.
- Perlindungan berlaku pada sisi aplikasi dan server.
- Identitas transaksi harus tetap sama selama proses pengiriman ulang dari tindakan pemesanan yang sama.
- Tindakan pemesanan baru dari pengguna harus memiliki identitas transaksi yang berbeda.

### 5.9 Sinkronisasi Data

Ketika koneksi kembali tersedia, aplikasi harus memperbarui data yang membutuhkan sinkronisasi.

Cakupan sinkronisasi:
- Katalog produk.
- Kategori.
- Informasi harga dan stok.
- Riwayat pesanan.
- Draft checkout yang menunggu pemeriksaan.
- Informasi transaksi yang statusnya belum diketahui.

Ketentuan:
- Pengguna dapat mengetahui proses sinkronisasi sedang berlangsung.
- Data yang berhasil diperbarui harus ditampilkan secara konsisten.
- Proses sinkronisasi tidak boleh berjalan ganda untuk pekerjaan yang sama.
- Gangguan sementara tidak boleh membuat data tertunda hilang.
- Jika koneksi kembali tersedia tetapi server tidak dapat dijangkau, status tetap dianggap belum tersinkronisasi.
- Pengguna tidak boleh diberi informasi bahwa transaksi berhasil sebelum ada kepastian dari server.

### 5.10 Penanganan Konflik Harga, Stok, dan Pesanan

Kondisi server menjadi sumber kebenaran untuk transaksi.

**A. Stok berubah**
- Jika produk habis sebelum pesanan dikonfirmasi, transaksi tidak boleh dilanjutkan menggunakan informasi stok lama.
- Pengguna mendapatkan penjelasan dan kesempatan mengubah pesanan.

**B. Harga berubah**
- Sistem menampilkan harga terbaru dari server.
- Pengguna diminta meninjau kembali total pembayaran.
- Persetujuan pengguna diperlukan jika nilai transaksi berubah.

**C. Ongkir berubah**
- Ongkir dihitung ulang berdasarkan alamat tujuan, berat produk, kurir, dan layanan yang dipilih.
- Penawaran ongkir lama tidak boleh dianggap tetap berlaku.
- Pengguna harus mengetahui perubahan biaya sebelum melanjutkan transaksi.

**D. Produk tidak tersedia**
- Produk yang sudah tidak tersedia harus ditandai dengan jelas.
- Pesanan tidak boleh diam-diam diubah menjadi pesanan dengan produk lain.

**E. Transaksi ditolak**
- Transaksi yang ditolak tidak boleh dihapus tanpa informasi.
- Pengguna harus mengetahui penyebab penolakan.
- Pengguna dapat memperbaiki pesanan dan melakukan pemesanan baru setelah persyaratan terpenuhi.

### 5.11 Pusat Informasi Status Sinkronisasi

Pengguna membutuhkan informasi yang mudah dipahami mengenai kondisi data dan transaksi.

Informasi yang ditampilkan:
- Data terbaru.
- Data berasal dari penyimpanan lokal.
- Draft checkout tersimpan.
- Menunggu koneksi.
- Menunggu konfirmasi.
- Sinkronisasi berlangsung.
- Sinkronisasi berhasil.
- Transaksi gagal.
- Perlu tindakan pengguna.

Status harus dibedakan secara visual dan tidak boleh menggunakan label yang membuat pengguna mengira transaksi tertunda sebagai transaksi berhasil.

## 6. Aturan Bisnis Utama

1. Server tetap menjadi sumber kebenaran untuk harga, stok, pesanan, pembayaran, dan ongkir.
2. Penyimpanan lokal digunakan untuk mempertahankan informasi dan pekerjaan sementara, bukan menggantikan validasi server.
3. Data katalog boleh ditampilkan secara offline dengan penanda kesegaran data.
4. Checkout offline tidak otomatis dianggap sebagai pesanan berhasil.
5. Pesanan resmi hanya terbentuk setelah server menerima dan mengonfirmasi transaksi.
6. Total transaksi harus berdasarkan perhitungan dan validasi server.
7. Tarif pengiriman eksternal harus diperoleh dan divalidasi kembali sebelum transaksi final.
8. Kegagalan mendapatkan ongkir tidak boleh menyebabkan sistem menggunakan tarif palsu atau tarif internal sebagai pengganti kurir eksternal.
9. Identitas transaksi harus konsisten selama pengiriman ulang.
10. Transaksi yang gagal tidak boleh hilang tanpa penjelasan.
11. Perubahan stok dan harga harus diberitahukan kepada pengguna.
12. Tidak boleh ada pembayaran otomatis dari draft checkout offline.
13. Data sensitif seperti kredensial pembayaran tidak boleh disimpan dalam penyimpanan offline.

## 7. Batasan Pengembangan

Pengembangan ini tidak mencakup:
- Pembuatan ulang project Flutter atau Laravel.
- Penggantian GetX dengan state management lain.
- Penggantian sistem autentikasi yang sudah berjalan.
- Pembuatan sistem multi-gudang.
- Penambahan penyedia pembayaran baru.
- Penggunaan data produk, harga, stok, atau ongkir palsu.
- Pengubahan alur kurir internal dan eksternal tanpa kebutuhan yang terverifikasi.
- Pengubahan alamat gudang utama.
- Penghapusan fitur lama yang sudah berjalan.
- Pembuatan dashboard atau peran pengguna baru yang tidak diperlukan.
- Pengubahan desain utama aplikasi secara menyeluruh.

## 8. Kebutuhan Pengalaman Pengguna

1. Status offline harus mudah dikenali tanpa membuat pengguna mengira aplikasi rusak.
2. Informasi data tersimpan tidak boleh disamakan dengan informasi data terbaru.
3. Tombol tindakan harus memberikan respons yang jelas.
4. Pengguna tidak boleh kehilangan formulir atau draft akibat gangguan jaringan.
5. Pesanan tertunda tidak boleh ditampilkan sebagai pesanan berhasil.
6. Pengguna harus diberi tahu apabila harga, stok, atau ongkir berubah.
7. Pengguna harus memiliki kesempatan meninjau transaksi sebelum konfirmasi final.
8. Pesan kesalahan menggunakan bahasa yang mudah dimengerti.
9. Tidak boleh ada proses sinkronisasi yang menghalangi penggunaan halaman yang tidak berkaitan.
10. Tampilan dan navigasi mengikuti identitas UI TaniMart yang sudah ada.

## 9. Kebutuhan Kualitas dan Keamanan

- Data pengguna harus tetap konsisten antara aplikasi dan server.
- Informasi autentikasi dan data sensitif harus terlindungi.
- Tidak boleh ada kredensial API yang terekspos di aplikasi mobile.
- Pengiriman transaksi harus aman terhadap pengulangan permintaan.
- Data lokal tidak boleh menjadi dasar tunggal untuk menyetujui transaksi.
- Kegagalan sinkronisasi harus dapat dikenali dan dipulihkan.
- Penyimpanan lokal harus tetap dapat dibaca setelah aplikasi ditutup dan dibuka kembali.
- Perubahan struktur penyimpanan tidak boleh menghilangkan data pengguna yang masih diperlukan.
- Aplikasi harus tetap stabil ketika permintaan jaringan datang terlambat atau berulang.
- Data dari pengguna yang berbeda tidak boleh saling tercampur.

## 10. Kriteria Penerimaan (Acceptance Criteria)

### A. Status dan komunikasi API
- Halaman menampilkan loading ketika mengambil data.
- Halaman membedakan kondisi berhasil, kosong, dan gagal.
- Kesalahan jaringan, timeout, validasi, konflik, dan server memberikan respons berbeda.
- Kesalahan formulir muncul pada bagian yang tepat.

### B. Offline-first
- Katalog yang pernah berhasil dimuat tetap dapat ditampilkan saat offline.
- Data lokal memiliki informasi waktu pembaruan.
- Data lama tidak dianggap sebagai harga dan stok yang dijamin masih berlaku.
- Riwayat pesanan yang tersimpan tetap dapat dilihat tanpa koneksi.
- Pengguna dapat membuka kembali draft checkout setelah aplikasi dijalankan ulang.

### C. Checkout dan transaksi
- Checkout offline tidak ditandai sebagai pesanan berhasil.
- Pengguna harus meninjau ulang informasi transaksi ketika koneksi kembali.
- Harga, stok, dan ongkir diperiksa kembali sebelum transaksi final.
- Pesanan yang berhasil dikonfirmasi server hanya tercatat satu kali.
- Timeout tidak menyebabkan pembuatan pesanan ganda.
- Transaksi yang ditolak menampilkan penyebabnya.

### D. Sinkronisasi
- Data yang tertunda tidak hilang ketika aplikasi ditutup.
- Koneksi yang kembali tersedia memicu upaya sinkronisasi.
- Kegagalan sementara tidak mengubah transaksi menjadi berhasil.
- Sinkronisasi tidak menjalankan pekerjaan yang sama secara bersamaan.
- Status transaksi selalu sesuai dengan konfirmasi server.

### E. Kompatibilitas
- Fitur lama tetap berfungsi.
- Login dan autentikasi tetap berjalan.
- Katalog, keranjang, alamat, checkout, kurir, ongkir, pembayaran, dan riwayat tidak mengalami regresi.
- Panel administrasi tetap dapat mengelola data seperti sebelumnya.

## 11. Skenario Pengujian Pengguna

1. Membuka katalog ketika internet tersedia.
2. Membuka katalog setelah internet dimatikan.
3. Melihat penanda data tersimpan.
4. Membuka kembali aplikasi setelah ditutup ketika offline.
5. Membuka riwayat pesanan tanpa internet.
6. Mengisi checkout lalu kehilangan koneksi.
7. Membuka kembali draft checkout.
8. Menyambungkan internet kembali dan meninjau ulang checkout.
9. Mengubah stok produk dari panel admin sebelum checkout dilanjutkan.
10. Mengubah harga produk sebelum checkout dilanjutkan.
11. Mengubah kondisi ongkir sebelum transaksi dikonfirmasi.
12. Mengirim transaksi dan mengalami timeout.
13. Mengulangi permintaan transaksi yang sama.
14. Memastikan satu tindakan pemesanan hanya menghasilkan satu pesanan resmi.
15. Mengalami konflik stok dan memastikan pesanan tidak hilang diam-diam.
16. Mengalami server error dan memastikan draft tetap tersimpan.
17. Menguji pergantian jaringan Wi-Fi ke data seluler.
18. Memastikan transaksi dan data pengguna tidak tercampur dengan akun lain.

## 12. Prioritas Pengembangan

**Prioritas P0 — Keamanan dan kebenaran transaksi**
- Status halaman dan penanganan kesalahan API.
- Validasi checkout.
- Perlindungan transaksi ganda.
- Validasi ulang harga, stok, dan ongkir.
- Status draft dan status pesanan yang jelas.

**Prioritas P1 — Pengalaman offline**
- Penyimpanan katalog.
- Informasi kesegaran data.
- Penyimpanan riwayat pesanan.
- Draft checkout offline.

**Prioritas P2 — Sinkronisasi**
- Sinkronisasi setelah koneksi kembali.
- Informasi status sinkronisasi.
- Penanganan konflik dan transaksi tertunda.
- Pemulihan proses yang gagal.

## 13. Ketentuan Anti-Regresi

- Semua fitur lama harus dipertahankan.
- Perubahan harus mengikuti struktur project yang sudah ada.
- Tidak boleh membuat alur checkout baru yang menggantikan alur lama tanpa kebutuhan yang jelas.
- Tidak boleh mengganti kontrak API secara sepihak.
- Perubahan kontrak backend harus tetap kompatibel dengan aplikasi mobile.
- Perubahan database harus mempertahankan data lama.
- Tidak boleh menghapus atau menimpa data pengguna ketika memperbarui penyimpanan lokal.
- Fitur yang sudah berjalan harus tetap dapat digunakan meskipun pengguna tidak mengaktifkan fitur offline.
- Seluruh perubahan harus dapat diuji secara terpisah dan bersama-sama.
- Tidak boleh menyatakan fitur selesai hanya berdasarkan keberhasilan kompilasi.

## 14. Definisi Selesai (Definition of Done)

Pengembangan dinyatakan selesai jika:

1. Seluruh fitur yang masuk ruang lingkup telah tersedia.
2. Kondisi online dan offline telah diuji.
3. Draft checkout dapat dipertahankan setelah aplikasi ditutup.
4. Tidak terjadi transaksi ganda dalam pengujian pengiriman ulang.
5. Perubahan harga, stok, dan ongkir ditangani dengan benar.
6. Status pesanan selalu sesuai dengan kondisi server.
7. Sinkronisasi dapat pulih setelah gangguan koneksi.
8. Data lama tidak hilang setelah perubahan penyimpanan.
9. Fitur lama tidak mengalami regresi.
10. Tidak terdapat error kritis yang belum diselesaikan.
11. Seluruh hasil pengujian terdokumentasi.

## 15. Hasil yang Diharapkan

Setelah pengembangan selesai, TaniMart diharapkan memiliki pengalaman e-commerce yang lebih andal, terutama dalam kondisi jaringan yang tidak stabil.

Pengguna dapat melihat informasi produk dan riwayat yang pernah dimuat, mempertahankan draft checkout, memahami status transaksi, dan melanjutkan proses ketika koneksi kembali tersedia.

Sistem tetap mengutamakan keakuratan data server untuk transaksi, sehingga penyimpanan offline tidak menimbulkan pesanan ganda, harga yang salah, atau pesanan yang dianggap berhasil padahal belum dikonfirmasi.

**Prinsip utama: Data pengguna tidak boleh hilang, transaksi tidak boleh tercatat ganda, dan tidak ada transaksi yang dinyatakan berhasil tanpa konfirmasi server.**