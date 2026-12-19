<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('couriers', 'tipe')) {
            Schema::table('couriers', function (Blueprint $table) {
                $table->string('tipe', 20)->default('internal')->after('kode');
            });
        }

        // Kurir yang sudah memiliki kode provider dianggap eksternal.
        DB::table('couriers')->whereNotNull('kode')->update(['tipe' => 'external']);
        DB::table('couriers')->whereNull('tipe')->update(['tipe' => 'internal']);

        if (! $this->hasKodeIndex()) {
            Schema::table('couriers', function (Blueprint $table) {
                $table->unique('kode');
            });
        }
    }

    public function down(): void
    {
        if ($this->hasKodeIndex()) {
            Schema::table('couriers', function (Blueprint $table) {
                $table->dropUnique(['kode']);
            });
        }

        if (Schema::hasColumn('couriers', 'tipe')) {
            Schema::table('couriers', function (Blueprint $table) {
                $table->dropColumn('tipe');
            });
        }
    }

    private function hasKodeIndex(): bool
    {
        return collect(Schema::getIndexes('couriers'))->contains(
            fn (array $index) => in_array('kode', $index['columns'], true)
        );
    }
};
