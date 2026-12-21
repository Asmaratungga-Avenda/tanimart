<?php

namespace Tests\Feature;

use App\Models\Order;
use App\Models\PaymentTransaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Support\CheckoutFixtures;
use Tests\TestCase;

class SecurityAndIdempotencyTest extends TestCase
{
    use CheckoutFixtures;
    use RefreshDatabase;

    public function test_same_idempotency_key_with_different_payload_returns_conflict(): void
    {
        $customer = $this->createPelanggan();
        $product = $this->createProduct(['stok' => 10]);
        $courier = $this->createCourier();
        $method = $this->createPaymentMethod();
        $this->authenticateAs($customer);

        $this->postJson(
            '/api/checkout',
            $this->checkoutPayload($product, $courier, $method, quantity: 1),
            ['X-Kunci-Idempoten' => 'same-key-different-payload']
        )->assertCreated();

        $this->postJson(
            '/api/checkout',
            $this->checkoutPayload($product, $courier, $method, quantity: 2),
            ['X-Kunci-Idempoten' => 'same-key-different-payload']
        )
            ->assertStatus(409)
            ->assertJsonPath('status', 'gagal');

        $this->assertDatabaseCount('orders', 1);
        $this->assertDatabaseHas('products', [
            'id' => $product->id,
            'stok' => 9,
        ]);
    }

    public function test_idempotency_key_cannot_be_reused_by_another_account(): void
    {
        $product = $this->createProduct(['stok' => 10]);
        $courier = $this->createCourier();
        $method = $this->createPaymentMethod();
        $payload = $this->checkoutPayload($product, $courier, $method, quantity: 2);

        $owner = $this->createPelanggan();
        $this->authenticateAs($owner);
        $this->postJson('/api/checkout', $payload, ['X-Kunci-Idempoten' => 'shared-key'])
            ->assertCreated();

        $other = $this->createPelanggan();
        $this->authenticateAs($other);
        $this->postJson('/api/checkout', $payload, ['X-Kunci-Idempoten' => 'shared-key'])
            ->assertStatus(409)
            ->assertJsonPath('status', 'gagal');

        $this->assertDatabaseCount('orders', 1);
        $this->assertDatabaseHas('orders', ['customer_id' => $owner->id]);
        $this->assertDatabaseHas('products', [
            'id' => $product->id,
            'stok' => 8,
        ]);
    }

    public function test_checkout_removes_only_purchased_products_from_cart(): void
    {
        $customer = $this->createPelanggan();
        $purchased = $this->createProduct(['stok' => 10]);
        $untouched = $this->createProduct(['stok' => 10]);
        $courier = $this->createCourier();
        $method = $this->createPaymentMethod();
        $this->authenticateAs($customer);

        $this->addToCart($customer->id, $purchased->id, 2);
        $this->addToCart($customer->id, $untouched->id, 3);

        $payload = $this->checkoutPayload($purchased, $courier, $method, quantity: 2);
        $payload['items'] = [
            ['product_id' => $purchased->id, 'quantity' => 2],
        ];

        $this->postJson('/api/checkout', $payload, ['X-Kunci-Idempoten' => 'partial-cart'])
            ->assertCreated();

        $this->assertDatabaseMissing('carts', [
            'customer_id' => $customer->id,
            'product_id' => $purchased->id,
        ]);
        $this->assertDatabaseHas('carts', [
            'customer_id' => $customer->id,
            'product_id' => $untouched->id,
            'quantity' => 3,
        ]);
        $this->assertDatabaseHas('products', ['id' => $purchased->id, 'stok' => 8]);
        $this->assertDatabaseHas('products', ['id' => $untouched->id, 'stok' => 10]);
        $this->assertDatabaseCount('order_items', 1);
    }

