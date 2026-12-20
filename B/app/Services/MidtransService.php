<?php

namespace App\Services;

use App\Exceptions\MidtransException;
use App\Models\Order;
use App\Models\PaymentTransaction;
use Carbon\Carbon;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;

class MidtransService
{
    public function isConfigured(): bool
    {
        return filled(config('services.midtrans.server_key'))
            && filled(config('services.midtrans.merchant_id'))
            && filled(config('services.midtrans.base_url'));
    }

    /**
     * Daftar bank yang didukung beserta status aktivasi merchant.
     *
     * @return list<array<string, mixed>>
     */
    public function banks(): array
    {
        $enabled = $this->configuredBanks();
        $configured = $this->isConfigured();

        return array_map(function (string $code, array $bank) use ($enabled, $configured) {
            return [
                'code' => $code,
                'name' => $bank['name'],
                'type' => $bank['type'],
                'payment_type' => $bank['payment_type'],
                'aktif' => $configured && in_array($code, $enabled, true),
            ];
        }, array_keys(PaymentTransaction::BANKS), array_values(PaymentTransaction::BANKS));
    }

    /**
     * @return list<string>
     */
    public function configuredBanks(): array
    {
        $supported = array_keys(PaymentTransaction::BANKS);

        return array_values(array_intersect($supported, config('services.midtrans.enabled_banks', $supported)));
    }

    /**
     * @return array<string, mixed>
     */
    public function charge(Order $order, string $bank, string $midtransOrderId): array
    {
        $bank = strtolower($bank);
        if (! isset(PaymentTransaction::BANKS[$bank])) {
            throw new MidtransException('Bank pembayaran tidak didukung.');
        }
        if (! $this->isConfigured()) {
            throw new MidtransException('Pembayaran Midtrans belum dikonfigurasi.');
        }
        if (! in_array($bank, $this->configuredBanks(), true)) {
            throw new MidtransException('Bank pembayaran belum aktif untuk merchant ini.');
        }

        $amount = (int) $order->total_harga;
        if ($amount <= 0) {
            throw new MidtransException('Nominal pembayaran tidak valid.');
        }

        $payload = [
            'payment_type' => PaymentTransaction::BANKS[$bank]['payment_type'],
            'transaction_details' => [
                'order_id' => $midtransOrderId,
                'gross_amount' => $amount,
            ],
            'custom_expiry' => [
                'expiry_duration' => max(1, (int) config('services.midtrans.expiry_hours', 24)),
                'unit' => 'hour',
            ],
            'customer_details' => array_filter([
                'first_name' => $order->nama_penerima,
                'email' => $order->customer?->email,
            ]),
        ];

        if ($bank === 'mandiri') {
            $payload['echannel'] = [
                'bill_info1' => 'Pembayaran Pesanan',
                'bill_info2' => 'TaniMart',
            ];
        } elseif ($bank === 'qris') {
            $payload['qris'] = ['acquirer' => 'gopay'];
        } elseif ($bank === 'gopay') {
            $payload['gopay'] = ['enable_callback' => true];
        } elseif ($bank === 'shopeepay') {
            $payload['shopeepay'] = ['callback_url' => config('app.url')];
        } else {
            $payload['bank_transfer'] = ['bank' => $bank];
        }

        $data = $this->request('POST', '/v2/charge', $payload);

        $status = (string) ($data['status_code'] ?? '');
        if (! in_array($status, ['200', '201'], true)) {
            throw new MidtransException(
                $this->safeMessage($data, 'Pembayaran gagal dibuat oleh penyedia pembayaran.'),
                $this->providerCode($data),
                $data['transaction_status'] ?? null,
            );
        }

        return $data;
    }

    /**
     * @return array<string, mixed>
     */
    public function status(string $midtransOrderId): array
    {
        if (! $this->isConfigured()) {
            throw new MidtransException('Pembayaran Midtrans belum dikonfigurasi.');
        }

        return $this->request('GET', '/v2/'.rawurlencode($midtransOrderId).'/status');
    }

