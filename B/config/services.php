<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'google' => [
        'client_id' => env('GOOGLE_CLIENT_ID'),
        'client_secret' => env('GOOGLE_CLIENT_SECRET'),
    ],

    /*
    |--------------------------------------------------------------------------
    | RajaOngkir (Komerce)
    |--------------------------------------------------------------------------
    |
    | Kredensial hanya disimpan di backend. Aplikasi Flutter memanggil endpoint
    | Laravel, bukan RajaOngkir secara langsung.
    |
    */

    'rajaongkir' => [
        'enabled' => (bool) env('RAJAONGKIR_ENABLED', false),
        'key' => env('RAJAONGKIR_API_KEY'),
        'base_url' => rtrim((string) env('RAJAONGKIR_BASE_URL', 'https://rajaongkir.komerce.id/api/v1'), '/'),
        'origin_id' => env('RAJAONGKIR_ORIGIN_ID'),
        'timeout' => (int) env('RAJAONGKIR_TIMEOUT', 15),
        'cache_ttl' => (int) env('RAJAONGKIR_CACHE_TTL', 600),
    ],

    /*
    |--------------------------------------------------------------------------
    | Midtrans
    |--------------------------------------------------------------------------
    |
    | Server Key hanya boleh berada di backend. Flutter
    | tidak pernah menerima kredensial ini; aplikasi hanya menerima nomor VA,
    | Bill Key, Biller Code, nominal, status, dan batas pembayaran.
    |
    */

    'midtrans' => [
        'is_production' => (bool) env('MIDTRANS_IS_PRODUCTION', false),
        'merchant_id' => env('MIDTRANS_MERCHANT_ID'),
        'server_key' => env('MIDTRANS_SERVER_KEY'),
        'base_url' => rtrim((string) env('MIDTRANS_BASE_URL', 'https://api.sandbox.midtrans.com'), '/'),
        'enabled_banks' => array_values(array_filter(array_map(
            'trim',
            explode(',', (string) env('MIDTRANS_ENABLED_BANKS', 'bca,bni,bri,mandiri,permata,qris,gopay,shopeepay'))
        ))),
        'expiry_hours' => (int) env('MIDTRANS_EXPIRY_HOURS', 24),
        'timeout' => (int) env('MIDTRANS_TIMEOUT', 20),
    ],

];
