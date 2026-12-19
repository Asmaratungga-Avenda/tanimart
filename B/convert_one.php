<?php

require __DIR__ . '/vendor/autoload.php';

$app = require_once __DIR__ . '/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

// Ukuran canvas
$w = 400;
$h = 400;

$img = imagecreatetruecolor($w, $h);

// Warna background
$bg = imagecolorallocate($img, 241, 248, 233); // #F1F8E9
imagefilledrectangle($img, 0, 0, $w, $h, $bg);

// Lingkaran besar hijau muda
$circleBg = imagecolorallocate($img, 232, 245, 233); // #E8F5E9
imagefilledellipse($img, 200, 200, 320, 320, $circleBg);

// Daun sayur (gradient simulasi dengan warna hijau)
$leaf1 = imagecolorallocate($img, 76, 175, 80);    // #4CAF50
$leaf2 = imagecolorallocate($img, 46, 125, 50);    // #2E7D32
$leaf3 = imagecolorallocate($img, 27, 94, 32);     // #1B5E20
$detail = imagecolorallocate($img, 139, 195, 74);  // #8BC34A
$textColor = imagecolorallocate($img, 46, 125, 50); // #2E7D32

// Bentuk daun (elips berputar simulasi)
imagefilledellipse($img, 200, 160, 200, 160, $leaf1);
imagefilledellipse($img, 150, 220, 180, 180, $leaf2);
imagefilledellipse($img, 250, 220, 180, 180, $leaf2);
imagefilledellipse($img, 200, 280, 140, 140, $detail);

// Teks
$font = __DIR__ . '/storage/app/fonts/arial.ttf';
if (!file_exists($font)) {
    $font = null;
}

if ($font) {
    imagettftext($img, 22, 0, 110, 370, $textColor, $font, 'Sayuran Segar');
} else {
    imagestring($img, 5, 130, 365, 'Sayuran Segar', $textColor);
}

// Simpan ke storage public
$path = 'categories/sayuran-segar.png';
$result = imagepng($img, storage_path('app/public/' . $path));
imagedestroy($img);

if ($result === false) {
    echo "GAGAL menyimpan file PNG\n";
    exit(1);
}

echo "File PNG tersimpan: " . $path . "\n";

// Update database
$category = DB::table('categories')->where('nama_kategori', 'Sayuran Segar')->first();
if (!$category) {
    echo "Kategori tidak ditemukan di database\n";
    exit(1);
}

DB::table('categories')->where('id', $category->id)->update(['gambar' => $path]);
echo "Database diupdate: id={$category->id} gambar={$path}\n";

// Verifikasi
$check = DB::table('categories')->where('id', $category->id)->first();
echo "Verifikasi: gambar={$check->gambar}\n";

echo "\nBERHASIL: Sayuran Segar sudah dikonversi ke PNG dan tersimpan di database.\n";