    public function test_cancellation_flow_restores_stock_once_and_records_previous_status(): void
    {
        $customer = $this->createPelanggan();
        $product = $this->createProduct(['stok' => 10]);
        $courier = $this->createCourier();
        $method = $this->createPaymentMethod();
        $this->authenticateAs($customer);

        $this->postJson(
            '/api/checkout',
            $this->checkoutPayload($product, $courier, $method, quantity: 2),
            ['X-Kunci-Idempoten' => 'cancel-flow-1']
        )->assertCreated();

        $order = Order::firstOrFail();
        $this->assertSame(8, $product->fresh()->stok);

        $this->postJson("/api/pesanan/{$order->id}/ajukan-batal", [
            'reason_code' => 'salah_pilih_produk',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', 'cancellation_requested');

        $other = $this->createPelanggan();
        $this->authenticateAs($other);
        $this->postJson("/api/pesanan/{$order->id}/ajukan-batal", [
            'reason_code' => 'tidak_jadi_beli',
        ])->assertForbidden();

        $admin = User::factory()->create(['role' => 'admin']);
        $this->authenticateAs($admin);
        $this->postJson("/api/pesanan/{$order->id}/setujui-batal")->assertOk();

        $this->authenticateAs($customer);
        $this->postJson("/api/pesanan/{$order->id}/konfirmasi-batal")
            ->assertOk()
            ->assertJsonPath('data.status', 'dibatalkan');

        // Stok kembali tepat satu kali (10), bukan 12 akibat increment ganda.
        $this->assertSame(10, $product->fresh()->stok);

        // Pesanan kedua: tolak pembatalan memulihkan status sebelumnya.
        $this->postJson(
            '/api/checkout',
            $this->checkoutPayload($product, $courier, $method, quantity: 2),
            ['X-Kunci-Idempoten' => 'cancel-flow-2']
        )->assertCreated();

        $second = Order::latest('id')->firstOrFail();
        $second->update(['status' => 'diproses']);
        $this->assertSame(8, $product->fresh()->stok);

        $this->postJson("/api/pesanan/{$second->id}/ajukan-batal", [
            'reason_code' => 'pesanan_lama',
        ])->assertOk();
        $this->assertSame('cancellation_requested', $second->fresh()->status);

        $admin = User::factory()->create(['role' => 'admin']);
        $this->authenticateAs($admin);
        $this->postJson("/api/pesanan/{$second->id}/tolak-batal", [
            'reason' => 'Pesanan sudah diproses',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', 'diproses');

        $this->assertSame(8, $product->fresh()->stok);
    }

    public function test_another_customer_cannot_view_order_detail(): void
    {
        $product = $this->createProduct();
        $courier = $this->createCourier();
        $method = $this->createPaymentMethod();

        $owner = $this->createPelanggan();
        $this->authenticateAs($owner);
        $this->postJson(
            '/api/checkout',
            $this->checkoutPayload($product, $courier, $method),
            ['X-Kunci-Idempoten' => 'order-owner-check']
        )->assertCreated();
        $order = Order::firstOrFail();

        $other = $this->createPelanggan();
        $this->authenticateAs($other);
        $this->getJson("/api/pesanan/{$order->id}")->assertNotFound();
        $this->getJson("/api/checkout/{$order->id}")->assertNotFound();
    }

    public function test_order_and_payment_responses_hide_internal_transaction_fields(): void
    {
        $customer = $this->createPelanggan();
        $product = $this->createProduct();
        $courier = $this->createCourier();
        $method = $this->createPaymentMethod();
        $this->authenticateAs($customer);

        $this->postJson(
            '/api/checkout',
            $this->checkoutPayload($product, $courier, $method),
            ['X-Kunci-Idempoten' => 'internal-fields-check']
        )
            ->assertCreated()
            ->assertJsonMissingPath('data.idempotency_key')
            ->assertJsonMissingPath('data.idempotency_request_hash');

        $order = Order::firstOrFail();
        PaymentTransaction::create([
            'order_id' => $order->id,
            'provider' => 'midtrans',
            'midtrans_order_id' => 'TM-INTERNAL-FIELDS',
            'midtrans_transaction_id' => 'tx-internal',
            'bank' => 'bca',
            'payment_type' => 'bank_transfer',
            'status' => PaymentTransaction::STATUS_PENDING,
            'gross_amount' => $order->total_harga,
            'va_number' => '1234567890',
            'transaction_time' => now(),
            'expiry_time' => now()->addDay(),
            'attempt' => 2,
            'failure_reason' => 'internal provider failure',
            'notification_count' => 3,
            'fraud_status' => 'accept',
        ]);

        $this->getJson('/api/pesanan')
            ->assertOk()
            ->assertJsonMissingPath('data.0.idempotency_key')
            ->assertJsonMissingPath('data.0.idempotency_request_hash')
            ->assertJsonMissingPath('data.0.latest_payment.attempt')
            ->assertJsonMissingPath('data.0.latest_payment.failure_reason')
            ->assertJsonMissingPath('data.0.latest_payment.notification_count')
            ->assertJsonMissingPath('data.0.latest_payment.fraud_status');

        $this->getJson("/api/checkout/{$order->id}")
            ->assertOk()
            ->assertJsonMissingPath('data.idempotency_key')
            ->assertJsonMissingPath('data.idempotency_request_hash')
            ->assertJsonMissingPath('data.latest_payment.attempt')
            ->assertJsonMissingPath('data.latest_payment.failure_reason')
            ->assertJsonMissingPath('data.latest_payment.notification_count')
            ->assertJsonMissingPath('data.latest_payment.fraud_status')
            ->assertJsonMissingPath('data.payments.0.attempt')
            ->assertJsonMissingPath('data.payments.0.failure_reason')
            ->assertJsonMissingPath('data.payments.0.notification_count')
            ->assertJsonMissingPath('data.payments.0.fraud_status');

        $this->getJson("/api/pesanan/{$order->id}/pembayaran")
            ->assertOk()
            ->assertJsonMissingPath('data.payment.attempt')
            ->assertJsonMissingPath('data.payment.failure_reason')
            ->assertJsonMissingPath('data.payment.notification_count')
            ->assertJsonMissingPath('data.payment.fraud_status')
            ->assertJsonMissingPath('data.payment.raw_response')
            ->assertJsonMissingPath('data.payment.raw_notification')
            ->assertJsonMissingPath('data.payment.notification_hash');
    }
}
