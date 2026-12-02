<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('couriers', 'kode')) {
            Schema::table('couriers', function (Blueprint $table) {
                $table->string('kode', 20)->nullable()->after('nama');
            });
        }

        if (! Schema::hasColumn('products', 'berat_gram')) {
            Schema::table('products', function (Blueprint $table) {
                $table->unsignedInteger('berat_gram')->nullable()->after('satuan_jual');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasColumn('couriers', 'kode')) {
            Schema::table('couriers', function (Blueprint $table) {
                $table->dropColumn('kode');
            });
        }

        if (Schema::hasColumn('products', 'berat_gram')) {
            Schema::table('products', function (Blueprint $table) {
                $table->dropColumn('berat_gram');
            });
        }
    }
};
