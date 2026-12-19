<?php

require __DIR__ . '/vendor/autoload.php';

$app = require_once __DIR__ . '/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

use Illuminate\Support\Facades\DB;

$w = 400;
$h = 400;

$img = imagecreatetruecolor($w, $h);

$bg = imagecolorallocate($img, 255, 253, 231);
imagefilledrectangle($img, 0, 0, $w, $h, $bg);

$circleBg = imagecolorallocate($img, 255, 249, 196);
imagefilledellipse($img, 200, 200, 320, 320, $circleBg);

$fruit1 = imagecolorallocate($img, 255, 235, 59);
$fruit2 = imagecolorallocate($img, 251, 192, 45);
$detail = imagecolorallocate($img, 245, 158, 11);
$textColor = imagecolorallocate($img, 245, 127, 23);

$font = __DIR__ . '/storage/app/fonts/arial.ttf';
if (!file_exists($font)) { $font = null; }

imagefilledellipse($img, 200, 160, 200, 160, $fruit1);
imagefilledellipse($img, 150, 220, 180, 180, $fruit2);
imagefilledellipse($img, 250, 220, 180, 180, $fruit2);
imagefilledellipse($img, 200, 280, 140, 140, $detail);

if ($font) {
    imagettftext($img, 22, 0, 110, 370, $textColor, $font, 'Buah Segar');
} else {
    imagestring($img, 5, 130, 365, 'Buah Segar', $textColor);
}

$path = 'categories/buah-segar.png';
$result = imagepng($img, storage_path('app/public/' . $path));
imagedestroy($img);

if ($result === false) {
    echo "GAGAL menyimpan file PNG\n";
    exit(1);
}

echo "File PNG tersimpan: " . $path . "\n";

$category = DB::table('categories')->where('nama_kategori', 'Buah Segar')->first();
if (!$category) {
    echo "Kategori tidak ditemukan di database\n";
    exit(1);
}

DB::table('categories')->where('id', $category->id)->update(['gambar' => $path]);
echo "Database diupdate: id={$category->id} gambar={$path}\n";

$check = DB::table('categories')->where('id', $category->id)->first();
echo "Verifikasi: gambar={$check->gambar}\n";

echo "\nBERHASIL: Buah Segar sudah dikonversi ke PNG dan tersimpan di database.\n";
