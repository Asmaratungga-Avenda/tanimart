<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            if (! Schema::hasColumn('orders', 'cancellation_reason_code')) {
                $table->string('cancellation_reason_code', 40)->nullable()->after('status');
            }
            if (! Schema::hasColumn('orders', 'cancellation_reason_other')) {
                $table->text('cancellation_reason_other')->nullable()->after('cancellation_reason_code');
            }
            if (! Schema::hasColumn('orders', 'cancellation_previous_status')) {
                $table->string('cancellation_previous_status', 40)->nullable()->after('cancellation_reason_other');
            }
            if (! Schema::hasColumn('orders', 'stock_restored_at')) {
                $table->timestamp('stock_restored_at')->nullable()->after('cancellation_user_confirmed_at');
            }
            if (! Schema::hasColumn('orders', 'cancellation_refund_status')) {
                $table->string('cancellation_refund_status', 30)->nullable()->after('cancellation_rejected_by');
            }
            if (! Schema::hasColumn('orders', 'cancellation_refunded_at')) {
                $table->timestamp('cancellation_refunded_at')->nullable()->after('cancellation_refund_status');
            }
            if (! Schema::hasColumn('orders', 'packed_at')) {
                $table->timestamp('packed_at')->nullable()->after('dikirim_at');
            }
            if (! Schema::hasColumn('orders', 'tracking_number')) {
                $table->string('tracking_number', 100)->nullable()->after('packed_at');
            }
            if (! Schema::hasColumn('orders', 'shipping_note')) {
                $table->text('shipping_note')->nullable()->after('tracking_number');
            }
        });

        Schema::table('payment_transactions', function (Blueprint $table) {
            if (! Schema::hasColumn('payment_transactions', 'refund_status')) {
                $table->string('refund_status', 30)->nullable()->after('status');
            }
            if (! Schema::hasColumn('payment_transactions', 'refund_amount')) {
                $table->unsignedBigInteger('refund_amount')->nullable()->after('refund_status');
            }
            if (! Schema::hasColumn('payment_transactions', 'refund_reason')) {
                $table->string('refund_reason')->nullable()->after('refund_amount');
            }
            if (! Schema::hasColumn('payment_transactions', 'refunded_at')) {
                $table->dateTime('refunded_at')->nullable()->after('refund_reason');
            }
            if (! Schema::hasColumn('payment_transactions', 'refund_response')) {
                $table->json('refund_response')->nullable()->after('refunded_at');
            }
        });

        if (! Schema::hasTable('order_status_histories')) {
            Schema::create('order_status_histories', function (Blueprint $table) {
                $table->id();
                $table->foreignId('order_id')->constrained('orders')->cascadeOnDelete();
                $table->string('status', 40);
                $table->string('step', 40);
                $table->string('title', 120);
                $table->text('description')->nullable();
                $table->text('note')->nullable();
                $table->string('tracking_number', 100)->nullable();
                $table->string('source', 20)->default('system');
                $table->timestamp('occurred_at');
                $table->timestamps();

                $table->index(['order_id', 'occurred_at'], 'order_status_histories_order_time_index');
            });
        }

        if (! Schema::hasTable('app_notifications')) {
            Schema::create('app_notifications', function (Blueprint $table) {
                $table->id();
                $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
                $table->string('title');
                $table->text('message');
                $table->string('type', 20)->default('order');
                $table->unsignedBigInteger('reference_id')->nullable();
                $table->boolean('is_read')->default(false);
                $table->timestamps();

                $table->index(['user_id', 'is_read'], 'app_notifications_user_read_index');
                $table->index(['user_id', 'created_at'], 'app_notifications_user_time_index');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('app_notifications');
        Schema::dropIfExists('order_status_histories');

        Schema::table('payment_transactions', function (Blueprint $table) {
            $columns = array_values(array_filter([
                Schema::hasColumn('payment_transactions', 'refund_status') ? 'refund_status' : null,
                Schema::hasColumn('payment_transactions', 'refund_amount') ? 'refund_amount' : null,
                Schema::hasColumn('payment_transactions', 'refund_reason') ? 'refund_reason' : null,
                Schema::hasColumn('payment_transactions', 'refunded_at') ? 'refunded_at' : null,
                Schema::hasColumn('payment_transactions', 'refund_response') ? 'refund_response' : null,
            ]));
            if ($columns !== []) {
                $table->dropColumn($columns);
            }
        });

        Schema::table('orders', function (Blueprint $table) {
            $columns = array_values(array_filter([
                Schema::hasColumn('orders', 'cancellation_reason_code') ? 'cancellation_reason_code' : null,
                Schema::hasColumn('orders', 'cancellation_reason_other') ? 'cancellation_reason_other' : null,
                Schema::hasColumn('orders', 'cancellation_previous_status') ? 'cancellation_previous_status' : null,
                Schema::hasColumn('orders', 'stock_restored_at') ? 'stock_restored_at' : null,
                Schema::hasColumn('orders', 'cancellation_refund_status') ? 'cancellation_refund_status' : null,
                Schema::hasColumn('orders', 'cancellation_refunded_at') ? 'cancellation_refunded_at' : null,
                Schema::hasColumn('orders', 'packed_at') ? 'packed_at' : null,
                Schema::hasColumn('orders', 'tracking_number') ? 'tracking_number' : null,
                Schema::hasColumn('orders', 'shipping_note') ? 'shipping_note' : null,
            ]));
            if ($columns !== []) {
                $table->dropColumn($columns);
            }
        });
    }
};
