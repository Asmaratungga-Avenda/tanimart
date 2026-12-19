<?php

namespace Tests\Feature;

use App\Models\Order;
use App\Models\OrderItem;
use App\Models\PaymentTransaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request as ClientRequest;
use Illuminate\Support\Facades\Http;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Support\CheckoutFixtures;
use Tests\TestCase;

class MidtransPaymentTest extends TestCase
{
    use CheckoutFixtures;
    use RefreshDatabase;

    private User $customer;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.midtrans.is_production' => false,
            'services.midtrans.merchant_id' => 'merchant-test',
            'services.midtrans.server_key' => 'server-key-test',
            'services.midtrans.base_url' => 'https://api.sandbox.midtrans.com',
            'services.midtrans.enabled_banks' => ['bca', 'bni', 'bri', 'mandiri', 'permata', 'qris', 'gopay', 'shopeepay'],
            'services.midtrans.expiry_hours' => 24,
            'services.midtrans.timeout' => 5,
        ]);

        $this->customer = $this->createPelanggan();
        $this->authenticateAs($this->customer);
    }

    public function test_bank_list_contains_eight_supported_methods(): void
    {
        $response = $this->getJson('/api/pembayaran/banks');

        $response->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonCount(8, 'data.banks')
            ->assertJsonPath('data.banks.0.code', 'bca')
            ->assertJsonPath('data.banks.3.code', 'mandiri')
            ->assertJsonPath('data.banks.4.code', 'permata')
            ->assertJsonPath('data.banks.5.code', 'qris')
            ->assertJsonPath('data.banks.6.code', 'gopay')
            ->assertJsonPath('data.banks.7.code', 'shopeepay');

        foreach ($response->json('data.banks') as $bank) {
            $this->assertTrue($bank['aktif']);
        }
    }

    public function test_banks_are_inactive_when_midtrans_is_not_configured(): void
    {
        config(['services.midtrans.server_key' => null]);

        $response = $this->getJson('/api/pembayaran/banks');

        $response->assertOk()
            ->assertJsonPath('data.configured', false)
            ->assertJsonCount(8, 'data.banks');

        foreach ($response->json('data.banks') as $bank) {
            $this->assertFalse($bank['aktif']);
        }
    }

    #[DataProvider('virtualAccountBanks')]
    public function test_virtual_account_banks_return_va_number(string $bank): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $response = $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => $bank]);

        $response->assertCreated()
            ->assertJsonPath('data.payment.bank', $bank)
            ->assertJsonPath('data.payment.payment_type', 'bank_transfer')
            ->assertJsonPath('data.payment.status', 'pending');

        $payment = PaymentTransaction::firstOrFail();
        $this->assertNotNull($payment->va_number);
        $this->assertSame(25000, $payment->gross_amount);
        $this->assertSame($bank, $payment->bank);
    }

    public static function virtualAccountBanks(): array
    {
        return [
            'bca' => ['bca'],
            'bni' => ['bni'],
            'bri' => ['bri'],
            'permata' => ['permata'],
        ];
    }

    public function test_mandiri_uses_echannel_bill_key_and_biller_code(): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $response = $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'mandiri']);

        $response->assertCreated()
            ->assertJsonPath('data.payment.payment_type', 'echannel')
            ->assertJsonPath('data.payment.bill_key', '998877665544')
            ->assertJsonPath('data.payment.biller_code', '70012');

        Http::assertSent(function (ClientRequest $request) {
            return str_ends_with($request->url(), '/v2/charge')
                && $request['payment_type'] === 'echannel'
                && isset($request['echannel']);
        });
    }

    public function test_qris_returns_qr_url_and_instructions(): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $response = $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'qris']);

        $response->assertCreated()
            ->assertJsonPath('data.payment.bank', 'qris')
            ->assertJsonPath('data.payment.payment_type', 'qris')
            ->assertJsonPath('data.payment.status', 'pending')
            ->assertJsonPath('data.payment.qr_url', 'https://app.sandbox.midtrans.com/qris/qr-code.png');

        $payment = PaymentTransaction::firstOrFail();
        $this->assertNotEmpty($payment->instructions);

        Http::assertSent(function (ClientRequest $request) {
            return str_ends_with($request->url(), '/v2/charge')
                && $request['payment_type'] === 'qris'
                && isset($request['qris']);
        });
    }

    #[DataProvider('ewalletMethods')]
    public function test_ewallet_returns_deeplink_url_and_instructions(string $bank): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $response = $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => $bank]);

        $response->assertCreated()
            ->assertJsonPath('data.payment.bank', $bank)
            ->assertJsonPath('data.payment.payment_type', $bank)
            ->assertJsonPath('data.payment.status', 'pending')
            ->assertJsonPath('data.payment.deeplink_url', "https://app.sandbox.midtrans.com/{$bank}/deeplink");

        $payment = PaymentTransaction::firstOrFail();
        $this->assertNotEmpty($payment->instructions);
    }

    public static function ewalletMethods(): array
    {
        return [
            'gopay' => ['gopay'],
            'shopeepay' => ['shopeepay'],
        ];
    }

    public function test_invalid_bank_is_rejected(): void
    {
        $order = $this->makeOrder();

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'danamon'])
            ->assertStatus(422)
            ->assertJsonPath('status', 'gagal');
    }

    public function test_other_customer_cannot_create_or_view_payment(): void
    {
        $order = $this->makeOrder();
        $this->authenticateAs($this->createPelanggan());

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
            ->assertForbidden();
        $this->getJson("/api/pesanan/{$order->id}/pembayaran")
            ->assertForbidden();
    }

    public function test_cancelled_order_cannot_be_paid(): void
    {
        $order = $this->makeOrder(['status' => 'dibatalkan']);

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
            ->assertStatus(409);
    }

    public function test_repeated_request_reuses_active_payment_without_second_charge(): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $first = $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca']);
        $second = $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca']);

        $first->assertCreated();
        $second->assertCreated();
        $this->assertSame(
            $first->json('data.payment.id'),
            $second->json('data.payment.id')
        );
        $this->assertSame(1, PaymentTransaction::count());
        Http::assertSentCount(1);
    }

    public function test_repeated_concurrent_style_requests_create_one_charge(): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        for ($i = 0; $i < 5; $i++) {
            $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
                ->assertCreated();
        }

        $this->assertSame(1, PaymentTransaction::count());
        Http::assertSentCount(1);
    }

    public function test_different_bank_cannot_replace_active_pending_payment(): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
            ->assertCreated();

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'mandiri'])
            ->assertStatus(409)
            ->assertJsonFragment([
                'message' => 'Transaksi pembayaran sebelumnya masih aktif. Selesaikan pembayaran atau tunggu hingga kedaluwarsa.',
            ]);

        $this->assertSame(1, PaymentTransaction::count());
        Http::assertSentCount(1);
    }

    public function test_new_attempt_is_allowed_after_payment_is_terminal(): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
            ->assertCreated();

        PaymentTransaction::firstOrFail()->update([
            'status' => PaymentTransaction::STATUS_EXPIRE,
        ]);

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bni'])
            ->assertCreated();

        $this->assertSame(2, PaymentTransaction::count());
        $this->assertSame('bni', PaymentTransaction::latest('id')->firstOrFail()->bank);
    }

    public function test_total_mismatch_rejected_before_midtrans_charge(): void
    {
        $order = $this->makeOrder();
        $order->update(['total_harga' => 26000]);

        $this->fakeCharge();

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
            ->assertStatus(409)
            ->assertJsonFragment([
                'message' => 'Snapshot total pesanan tidak valid. Periksa kembali pesanan sebelum membuat pembayaran.',
            ]);

        Http::assertNothingSent();
        $this->assertSame(0, PaymentTransaction::count());
    }

    public function test_expired_local_timestamp_still_requires_provider_terminal_status(): void
    {
        $order = $this->makeOrder();
        $payment = PaymentTransaction::create([
            'order_id' => $order->id,
            'provider' => 'midtrans',
            'midtrans_order_id' => 'TM-EXPIRED-PENDING',
            'midtrans_transaction_id' => 'tx-bca',
            'bank' => 'bca',
            'payment_type' => 'bank_transfer',
            'status' => PaymentTransaction::STATUS_PENDING,
            'gross_amount' => 25000,
            'va_number' => '1234567890',
            'transaction_time' => now()->subDay(),
            'expiry_time' => now()->subMinute(),
            'attempt' => 1,
        ]);

        Http::fake([
            '*/v2/*/status' => Http::response([
                'status_code' => '200',
                'transaction_status' => 'pending',
                'transaction_id' => $payment->midtrans_transaction_id,
                'order_id' => $payment->midtrans_order_id,
                'gross_amount' => '25000.00',
            ], 200),
        ]);

        $sameBank = $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca']);
        $sameBank->assertCreated();
        $this->assertSame($payment->id, $sameBank->json('data.payment.id'));

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'mandiri'])
            ->assertStatus(409)
            ->assertJsonFragment([
                'message' => 'Transaksi pembayaran sebelumnya masih aktif. Selesaikan pembayaran atau tunggu hingga kedaluwarsa.',
            ]);

        $this->assertSame(1, PaymentTransaction::count());
    }

    public function test_expired_provider_status_allows_new_attempt(): void
    {
        $order = $this->makeOrder();
        $payment = PaymentTransaction::create([
            'order_id' => $order->id,
            'provider' => 'midtrans',
            'midtrans_order_id' => 'TM-EXPIRED-TERMINAL',
            'midtrans_transaction_id' => 'tx-bca',
            'bank' => 'bca',
            'payment_type' => 'bank_transfer',
            'status' => PaymentTransaction::STATUS_PENDING,
            'gross_amount' => 25000,
            'va_number' => '1234567890',
            'transaction_time' => now()->subDay(),
            'expiry_time' => now()->subMinute(),
            'attempt' => 1,
        ]);

        Http::fake([
            '*/v2/*/status' => Http::response([
                    'status_code' => '200',
                    'transaction_status' => 'expire',
                    'transaction_id' => $payment->midtrans_transaction_id,
                    'order_id' => $payment->midtrans_order_id,
                    'gross_amount' => '25000.00',
                ], 200),
            '*/v2/charge' => Http::response([
                'status_code' => '201',
                'transaction_status' => 'pending',
                'transaction_id' => 'tx-bni',
                'order_id' => 'TM-NEW',
                'gross_amount' => '25000.00',
                'transaction_time' => now()->format('Y-m-d H:i:s'),
                'expiry_time' => now()->addDay()->format('Y-m-d H:i:s'),
                'va_numbers' => [['bank' => 'bni', 'va_number' => '5566778899']],
            ], 200),
        ]);

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bni'])
            ->assertCreated();

        $this->assertSame(2, PaymentTransaction::count());
        $this->assertSame('expire', $payment->fresh()->status);
    }

    public function test_provider_failure_does_not_store_fake_va(): void
    {
        $order = $this->makeOrder();
        Http::fake([
            '*/v2/charge' => Http::response([
                'status_code' => '402',
                'status_message' => 'Payment channel is not activated.',
            ], 402),
        ]);

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
            ->assertStatus(502)
            ->assertJsonPath('status', 'gagal');

        $this->assertSame(0, PaymentTransaction::count());
        $this->assertSame('belum_bayar', $order->fresh()->payment_status);
    }

    public function test_invalid_signature_is_rejected(): void
    {
        $payment = $this->startPayment('bca');

        $payload = $this->notificationPayload($payment, 'settlement');
        $payload['signature_key'] = str_repeat('0', 128);

        $this->postJson('/api/midtrans/notification', $payload)
            ->assertForbidden();

        $this->assertSame('pending', $payment->fresh()->status);
        $this->assertSame('menunggu_pembayaran', $payment->order->fresh()->status);
    }

    public function test_settlement_notification_marks_order_paid(): void
    {
        $payment = $this->startPayment('bca');
        $payload = $this->notificationPayload($payment, 'settlement');

        $this->postJson('/api/midtrans/notification', $payload)
            ->assertOk()
            ->assertJsonPath('status', 'sukses');

        $payment->refresh();
        $order = $payment->order->fresh();

        $this->assertSame('settlement', $payment->status);
        $this->assertNotNull($payment->paid_at);
        $this->assertSame('dibayar', $order->status);
        $this->assertSame('lunas', $order->payment_status);
    }

    public function test_duplicate_notification_is_idempotent(): void
    {
        $payment = $this->startPayment('bca');
        $payload = $this->notificationPayload($payment, 'settlement');

        $this->postJson('/api/midtrans/notification', $payload)->assertOk();
        $this->postJson('/api/midtrans/notification', $payload)->assertOk();

        $payment->refresh();
        $this->assertSame(1, $payment->notification_count);
        $this->assertSame('settlement', $payment->status);
        $this->assertSame('lunas', $payment->order->fresh()->payment_status);
    }

    public function test_amount_mismatch_is_ignored(): void
    {
        $payment = $this->startPayment('bca');

        $payload = $this->notificationPayload($payment, 'settlement');
        $payload['gross_amount'] = '1000.00';
        $payload['signature_key'] = $this->sign($payload);

        $this->postJson('/api/midtrans/notification', $payload)->assertOk();

        $this->assertSame('pending', $payment->fresh()->status);
        $this->assertSame('menunggu_pembayaran', $payment->order->fresh()->status);
    }

    #[DataProvider('unpaidStatuses')]
    public function test_expire_cancel_and_deny_are_not_success(string $status): void
    {
        $payment = $this->startPayment('bca');
        $payload = $this->notificationPayload($payment, $status);

        $this->postJson('/api/midtrans/notification', $payload)->assertOk();

        $payment->refresh();
        $this->assertSame($status, $payment->status);
        $this->assertSame('belum_bayar', $payment->order->fresh()->payment_status);
        $this->assertNotSame('dibayar', $payment->order->fresh()->status);
    }

    public static function unpaidStatuses(): array
    {
        return [
            'expire' => ['expire'],
            'cancel' => ['cancel'],
            'deny' => ['deny'],
        ];
    }

    public function test_unknown_status_is_not_forced_to_success(): void
    {
        $payment = $this->startPayment('bca');
        $payload = $this->notificationPayload($payment, 'refunded');

        $this->postJson('/api/midtrans/notification', $payload)->assertOk();

        $this->assertSame('pending', $payment->fresh()->status);
        $this->assertNotSame('lunas', $payment->order->fresh()->payment_status);
    }

    public function test_pending_notification_cannot_downgrade_paid_order(): void
    {
        $payment = $this->startPayment('bca');
        $this->postJson('/api/midtrans/notification', $this->notificationPayload($payment, 'settlement'))
            ->assertOk();

        $pending = $this->notificationPayload($payment, 'pending');
        $pending['gross_amount'] = '25000.00';
        $pending['signature_key'] = $this->sign($pending);

        $this->postJson('/api/midtrans/notification', $pending)->assertOk();

        $this->assertSame('settlement', $payment->fresh()->status);
        $this->assertSame('dibayar', $payment->order->fresh()->status);
        $this->assertSame('lunas', $payment->order->fresh()->payment_status);
    }

    #[DataProvider('terminalStatuses')]
    public function test_terminal_status_cannot_downgrade_to_pending(string $terminalStatus): void
    {
        $payment = $this->startPayment('bca');
        $this->postJson(
            '/api/midtrans/notification',
            $this->notificationPayload($payment, $terminalStatus)
        )->assertOk();

        $pending = $this->notificationPayload($payment, 'pending');
        $pending['signature_key'] = $this->sign($pending);

        $this->postJson('/api/midtrans/notification', $pending)->assertOk();

        $this->assertSame($terminalStatus, $payment->fresh()->status);
        $this->assertSame('belum_bayar', $payment->order->fresh()->payment_status);
    }

    public static function terminalStatuses(): array
    {
        return [
            'expire' => ['expire'],
            'cancel' => ['cancel'],
            'deny' => ['deny'],
        ];
    }

    public function test_settlement_after_order_cancelled_is_not_considered_paid(): void
    {
        $payment = $this->startPayment('bca');
        $order = $payment->order;
        $order->update(['status' => 'dibatalkan']);

        $this->postJson('/api/midtrans/notification', $this->notificationPayload($payment, 'settlement'))
            ->assertOk();

        $this->assertSame('dibatalkan', $order->fresh()->status);
        $this->assertNotSame('lunas', $order->fresh()->payment_status);
        $this->assertNotSame('settlement', $payment->fresh()->status);
    }

    public function test_refresh_status_reconciles_with_midtrans(): void
    {
        $payment = $this->startPayment('bca');
        Http::fake([
            '*' => Http::response([
                'status_code' => '200',
                'transaction_status' => 'settlement',
                'transaction_id' => 'tx-refresh',
                'order_id' => $payment->midtrans_order_id,
                'gross_amount' => '25000.00',
                'settlement_time' => now()->format('Y-m-d H:i:s'),
            ]),
        ]);

        $this->postJson("/api/pesanan/{$payment->order_id}/pembayaran/refresh")
            ->assertOk()
            ->assertJsonPath('data.payment.status', 'settlement');

        $this->assertSame('dibayar', $payment->order->fresh()->status);
        $this->assertSame('lunas', $payment->order->fresh()->payment_status);
    }

    public function test_history_contains_transactions_for_owner(): void
    {
        $payment = $this->startPayment('bca');

        $this->getJson("/api/pesanan/{$payment->order_id}/pembayaran/riwayat")
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $payment->id);

        $this->authenticateAs($this->createPelanggan());
        $this->getJson("/api/pesanan/{$payment->order_id}/pembayaran/riwayat")
            ->assertForbidden();
    }

    public function test_manual_confirmation_is_blocked_when_midtrans_transaction_exists(): void
    {
        $payment = $this->startPayment('bca');

        $this->postJson("/api/pesanan/{$payment->order_id}/pembayaran", [])
            ->assertStatus(409);
    }

    public function test_charge_request_uses_backend_total_and_safe_payload(): void
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => 'bca'])
            ->assertCreated();

        Http::assertSent(function (ClientRequest $request) use ($order) {
            return str_ends_with($request->url(), '/v2/charge')
                && $request['transaction_details']['gross_amount'] === $order->total_harga
                && $request['bank_transfer']['bank'] === 'bca'
                && ! isset($request['server_key']);
        });
    }

    private function makeOrder(array $overrides = []): Order
    {
        $product = $this->createProduct(['harga' => 10000, 'stok' => 10]);
        $courier = $this->createCourier(['tarif' => 5000]);
        $method = $this->createPaymentMethod(['nama' => 'Transfer Bank']);

        $order = Order::create(array_merge([
            'customer_id' => $this->customer->id,
            'pelanggan_id' => $this->customer->id,
            'nama_penerima' => 'Penerima Uji',
            'alamat_penerima' => 'Jl. Pengujian No. 1',
            'kurir_id' => $courier->id,
            'payment_method_id' => $method->id,
            'subtotal' => 20000,
            'ongkir' => 5000,
            'total_harga' => 25000,
            'status' => 'menunggu_pembayaran',
            'payment_status' => 'belum_bayar',
            'tanggal_antar' => now()->toDateString(),
            'tanggal_pengantaran' => now()->toDateString(),
        ], $overrides));

        OrderItem::create([
            'order_id' => $order->id,
            'product_id' => $product->id,
            'nama_produk' => $product->nama,
            'quantity' => 2,
            'harga_satuan' => 10000,
            'subtotal' => 20000,
        ]);

        return $order;
    }

    private function startPayment(string $bank): PaymentTransaction
    {
        $order = $this->makeOrder();
        $this->fakeCharge();

        $this->postJson("/api/pesanan/{$order->id}/pembayaran/midtrans", ['bank' => $bank])
            ->assertCreated();

        return PaymentTransaction::firstOrFail();
    }

    private function fakeCharge(): void
    {
        Http::fake(function (ClientRequest $request) {
            $body = $request->data();
            if (! isset($body['transaction_details'])) {
                $path = parse_url($request->url(), PHP_URL_PATH);
                $orderId = is_string($path)
                    ? trim(str_replace(['/v2/', '/status'], '', $path), '/')
                    : '';

                return Http::response([
                    'status_code' => '200',
                    'transaction_status' => 'settlement',
                    'transaction_id' => 'tx-status',
                    'order_id' => $orderId,
                    'gross_amount' => '25000.00',
                    'transaction_time' => now()->format('Y-m-d H:i:s'),
                    'expiry_time' => now()->addDay()->format('Y-m-d H:i:s'),
                ], 200);
            }
            $orderId = $body['transaction_details']['order_id'];
            $paymentType = $body['payment_type'] ?? 'bank_transfer';
            $bank = $body['bank_transfer']['bank'] ?? match ($paymentType) {
                'echannel' => 'mandiri',
                'qris' => 'qris',
                'gopay' => 'gopay',
                'shopeepay' => 'shopeepay',
                default => 'bank_transfer',
            };

            $base = [
                'status_code' => '201',
                'transaction_status' => 'pending',
                'transaction_id' => 'tx-'.$bank,
                'order_id' => $orderId,
                'gross_amount' => '25000.00',
                'transaction_time' => now()->format('Y-m-d H:i:s'),
                'expiry_time' => now()->addDay()->format('Y-m-d H:i:s'),
            ];

            if ($bank === 'mandiri') {
                return Http::response($base + [
                    'bill_key' => '998877665544',
                    'biller_code' => '70012',
                ], 200);
            }

            if ($bank === 'permata') {
                return Http::response($base + ['permata_va_number' => '9876543210'], 200);
            }

            if ($bank === 'qris') {
                return Http::response($base + [
                    'actions' => [[
                        'name' => 'generate-qr-code-v2',
                        'method' => 'GET',
                        'url' => 'https://app.sandbox.midtrans.com/qris/qr-code.png',
                    ]],
                ], 200);
            }

            if (in_array($bank, ['gopay', 'shopeepay'], true)) {
                return Http::response($base + [
                    'actions' => [[
                        'name' => 'deeplink-redirect',
                        'method' => 'GET',
                        'url' => "https://app.sandbox.midtrans.com/{$bank}/deeplink",
                    ]],
                ], 200);
            }

            return Http::response($base + [
                'va_numbers' => [['bank' => $bank, 'va_number' => '1234567890']],
            ], 200);
        });
    }

    private function notificationPayload(PaymentTransaction $payment, string $status): array
    {
        $payload = [
            'order_id' => $payment->midtrans_order_id,
            'status_code' => $status === 'settlement' ? '200' : '201',
            'gross_amount' => '25000.00',
            'transaction_status' => $status,
            'transaction_id' => $payment->midtrans_transaction_id,
            'merchant_id' => 'merchant-test',
            'settlement_time' => now()->format('Y-m-d H:i:s'),
            'transaction_time' => now()->format('Y-m-d H:i:s'),
        ];
        $payload['signature_key'] = $this->sign($payload);

        return $payload;
    }

    private function sign(array $payload): string
    {
        return hash(
            'sha512',
            $payload['order_id'].$payload['status_code'].$payload['gross_amount'].'server-key-test'
        );
    }
}
