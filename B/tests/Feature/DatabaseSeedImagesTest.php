<?php

namespace Tests\Feature;

use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class DatabaseSeedImagesTest extends TestCase
{
    use RefreshDatabase;

    public function test_seeder_reuses_existing_category_ids_instead_of_assuming_fixed_ids(): void
    {
        DB::table('categories')->insert([
            ['id' => 1, 'nama_kategori' => 'Kategori Lama', 'gambar' => null, 'created_at' => now(), 'updated_at' => now()],
            ['id' => 8, 'nama_kategori' => 'Sayuran Segar', 'gambar' => null, 'created_at' => now(), 'updated_at' => now()],
        ]);

        $this->seed(DatabaseSeeder::class);

        $this->assertDatabaseHas('categories', [
            'id' => 1,
            'nama_kategori' => 'Kategori Lama',
        ]);
        $this->assertDatabaseHas('categories', [
            'id' => 8,
            'nama_kategori' => 'Sayuran Segar',
            'gambar' => 'categories/sayuran_segar/sayuran_segar.png',
        ]);
        $this->assertDatabaseHas('products', [
            'nama' => 'Bayam Hijau',
            'category_id' => 8,
        ]);
    }

    public function test_seeded_image_references_exist_in_the_public_storage_disk(): void
    {
        $this->seed(DatabaseSeeder::class);

        $images = [
            'categories' => [
                ['nama_kategori' => 'Sayuran Segar', 'gambar' => 'categories/sayuran_segar/sayuran_segar.png'],
                ['nama_kategori' => 'Buah Segar', 'gambar' => 'categories/buah_segar/buah_segar.png'],
                ['nama_kategori' => 'Umbi', 'gambar' => 'categories/umbi/umbi.png'],
                ['nama_kategori' => 'Bumbu Dapur', 'gambar' => 'categories/bumbu_dapur/bumbu_dapur.png'],
                ['nama_kategori' => 'Biji-Bijian', 'gambar' => 'categories/biji_bijian/biji_bijian.png'],
                ['nama_kategori' => 'Hasil Tani Lainnya', 'gambar' => 'categories/kebutuhan-kebun/kebutuhan-kebun.png'],
                ['nama_kategori' => 'Kebutuhan Kebun', 'gambar' => 'categories/kebutuhan-kebun/kebutuhan-kebun.png'],
            ],
            'products' => [
                ['nama' => 'Wortel', 'gambar' => 'categories/sayuran_segar/produk/wortel.png'],
                ['nama' => 'Cabai Rawit Merah', 'gambar' => 'categories/bumbu_dapur/produk/cabai-rawit-merah.png'],
            ],
            'banners' => [
                ['judul' => 'Belanja Hasil Pertanian', 'gambar' => 'banners/NpEye2Lzn1xZUkFiGYZ3vomb3syYaMDu6g6SSFmq.png'],
            ],
        ];

        foreach ($images as $table => $records) {
            foreach ($records as $record) {
                $this->assertDatabaseHas($table, $record);
                $this->assertTrue(
                    Storage::disk('public')->exists($record['gambar']),
                    "Missing seeded image: {$record['gambar']}",
                );
                $this->get('/storage/'.$record['gambar'])->assertOk();
            }
        }
    }
}
