<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Berat Default Produk
    |--------------------------------------------------------------------------
    |
    | Nilai ini tidak lagi dipakai sebagai fallback. Produk tanpa berat_gram
    | akan ditolak saat perhitungan ongkir agar tarif tidak salah. Berat total
    | dihitung di backend dari item pesanan, bukan dari nilai klien.
    |
    */

    'default_weight_gram' => (int) env('SHIPPING_DEFAULT_WEIGHT_GRAM', 1000),

    /*
    |--------------------------------------------------------------------------
    | Lokasi Asal Pengiriman (Satu Gudang)
    |--------------------------------------------------------------------------
    |
    | TaniMart hanya memiliki satu gudang utama, sehingga seluruh perhitungan
    | ongkir memakai satu lokasi asal. Blok ini adalah sumber tunggal data
    | alamat gudang. Destination ID RajaOngkir tidak disimpan di sini untuk
    | menghindari duplikasi; nilainya dikelola pada services.rajaongkir.origin_id
    | (environment variable RAJAONGKIR_ORIGIN_ID).
    |
    | Jangan mengaktifkan ongkir produksi sebelum destination ID diverifikasi
    | cocok dengan alamat gudang di bawah ini.
    |
    */

    'origin' => [
        'label' => 'Gudang TaniMart',
        'address' => 'Gg. 14 Jl. I.R. Rais No.459, Tanjungrejo, Kec. Sukun, Kota Malang, Jawa Timur 65147',
        'latitude' => -7.986825949247221,
        'longitude' => 112.6195899003077,
        'subdistrict' => 'Tanjungrejo',
        'district' => 'Sukun',
        'city' => 'Kota Malang',
        'province' => 'Jawa Timur',
        'postal_code' => '65147',
    ],

    /*
    |--------------------------------------------------------------------------
    | Kode Kurir RajaOngkir yang Didukung
    |--------------------------------------------------------------------------
    */

    'supported_couriers' => [
        'jne',
        'pos',
        'tiki',
        'sicepat',
        'jnt',
        'ninja',
        'ide',
        'sap',
        'lion',
        'anteraja',
        'ncs',
        'rex',
        'rpx',
        'sentral',
        'star',
        'wahana',
        'dse',
    ],
];
