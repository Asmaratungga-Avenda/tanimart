<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            if (! Schema::hasColumn('orders', 'deleted_at')) {
                $table->softDeletes();
            }
            if (! Schema::hasColumn('orders', 'cancellation_reason')) {
                $table->text('cancellation_reason')->nullable();
            }
            if (! Schema::hasColumn('orders', 'cancellation_requested_at')) {
                $table->timestamp('cancellation_requested_at')->nullable();
            }
            if (! Schema::hasColumn('orders', 'cancellation_admin_approved_at')) {
                $table->timestamp('cancellation_admin_approved_at')->nullable();
            }
            if (! Schema::hasColumn('orders', 'cancellation_user_confirmed_at')) {
                $table->timestamp('cancellation_user_confirmed_at')->nullable();
            }
            if (! Schema::hasColumn('orders', 'cancellation_rejected_reason')) {
                $table->text('cancellation_rejected_reason')->nullable();
            }
            if (! Schema::hasColumn('orders', 'cancellation_rejected_by')) {
                $table->string('cancellation_rejected_by', 20)->nullable();
            }
            if (! Schema::hasColumn('orders', 'cancellation_history')) {
                $table->json('cancellation_history')->nullable();
            }
        });
    }

    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $columns = [
                'deleted_at',
                'cancellation_reason',
                'cancellation_requested_at',
                'cancellation_admin_approved_at',
                'cancellation_user_confirmed_at',
                'cancellation_rejected_reason',
                'cancellation_rejected_by',
                'cancellation_history',
            ];
            foreach ($columns as $column) {
                if (Schema::hasColumn('orders', $column)) {
                    $table->dropColumn($column);
                }
            }
        });
    }
};
