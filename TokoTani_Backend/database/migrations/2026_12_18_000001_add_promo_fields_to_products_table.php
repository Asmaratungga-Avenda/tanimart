<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('products')) {
            return;
        }

        Schema::table('products', function (Blueprint $table) {
            if (! Schema::hasColumn('products', 'harga_diskon')) {
                $table->unsignedInteger('harga_diskon')->nullable()->after('harga');
            }
            if (! Schema::hasColumn('products', 'promo_mulai')) {
                $table->dateTime('promo_mulai')->nullable()->after('harga_diskon');
            }
            if (! Schema::hasColumn('products', 'promo_selesai')) {
                $table->dateTime('promo_selesai')->nullable()->after('promo_mulai');
            }
        });
    }

    public function down(): void
    {
        if (! Schema::hasTable('products')) {
            return;
        }

        Schema::table('products', function (Blueprint $table) {
            $cols = [];
            foreach (['harga_diskon', 'promo_mulai', 'promo_selesai'] as $col) {
                if (Schema::hasColumn('products', $col)) {
                    $cols[] = $col;
                }
            }
            if (! empty($cols)) {
                $table->dropColumn($cols);
            }
        });
    }
};
