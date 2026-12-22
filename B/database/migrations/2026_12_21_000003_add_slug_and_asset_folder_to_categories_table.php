<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('categories') && ! Schema::hasColumn('categories', 'slug')) {
            Schema::table('categories', function (Blueprint $table) {
                $table->string('slug')->nullable()->after('nama_kategori');
            });

            DB::table('categories')
                ->whereNull('slug')
                ->orderBy('id')
                ->get()
                ->each(function (object $category): void {
                    DB::table('categories')
                        ->where('id', $category->id)
                        ->update(['slug' => Str::slug($category->nama_kategori)]);
                });
        }

        if (Schema::hasTable('categories') && ! Schema::hasColumn('categories', 'asset_folder')) {
            Schema::table('categories', function (Blueprint $table) {
                $table->string('asset_folder')->nullable()->after('gambar');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('categories') && Schema::hasColumn('categories', 'asset_folder')) {
            Schema::table('categories', function (Blueprint $table) {
                $table->dropColumn('asset_folder');
            });
        }

        if (Schema::hasTable('categories') && Schema::hasColumn('categories', 'slug')) {
            Schema::table('categories', function (Blueprint $table) {
                $table->dropColumn('slug');
            });
        }
    }
};
