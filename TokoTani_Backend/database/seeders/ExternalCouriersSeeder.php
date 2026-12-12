<?php

namespace Database\Seeders;

use App\Models\Courier;
use Illuminate\Database\Seeder;

class ExternalCouriersSeeder extends Seeder
{
    /**
     * Kurir eksternal memakai tarif RajaOngkir (kolom tarif diset 0).
     * Idempoten: aman dijalankan berulang tanpa menggandakan data.
     */
    public function run(): void
    {
        $couriers = [
            ['nama' => 'JNE', 'kode' => 'jne'],
            ['nama' => 'POS Indonesia', 'kode' => 'pos'],
            ['nama' => 'TIKI', 'kode' => 'tiki'],
            ['nama' => 'SiCepat Express', 'kode' => 'sicepat'],
            ['nama' => 'J&T Express', 'kode' => 'jnt'],
        ];

        foreach ($couriers as $courier) {
            Courier::updateOrCreate(
                ['kode' => $courier['kode']],
                [
                    'nama' => $courier['nama'],
                    'tipe' => Courier::TIPE_EXTERNAL,
                    'tarif' => 0,
                    'aktif' => true,
                ]
            );
        }
    }
}
