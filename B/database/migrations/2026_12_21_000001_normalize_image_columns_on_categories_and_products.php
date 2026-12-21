<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('categories', 'gambar')) {
            Schema::table('categories', function (Blueprint $table) {
                $table->string('gambar')->nullable()->after('nama_kategori');
            });
        }

        if (Schema::hasColumn('products', 'image_path')) {
            Schema::table('products', function (Blueprint $table) {
                $table->dropColumn('image_path');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasColumn('categories', 'gambar')) {
            Schema::table('categories', function (Blueprint $table) {
                $table->dropColumn('gambar');
            });
        }

        if (! Schema::hasColumn('products', 'image_path')) {
            Schema::table('products', function (Blueprint $table) {
                $table->string('image_path')->nullable()->after('kategori');
            });
        }
    }
};
