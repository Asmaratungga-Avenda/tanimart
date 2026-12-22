<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('user_addresses', function (Blueprint $table) {
            // Komponen wilayah opsional agar alamat lama tetap valid.
            $table->string('village', 120)->nullable()->after('alamat');
            $table->string('district', 120)->nullable()->after('village');
            $table->string('city', 120)->nullable()->after('district');
            $table->string('province', 120)->nullable()->after('city');
            $table->string('postal_code', 12)->nullable()->after('province');
            // Cache tujuan RajaOngkir hasil pencocokan alamat.
            $table->unsignedBigInteger('destination_id')->nullable()->after('postal_code');
            $table->string('destination_label', 191)->nullable()->after('destination_id');
        });
    }

    public function down(): void
    {
        Schema::table('user_addresses', function (Blueprint $table) {
            $table->dropColumn([
                'village',
                'district',
                'city',
                'province',
                'postal_code',
                'destination_id',
                'destination_label',
            ]);
        });
    }
};
