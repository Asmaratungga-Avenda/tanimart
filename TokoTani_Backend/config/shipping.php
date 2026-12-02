<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Berat Default Produk
    |--------------------------------------------------------------------------
    |
    | Dipakai sebagai fallback ketika produk belum memiliki berat_gram. Berat
    | total dihitung di backend dari item pesanan, bukan dari nilai klien.
    |
    */

    'default_weight_gram' => (int) env('SHIPPING_DEFAULT_WEIGHT_GRAM', 1000),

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
