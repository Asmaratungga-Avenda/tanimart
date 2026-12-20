<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('payment_transactions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained('orders')->cascadeOnDelete();
            $table->string('provider', 20)->default('midtrans');
            $table->string('midtrans_order_id', 64)->unique();
            $table->string('midtrans_transaction_id', 100)->nullable();
            $table->string('bank', 20);
            $table->string('payment_type', 20);
            $table->string('status', 20)->default('pending');
            $table->unsignedBigInteger('gross_amount');
            $table->string('va_number', 50)->nullable();
            $table->string('bill_key', 50)->nullable();
            $table->string('biller_code', 50)->nullable();
            $table->string('fraud_status', 30)->nullable();
            $table->dateTime('transaction_time')->nullable();
            $table->dateTime('expiry_time')->nullable();
            $table->dateTime('paid_at')->nullable();
            $table->unsignedInteger('attempt')->default(1);
            $table->string('failure_reason')->nullable();
            $table->json('raw_response')->nullable();
            $table->json('raw_notification')->nullable();
            $table->string('notification_hash', 64)->nullable();
            $table->unsignedInteger('notification_count')->default(0);
            $table->timestamps();

            $table->index(['order_id', 'status']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('payment_transactions');
    }
};
