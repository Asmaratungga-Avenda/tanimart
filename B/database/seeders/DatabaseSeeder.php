<?php

namespace Database\Seeders;

use App\Models\Product;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        if (! app()->isProduction()) {
            User::updateOrCreate(
                ['email' => 'admin@tokotani.test'],
                [
                    'name' => 'Admin TaniMart',
                    'password' => 'password',
                    'role' => 'admin',
                ],
            );

            User::updateOrCreate(
                ['email' => 'user@tokotani.test'],
                [
                    'name' => 'Pelanggan TaniMart',
                    'password' => 'password',
                    'role' => 'customer',
                ],
            );
        }

        $categories = [
            ['nama_kategori' => 'Sayuran Segar', 'gambar' => 'categories/sayuran_segar/sayuran_segar.png'],
            ['nama_kategori' => 'Buah Segar', 'gambar' => 'categories/buah_segar/buah_segar.png'],
            ['nama_kategori' => 'Umbi', 'gambar' => 'categories/umbi/umbi.png'],
            ['nama_kategori' => 'Bumbu Dapur', 'gambar' => 'categories/bumbu_dapur/bumbu_dapur.png'],
            ['nama_kategori' => 'Biji-Bijian', 'gambar' => 'categories/biji_bijian/biji_bijian.png'],
            ['nama_kategori' => 'Hasil Tani Lainnya', 'gambar' => 'categories/kebutuhan-kebun/kebutuhan-kebun.png'],
            ['nama_kategori' => 'Kebutuhan Kebun', 'gambar' => 'categories/kebutuhan-kebun/kebutuhan-kebun.png'],
            ['nama_kategori' => 'Kebutuhan Dapur', 'gambar' => 'categories/bumbu_dapur/bumbu_dapur.png'],
            ['nama_kategori' => 'Kebutuhan Tani', 'gambar' => 'categories/kebutuhan-kebun/kebutuhan-kebun.png'],
            ['nama_kategori' => 'buah-buahan', 'gambar' => 'categories/buah_segar/buah_segar.png'],
        ];

        DB::table('categories')->upsert(
            array_map(fn (array $category) => [
                ...$category,
                'created_at' => now(),
                'updated_at' => now(),
            ], $categories),
            ['nama_kategori'],
            ['gambar', 'updated_at'],
        );

        $categoryIds = DB::table('categories')
            ->whereIn('nama_kategori', array_column($categories, 'nama_kategori'))
            ->pluck('id', 'nama_kategori')
            ->mapWithKeys(fn ($id, $name) => [strtolower($name) => $id]);

        DB::table('banners')->upsert([
            [
                'id' => 1,
                'judul' => 'Belanja Hasil Pertanian',
                'gambar' => 'banners/NpEye2Lzn1xZUkFiGYZ3vomb3syYaMDu6g6SSFmq.png',
                'urutan' => 1,
                'aktif' => true,
                'created_at' => now(),
                'updated_at' => now(),
            ],
        ], ['id'], ['judul', 'gambar', 'urutan', 'aktif', 'updated_at']);

        DB::table('couriers')->upsert([
            ['id' => 1, 'nama' => 'Kurir Toko Area Dekat', 'tarif' => 10000, 'aktif' => true, 'created_at' => now(), 'updated_at' => now()],
            ['id' => 2, 'nama' => 'Kurir Toko Area Jauh', 'tarif' => 20000, 'aktif' => true, 'created_at' => now(), 'updated_at' => now()],
            ['id' => 3, 'nama' => 'Kurir Toko Area Sedang', 'tarif' => 15000, 'aktif' => true, 'created_at' => now(), 'updated_at' => now()],
        ], ['id'], ['nama', 'tarif', 'aktif', 'updated_at']);

        DB::table('payment_methods')->upsert([
            ['id' => 1, 'nama' => 'Transfer Bank', 'deskripsi' => 'Simulasi pembayaran melalui transfer bank.', 'aktif' => true, 'created_at' => now(), 'updated_at' => now()],
            ['id' => 2, 'nama' => 'Bayar di Tempat', 'deskripsi' => 'Simulasi pembayaran saat pesanan diterima.', 'aktif' => true, 'created_at' => now(), 'updated_at' => now()],
        ], ['id'], ['nama', 'deskripsi', 'aktif', 'updated_at']);

        $this->call(ExternalCouriersSeeder::class);

        // Berat gram adalah perkiraan berat kirim per satuan_jual (termasuk
        // kemasan ringan). Admin dapat menyesuaikannya lewat panel Filament.
        $products = [
            ['nama' => 'Bayam Hijau', 'harga' => 5000, 'kategori' => 'Sayuran Segar', 'stok' => 40, 'satuan_jual' => 'ikat', 'berat_gram' => 250, 'mudah_rusak' => true, 'deskripsi' => 'Bayam hijau segar, cocok untuk sayur bening.', 'gambar' => 'categories/sayuran_segar/produk/bayam-hijau.png'],
            ['nama' => 'Kangkung', 'harga' => 4000, 'kategori' => 'Sayuran Segar', 'stok' => 35, 'satuan_jual' => 'ikat', 'berat_gram' => 250, 'mudah_rusak' => true, 'deskripsi' => 'Kangkung segar untuk tumisan dan sayur berkuah.', 'gambar' => 'categories/sayuran_segar/produk/kangkung.png'],
            ['nama' => 'Wortel', 'harga' => 12000, 'kategori' => 'Sayuran Segar', 'stok' => 25, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Wortel segar dengan rasa manis alami.', 'gambar' => 'categories/sayuran_segar/produk/wortel.png'],
            ['nama' => 'Tomat Merah', 'harga' => 10000, 'kategori' => 'Sayuran Segar', 'stok' => 30, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => true, 'deskripsi' => 'Tomat merah matang untuk masakan dan sambal.', 'gambar' => 'categories/sayuran_segar/produk/tomat-merah.png'],
            ['nama' => 'Pisang Ambon', 'harga' => 18000, 'kategori' => 'Buah Segar', 'stok' => 20, 'satuan_jual' => 'sisir', 'berat_gram' => 1000, 'mudah_rusak' => true, 'deskripsi' => 'Pisang Ambon matang dengan rasa manis.', 'gambar' => 'categories/buah_segar/produk/pisang-ambon.png'],
            ['nama' => 'Jeruk Manis', 'harga' => 16000, 'kategori' => 'Buah Segar', 'stok' => 30, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => true, 'deskripsi' => 'Jeruk manis segar dan kaya vitamin C.', 'gambar' => 'categories/buah_segar/produk/jeruk-manis.png'],
            ['nama' => 'Mangga Harum Manis', 'harga' => 22000, 'kategori' => 'Buah Segar', 'stok' => 18, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => true, 'deskripsi' => 'Mangga harum manis dengan daging buah lembut.', 'gambar' => 'categories/buah_segar/produk/mangga-harum-manis.png'],
            ['nama' => 'Kentang Dieng', 'harga' => 17000, 'kategori' => 'Umbi', 'stok' => 28, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Kentang pilihan untuk aneka hidangan.', 'gambar' => 'categories/umbi/produk/kentang-dieng.png'],
            ['nama' => 'Kentang Kupas', 'harga' => 20000, 'kategori' => 'Umbi', 'stok' => 20, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => true, 'deskripsi' => 'Kentang segar yang sudah dikupas bersih, siap olah.', 'gambar' => 'categories/umbi/produk/kentang-kupas.png'],
            ['nama' => 'Singkong', 'harga' => 8000, 'kategori' => 'Umbi', 'stok' => 25, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Singkong segar untuk direbus atau diolah.', 'gambar' => 'categories/umbi/produk/singkong.png'],
            ['nama' => 'Cabai Rawit Merah', 'harga' => 45000, 'kategori' => 'Bumbu Dapur', 'stok' => 15, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => true, 'deskripsi' => 'Cabai rawit merah segar dengan rasa pedas.', 'gambar' => 'categories/bumbu_dapur/produk/cabai-rawit-merah.png'],
            ['nama' => 'Bawang Merah', 'harga' => 32000, 'kategori' => 'Bumbu Dapur', 'stok' => 22, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Bawang merah pilihan untuk bumbu masakan.', 'gambar' => 'categories/bumbu_dapur/produk/bawang-merah.png'],
            ['nama' => 'Bawang Putih', 'harga' => 30000, 'kategori' => 'Bumbu Dapur', 'stok' => 24, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Bawang putih kering untuk kebutuhan dapur.', 'gambar' => 'categories/bumbu_dapur/produk/bawang-putih.png'],
            ['nama' => 'Beras Pandan Wangi', 'harga' => 68000, 'kategori' => 'Biji-Bijian', 'stok' => 40, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Beras pandan wangi pulen dengan aroma harum.', 'gambar' => 'categories/biji_bijian/Produk/beras-pandan-wangi.png'],
            ['nama' => 'Beras Merah Pilihan', 'harga' => 72000, 'kategori' => 'Biji-Bijian', 'stok' => 25, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Beras merah organik kaya serat untuk hidup sehat.', 'gambar' => 'categories/biji_bijian/Produk/beras-merah-pilihan.png'],
            ['nama' => 'Biji Jagung', 'harga' => 15000, 'kategori' => 'Biji-Bijian', 'stok' => 35, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Biji jagung pilihan berkualitas untuk olahan maupun pakan.', 'gambar' => 'categories/biji_bijian/Produk/biji-jagung.png'],
            ['nama' => 'Jagung Pipil', 'harga' => 14000, 'kategori' => 'Biji-Bijian', 'stok' => 30, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Jagung pipil kering untuk bahan pangan dan pakan.', 'gambar' => 'categories/biji_bijian/Produk/jagung-pipil.png'],
            ['nama' => 'Kacang Hijau Asli', 'harga' => 26000, 'kategori' => 'Biji-Bijian', 'stok' => 28, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Kacang hijau asli berkualitas untuk bubur atau kecambah.', 'gambar' => 'categories/biji_bijian/Produk/kacang-hijau-asli.png'],
            ['nama' => 'Pupuk Kompos Organik', 'harga' => 15000, 'kategori' => 'Kebutuhan Kebun', 'stok' => 50, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Pupuk kompos organik untuk membantu menyuburkan tanah.', 'gambar' => 'categories/kebutuhan-kebun/produk/pupuk-kompos-organik.png'],
            ['nama' => 'Bibit Cabai', 'harga' => 12000, 'kategori' => 'Kebutuhan Kebun', 'stok' => 45, 'satuan_jual' => 'pack', 'berat_gram' => 100, 'mudah_rusak' => false, 'deskripsi' => 'Bibit cabai unggul siap tanam untuk kebun atau pekarangan.', 'gambar' => 'categories/kebutuhan-kebun/produk/bibit_cabai.png'],
            ['nama' => 'Tomat', 'harga' => 28000, 'kategori' => 'Sayuran Segar', 'stok' => 6, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/sayuran_segar/produk/tomat-merah.png'],
            ['nama' => 'Beras', 'harga' => 21000, 'kategori' => 'Biji-Bijian', 'stok' => 10, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/biji_bijian/Produk/beras-pandan-wangi.png'],
            ['nama' => 'Cabai Rawit', 'harga' => 10000, 'kategori' => 'Bumbu Dapur', 'stok' => 10, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/bumbu_dapur/produk/cabai-rawit-merah.png'],
            ['nama' => 'Garam', 'harga' => 10000, 'kategori' => 'Kebutuhan Dapur', 'stok' => 10, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/bumbu_dapur/bumbu_dapur.png'],
            ['nama' => 'Minyak Sawit', 'harga' => 32700, 'kategori' => 'Kebutuhan Dapur', 'stok' => 9, 'satuan_jual' => 'Liter', 'berat_gram' => 950, 'mudah_rusak' => false, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/bumbu_dapur/bumbu_dapur.png'],
            ['nama' => 'Telur Ayam', 'harga' => 32000, 'kategori' => 'Kebutuhan Dapur', 'stok' => 10, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => true, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/bumbu_dapur/bumbu_dapur.png'],
            ['nama' => 'Tepung Terigu', 'harga' => 15000, 'kategori' => 'Kebutuhan Dapur', 'stok' => 10, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/biji_bijian/biji_bijian.png'],
            ['nama' => 'Pupuk', 'harga' => 10000, 'kategori' => 'Kebutuhan Tani', 'stok' => 2, 'satuan_jual' => 'kg', 'berat_gram' => 1000, 'mudah_rusak' => false, 'tersedia' => false, 'deskripsi' => 'Produk segar dari petani', 'gambar' => 'categories/kebutuhan-kebun/produk/pupuk-kompos-organik.png'],
        ];

        foreach ($products as $product) {
            $attributes = [...$product, 'category_id' => $categoryIds[strtolower($product['kategori'])]];
            $record = Product::firstOrNew(['nama' => $product['nama']]);

            if ($record->exists) {
                unset($attributes['stok'], $attributes['tersedia']);
            }

            $record->fill($attributes)->save();

            DB::table('product_images')->updateOrInsert(
                ['product_id' => $record->id, 'sort_order' => 0],
                [
                    'gambar' => $record->gambar,
                    'is_thumbnail' => true,
                    'updated_at' => now(),
                    'created_at' => now(),
                ],
            );
        }
    }
}
