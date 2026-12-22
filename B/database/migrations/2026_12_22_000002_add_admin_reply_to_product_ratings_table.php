<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('product_ratings')) {
            return;
        }

        $missing = [];
        foreach (['balasan_admin', 'dibalas_at', 'dibalas_oleh'] as $column) {
            if (! Schema::hasColumn('product_ratings', $column)) {
                $missing[] = $column;
            }
        }

        if ($missing === []) {
            return;
        }

        Schema::table('product_ratings', function (Blueprint $table) use ($missing): void {
            if (in_array('balasan_admin', $missing, true)) {
                $table->text('balasan_admin')->nullable()->after('ulasan');
            }
            if (in_array('dibalas_at', $missing, true)) {
                $table->timestamp('dibalas_at')->nullable()->after('balasan_admin');
            }
            if (in_array('dibalas_oleh', $missing, true)) {
                $table->unsignedBigInteger('dibalas_oleh')->nullable()->index()->after('dibalas_at');
            }
        });
    }

    public function down(): void
    {
        if (! Schema::hasTable('product_ratings')) {
            return;
        }

        $existing = array_values(array_filter(
            ['balasan_admin', 'dibalas_at', 'dibalas_oleh'],
            fn (string $column): bool => Schema::hasColumn('product_ratings', $column),
        ));

        if ($existing !== []) {
            Schema::table('product_ratings', function (Blueprint $table) use ($existing): void {
                if (in_array('dibalas_oleh', $existing, true)) {
                    $table->dropIndex(['dibalas_oleh']);
                }
                $table->dropColumn($existing);
            });
        }
    }
};
