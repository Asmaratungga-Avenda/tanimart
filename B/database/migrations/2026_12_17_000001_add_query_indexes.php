<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $table->index(['customer_id', 'created_at'], 'orders_customer_created_index');
        });

        Schema::table('payment_transactions', function (Blueprint $table) {
            $table->index(['order_id', 'id'], 'payment_transactions_order_id_id_index');
        });

        Schema::table('products', function (Blueprint $table) {
            $table->index('kategori', 'products_kategori_index');
        });
    }

    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $table->dropIndex('orders_customer_created_index');
        });

        Schema::table('payment_transactions', function (Blueprint $table) {
            $table->dropIndex('payment_transactions_order_id_id_index');
        });

        Schema::table('products', function (Blueprint $table) {
            $table->dropIndex('products_kategori_index');
        });
    }
};