    /**
     * Meminta refund nyata ke Midtrans untuk transaksi yang sudah dibayar.
     *
     * @return array<string, mixed>
     */
    public function refund(string $midtransOrderId, int $amount, string $reason): array
    {
        if (! $this->isConfigured()) {
            throw new MidtransException('Pembayaran Midtrans belum dikonfigurasi.');
        }
        if ($amount <= 0) {
            throw new MidtransException('Nominal refund tidak valid.');
        }

        $normalizedReason = trim($reason) !== '' ? trim($reason) : 'Pembatalan pesanan';

        $data = $this->request('POST', '/v2/'.rawurlencode($midtransOrderId).'/refund', [
            'refund_key' => 'refund-'.$midtransOrderId,
            'amount' => $amount,
            'reason' => mb_substr($normalizedReason, 0, 200),
        ]);

        $statusCode = (string) ($data['status_code'] ?? '');
        $transactionStatus = strtolower((string) ($data['transaction_status'] ?? ''));

        if (! in_array($statusCode, ['200', '201'], true)
            || ! in_array($transactionStatus, ['refund', 'partial_refund'], true)) {
            throw new MidtransException(
                $this->safeMessage($data, 'Refund ditolak oleh penyedia pembayaran.'),
                $this->providerCode($data),
                $data['transaction_status'] ?? null,
            );
        }

        return $data;
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    public function verifySignature(array $payload): bool
    {
        $orderId = (string) ($payload['order_id'] ?? '');
        $statusCode = (string) ($payload['status_code'] ?? '');
        $grossAmount = (string) ($payload['gross_amount'] ?? '');
        $signature = (string) ($payload['signature_key'] ?? '');
        $serverKey = (string) config('services.midtrans.server_key');

        if ($orderId === '' || $statusCode === '' || $grossAmount === '' || $signature === '' || $serverKey === '') {
            return false;
        }

        $expected = hash('sha512', $orderId.$statusCode.$grossAmount.$serverKey);

        return hash_equals($expected, $signature);
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    public function verifyMerchant(array $payload): bool
    {
        $merchantId = (string) ($payload['merchant_id'] ?? '');
        $expected = (string) config('services.midtrans.merchant_id');

        if ($merchantId === '' || $expected === '') {
            return false;
        }

        return hash_equals($expected, $merchantId);
    }

    public function mapStatus(string $raw): ?string
    {
        return match (strtolower($raw)) {
            'pending' => PaymentTransaction::STATUS_PENDING,
            'settlement' => PaymentTransaction::STATUS_SETTLEMENT,
            'expire' => PaymentTransaction::STATUS_EXPIRE,
            'cancel' => PaymentTransaction::STATUS_CANCEL,
            'deny' => PaymentTransaction::STATUS_DENY,
            default => null,
        };
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    public function detailsFromResponse(array $data): array
    {
        $vaNumber = data_get($data, 'va_numbers.0.va_number')
            ?? $data['permata_va_number']
            ?? null;
        $actions = is_array($data['actions'] ?? null) ? $data['actions'] : [];
        $actionUrl = function (array $names) use ($actions): ?string {
            foreach ($actions as $action) {
                if (is_array($action) && in_array($action['name'] ?? '', $names, true)) {
                    $url = $action['url'] ?? null;
                    if (is_string($url) && trim($url) !== '') {
                        return $url;
                    }
                }
            }

            return null;
        };
        $qrUrl = $actionUrl(['generate-qr-code-v2', 'generate-qr-code']);
        $deeplinkUrl = $actionUrl(['deeplink-redirect']);
        $expiry = $data['expiry_time'] ?? null;
        if ($expiry === null && $data['transaction_time'] ?? null) {
            $expiry = Carbon::parse($data['transaction_time'])
                ->addHours(max(1, (int) config('services.midtrans.expiry_hours', 24)))
                ->format('Y-m-d H:i:s');
        }

        return [
            'midtrans_transaction_id' => $data['transaction_id'] ?? null,
            'status' => $this->mapStatus((string) ($data['transaction_status'] ?? 'pending'))
                ?? PaymentTransaction::STATUS_UNKNOWN,
            'fraud_status' => $data['fraud_status'] ?? null,
            'va_number' => $vaNumber,
            'bill_key' => $data['bill_key'] ?? null,
            'biller_code' => $data['biller_code'] ?? null,
            'qr_url' => $qrUrl,
            'deeplink_url' => $deeplinkUrl,
            'transaction_time' => $this->parseDateTime($data['transaction_time'] ?? null),
            'expiry_time' => $this->parseDateTime($expiry),
        ];
    }

    private function parseDateTime(mixed $value): ?Carbon
    {
        if (! is_string($value) || trim($value) === '') {
            return null;
        }

        try {
            return Carbon::parse($value);
        } catch (\Throwable) {
            return null;
        }
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array<string, mixed>
     */
    private function request(string $method, string $path, ?array $payload = null): array
    {
        try {
            $client = Http::withBasicAuth((string) config('services.midtrans.server_key'), '')
                ->acceptJson()
                ->asJson()
                ->timeout(max(1, (int) config('services.midtrans.timeout', 20)));
            $url = config('services.midtrans.base_url').$path;
            $response = $method === 'GET'
                ? $client->get($url)
                : $client->post($url, $payload ?? []);
        } catch (\Throwable) {
            throw new MidtransException('Penyedia pembayaran tidak dapat dihubungi.');
        }

        if (! $response->successful()) {
            throw $this->exceptionFromResponse($response);
        }

        $data = $response->json();
        if (! is_array($data)) {
            throw new MidtransException('Respons penyedia pembayaran tidak valid.');
        }

        return $data;
    }

    private function exceptionFromResponse(Response $response): MidtransException
    {
        $data = $response->json();
        $data = is_array($data) ? $data : [];

        return new MidtransException(
            $this->safeMessage($data, 'Penyedia pembayaran menolak permintaan.'),
            $this->providerCode($data) ?? $response->status(),
            $data['transaction_status'] ?? null,
        );
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function safeMessage(array $data, string $fallback): string
    {
        $message = trim((string) ($data['status_message'] ?? $data['message'] ?? ''));

        return $message === '' ? $fallback : mb_substr($message, 0, 200);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function providerCode(array $data): ?int
    {
        $code = $data['status_code'] ?? null;

        return is_numeric($code) ? (int) $code : null;
    }
}
