<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Berat kirim perkiraan (gram) per satuan_jual. Hanya dipakai untuk
     * mengisi produk yang belum memiliki berat; nilai yang sudah ada
     * tidak ditimpa. Admin tetap dapat mengubahnya lewat panel Filament.
     *
     * @var array<string, int>
     */
    private array $weights = [
        'Bayam Hijau' => 250,
        'Kangkung' => 250,
        'Wortel' => 1000,
        'Tomat' => 1000,
        'Tomat Merah' => 1000,
        'Pisang Ambon' => 1000,
        'Jeruk Manis' => 1000,
        'Mangga Harum Manis' => 1000,
        'Kentang' => 1000,
        'Kentang Dieng' => 1000,
        'Singkong' => 1000,
        'Cabai Rawit' => 1000,
        'Cabai Rawit Merah' => 1000,
        'Bawang Merah' => 1000,
        'Bawang Putih' => 1000,
        'Beras' => 1000,
        'Beras Pandan Wangi' => 1000,
        'Jagung Pipil' => 1000,
        'Garam' => 1000,
        'Telur Ayam' => 1000,
        'Tepung Terigu' => 1000,
        'Bibit Cabai' => 1000,
        'Pupuk' => 1000,
        'Pupuk Kompos Organik' => 1000,
        'Minyak Sawit' => 950,
    ];

    public function up(): void
    {
        if (! Schema::hasTable('products') || ! Schema::hasColumn('products', 'berat_gram')) {
            return;
        }

        foreach ($this->weights as $nama => $gram) {
            DB::table('products')
                ->where('nama', $nama)
                ->where(function ($query) {
                    $query->whereNull('berat_gram')->orWhere('berat_gram', '<=', 0);
                })
                ->update(['berat_gram' => $gram]);
        }
    }

    public function down(): void
    {
        // Sengaja tidak mengosongkan berat karena data ini bersifat aditif
        // dan aman dipertahankan saat rollback.
    }
};
