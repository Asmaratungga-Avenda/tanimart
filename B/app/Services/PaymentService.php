<?php

namespace App\Services;

use App\Exceptions\MidtransException;
use App\Models\Order;
use App\Models\PaymentTransaction;
use Carbon\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class PaymentService
{
    public function __construct(private readonly MidtransService $midtrans) {}

    /**
     * Membuat transaksi pembayaran untuk pesanan.
     *
     * Transaksi pending yang masih berlaku dikembalikan apa adanya agar klik
     * berulang tidak membuat VA ganda. Transaksi pending yang sudah lewat batas
     * waktu ditandai kedaluwarsa sebelum percobaan baru dibuat.
     */
    public function initiate(Order $order, string $bank): PaymentTransaction
    {
        $bank = strtolower(trim($bank));
        if (! isset(PaymentTransaction::BANKS[$bank])) {
            throw new MidtransException('Bank pembayaran tidak didukung.');
        }
        if (! $this->midtrans->isConfigured()) {
            throw new MidtransException('Pembayaran Midtrans belum dikonfigurasi.');
        }
        if (! in_array($bank, $this->midtrans->configuredBanks(), true)) {
            throw new MidtransException('Bank pembayaran belum aktif untuk merchant ini.');
        }

        return DB::transaction(function () use ($order, $bank) {
            $locked = Order::with(['items', 'customer'])
                ->lockForUpdate()
                ->findOrFail($order->id);

            if ($locked->status === 'dibatalkan') {
                throw new MidtransException('Pesanan sudah dibatalkan dan tidak dapat dibayar.');
            }
            if ($locked->status !== 'menunggu_pembayaran') {
                throw new MidtransException('Pesanan ini tidak sedang menunggu pembayaran.');
            }
            if ($locked->payment_status === 'lunas') {
                throw new MidtransException('Pesanan sudah dibayar.');
            }

            $this->validateOrderSnapshot($locked);

            $paid = PaymentTransaction::where('order_id', $locked->id)
                ->where('status', PaymentTransaction::STATUS_SETTLEMENT)
                ->exists();
            if ($paid) {
                throw new MidtransException('Pesanan sudah memiliki pembayaran berhasil.');
            }

            $active = PaymentTransaction::where('order_id', $locked->id)
                ->where('status', PaymentTransaction::STATUS_PENDING)
                ->latest('id')
                ->lockForUpdate()
                ->first();

            if ($active !== null) {
                if (! $active->isExpired()) {
                    if ($active->bank !== $bank) {
                        throw new MidtransException(
                            'Transaksi pembayaran sebelumnya masih aktif. Selesaikan pembayaran atau tunggu hingga kedaluwarsa.',
                        );
                    }

                    return $active;
                }

                try {
                    $providerPayload = $this->midtrans->status($active->midtrans_order_id);
                    $providerStatus = $this->midtrans->mapStatus(
                        (string) ($providerPayload['transaction_status'] ?? ''),
                    );

                    if ($providerStatus === PaymentTransaction::STATUS_SETTLEMENT) {
                        throw new MidtransException('Pesanan sudah dibayar.');
                    }

                    if ($providerStatus === PaymentTransaction::STATUS_PENDING) {
                        if ($active->bank !== $bank) {
                            throw new MidtransException(
                                'Transaksi pembayaran sebelumnya masih aktif. Selesaikan pembayaran atau tunggu hingga kedaluwarsa.',
                            );
                        }

                        return $active;
                    }

                    if (in_array($providerStatus, [
                        PaymentTransaction::STATUS_EXPIRE,
                        PaymentTransaction::STATUS_CANCEL,
                        PaymentTransaction::STATUS_DENY,
                    ], true)) {
                        $this->applyProviderData($active, $providerPayload, verifiedAmount: true);
                        $active->refresh();
                    } else {
                        throw new MidtransException(
                            'Transaksi pembayaran sebelumnya belum dapat dipastikan kedaluwarsa. Selesaikan atau tunggu status terbaru.',
                        );
                    }
                } catch (MidtransException $e) {
                    throw $e;
                } catch (\Throwable) {
                    throw new MidtransException(
                        'Transaksi pembayaran sebelumnya belum dapat diverifikasi. Selesaikan atau tunggu status terbaru.',
                    );
                }
            }

            $attempt = ((int) PaymentTransaction::where('order_id', $locked->id)->max('attempt')) + 1;
            $midtransOrderId = sprintf('TM-%d-%d-%s', $locked->id, $attempt, Str::upper(Str::random(8)));

            $response = $this->midtrans->charge($locked, $bank, $midtransOrderId);
            $details = $this->midtrans->detailsFromResponse($response);

            if ($bank === 'mandiri') {
                if (blank($details['bill_key']) || blank($details['biller_code'])) {
                    throw new MidtransException('Bill Key Mandiri tidak tersedia pada respons pembayaran.');
                }
            } elseif ($bank === 'qris') {
                if (blank($details['qr_url'])) {
                    throw new MidtransException('Kode QRIS tidak tersedia pada respons pembayaran.');
                }
            } elseif (in_array($bank, ['gopay', 'shopeepay'], true)) {
                if (blank($details['deeplink_url']) && blank($details['qr_url'])) {
                    throw new MidtransException('Tautan pembayaran tidak tersedia pada respons pembayaran.');
                }
            } elseif (blank($details['va_number'])) {
                throw new MidtransException('Nomor Virtual Account tidak tersedia pada respons pembayaran.');
            }

            $now = now();
            $transaction = PaymentTransaction::create([
                'order_id' => $locked->id,
                'provider' => 'midtrans',
                'midtrans_order_id' => $midtransOrderId,
                'midtrans_transaction_id' => $details['midtrans_transaction_id'],
                'bank' => $bank,
                'payment_type' => PaymentTransaction::BANKS[$bank]['payment_type'],
                'status' => $details['status'] === PaymentTransaction::STATUS_SETTLEMENT
                    ? PaymentTransaction::STATUS_SETTLEMENT
                    : PaymentTransaction::STATUS_PENDING,
                'gross_amount' => (int) $locked->total_harga,
                'va_number' => $details['va_number'],
                'bill_key' => $details['bill_key'],
                'biller_code' => $details['biller_code'],
                'fraud_status' => $details['fraud_status'],
                'transaction_time' => $details['transaction_time'] ?? $now,
                'expiry_time' => $details['expiry_time']
                    ?? $now->copy()->addHours(max(1, (int) config('services.midtrans.expiry_hours', 24))),
                'paid_at' => $details['status'] === PaymentTransaction::STATUS_SETTLEMENT ? $now : null,
                'attempt' => $attempt,
                'raw_response' => $response,
            ]);

            if ($transaction->isPaid()) {
                $this->markOrderPaid($locked, $transaction, $now);
            }

            return $transaction->fresh();
        });
    }

    /**
     * Menanyakan status terbaru ke Midtrans untuk transaksi terakhir.
     */
    public function refresh(Order $order): ?PaymentTransaction
    {
        $transaction = $this->latest($order);
        if ($transaction === null) {
            return null;
        }

        if ($transaction->isPaid()) {
            return $transaction;
        }

        if ($transaction->status !== PaymentTransaction::STATUS_PENDING) {
            return $transaction;
        }

        // Status akhir (termasuk kedaluwarsa) selalu mengikuti verifikasi
        // penyedia pembayaran, bukan sekadar timestamp lokal.
        $payload = $this->midtrans->status($transaction->midtrans_order_id);
        $this->applyProviderData($transaction, $payload, verifiedAmount: true);

        return $transaction->fresh();
    }

    /**
     * Memproses notifikasi Midtrans yang signature-nya sudah diverifikasi.
     *
     * @param  array<string, mixed>  $payload
     * @return array{handled: bool, reason: string, payment: ?PaymentTransaction}
     */
    public function handleNotification(array $payload): array
    {
        $midtransOrderId = (string) ($payload['order_id'] ?? '');
        $transaction = PaymentTransaction::where('midtrans_order_id', $midtransOrderId)
            ->latest('id')
            ->first();

        if ($transaction === null) {
            return ['handled' => false, 'reason' => 'transaction_not_found', 'payment' => null];
        }

        return DB::transaction(function () use ($transaction, $payload) {
            $locked = PaymentTransaction::with('order')->lockForUpdate()->findOrFail($transaction->id);
            $order = $locked->order;

            if ($order === null) {
                return ['handled' => false, 'reason' => 'order_not_found', 'payment' => $locked];
            }

            if (! $this->amountMatches($locked, $payload)) {
                return ['handled' => false, 'reason' => 'amount_mismatch', 'payment' => $locked];
            }

            $status = $this->midtrans->mapStatus((string) ($payload['transaction_status'] ?? ''));
            if ($status === null) {
                return ['handled' => false, 'reason' => 'unknown_status', 'payment' => $locked];
            }

            $fingerprint = $this->fingerprint($payload);
            if ($locked->notification_hash === $fingerprint && $locked->status === $status) {
                return ['handled' => false, 'reason' => 'duplicate', 'payment' => $locked];
            }

            if ($locked->status === PaymentTransaction::STATUS_SETTLEMENT
                && $status !== PaymentTransaction::STATUS_SETTLEMENT) {
                return ['handled' => false, 'reason' => 'already_paid', 'payment' => $locked];
            }

            if (in_array($locked->status, [
                PaymentTransaction::STATUS_EXPIRE,
                PaymentTransaction::STATUS_CANCEL,
                PaymentTransaction::STATUS_DENY,
            ], true) && $status === PaymentTransaction::STATUS_PENDING) {
                return ['handled' => false, 'reason' => 'already_terminal', 'payment' => $locked];
            }

            if ($order->status === 'dibatalkan' && $status === PaymentTransaction::STATUS_SETTLEMENT) {
                $this->recordNotification($locked, $payload, $fingerprint);
                $locked->save();

                return ['handled' => false, 'reason' => 'order_cancelled', 'payment' => $locked->fresh()];
            }

            $this->recordNotification($locked, $payload, $fingerprint);
            $locked->status = $status;
            $locked->midtrans_transaction_id = $payload['transaction_id'] ?? $locked->midtrans_transaction_id;
            $locked->fraud_status = $payload['fraud_status'] ?? $locked->fraud_status;

            if ($status === PaymentTransaction::STATUS_SETTLEMENT) {
                $paidAt = $this->parseDate($payload['settlement_time'] ?? null)
                    ?? $this->parseDate($payload['transaction_time'] ?? null)
                    ?? now();
                $locked->paid_at = $paidAt;
            }

            $locked->save();

            if ($status === PaymentTransaction::STATUS_SETTLEMENT) {
                $this->markOrderPaid($order, $locked, $locked->paid_at ?? now());
            } elseif ($order->payment_status !== 'lunas') {
                $order->payment_status = 'belum_bayar';
                $order->save();
            }

            return ['handled' => true, 'reason' => 'updated', 'payment' => $locked->fresh()];
        });
    }

    /**
     * Mengembalikan dana pesanan yang sudah dibayar melalui Midtrans.
     *
     * Status pembayaran manual (tanpa transaksi Midtrans) tidak diklaim sudah
     * direfund; pengembalian dana manual ditandai untuk diproses admin.
     *
     * @return array{status: string, message: string, payment: ?PaymentTransaction}
     */
    public function refundForCancellation(Order $order, string $reason): array
    {
        $transaction = PaymentTransaction::where('order_id', $order->id)
            ->where('status', PaymentTransaction::STATUS_SETTLEMENT)
            ->latest('id')
            ->first();

        $isPaid = $order->payment_status === 'lunas' || $transaction !== null;

        if (! $isPaid) {
            return [
                'status' => 'not_required',
                'message' => 'Pesanan belum dibayar; tidak ada dana yang perlu dikembalikan.',
                'payment' => null,
            ];
        }

        if ($transaction === null) {
            return [
                'status' => 'manual_processing',
                'message' => 'Pembayaran tercatat manual. Pengembalian dana diproses langsung oleh admin toko.',
                'payment' => null,
            ];
        }

        if ($transaction->refund_status === 'refunded') {
            return [
                'status' => 'refunded',
                'message' => 'Pembayaran sudah pernah direfund.',
                'payment' => $transaction,
            ];
        }

        try {
            $response = $this->midtrans->refund(
                (string) $transaction->midtrans_order_id,
                (int) $transaction->gross_amount,
                $reason,
            );
        } catch (\Throwable $e) {
            $transaction->forceFill([
                'refund_status' => 'failed',
                'refund_reason' => $reason,
                'refund_response' => ['error' => $e->getMessage()],
            ])->save();

            $message = $e instanceof MidtransException
                ? $e->getMessage()
                : 'Refund pembayaran gagal diproses oleh penyedia pembayaran.';

            throw new MidtransException($message);
        }

        $transaction->forceFill([
            'refund_status' => 'refunded',
            'refund_amount' => (int) $transaction->gross_amount,
            'refund_reason' => $reason,
            'refunded_at' => now(),
            'refund_response' => $response,
        ])->save();

        return [
            'status' => 'refunded',
            'message' => 'Refund pembayaran berhasil diproses.',
            'payment' => $transaction->fresh(),
        ];
    }

    public function latest(Order $order): ?PaymentTransaction
    {
        return PaymentTransaction::where('order_id', $order->id)
            ->latest('id')
            ->first();
    }

    /**
     * @return Collection<int, PaymentTransaction>
     */
    public function history(Order $order): Collection
    {
        return PaymentTransaction::where('order_id', $order->id)
            ->latest('id')
            ->get();
    }

    private function validateOrderSnapshot(Order $order): void
    {
        $items = $order->items()->get();
        if ($items->isEmpty()) {
            throw new MidtransException(
                'Snapshot total pesanan tidak valid. Pesanan tidak memiliki item.',
            );
        }

        $itemSubtotal = 0;
        foreach ($items as $item) {
            $quantity = (int) $item->quantity;
            $unitPrice = (int) $item->harga_satuan;
            $subtotal = (int) $item->subtotal;

            if ($quantity <= 0 || $unitPrice < 0 || $subtotal < 0) {
                throw new MidtransException(
                    'Snapshot total pesanan tidak valid. Periksa kembali pesanan sebelum membuat pembayaran.',
                );
            }

            if ($subtotal !== $quantity * $unitPrice) {
                throw new MidtransException(
                    'Snapshot total pesanan tidak valid. Periksa kembali pesanan sebelum membuat pembayaran.',
                );
            }

            $itemSubtotal += $subtotal;
        }

        $storedSubtotal = (int) $order->subtotal;
        $storedShipping = (int) $order->ongkir;
        $storedTotal = (int) $order->total_harga;

        if ($storedSubtotal < 0 || $storedShipping < 0
            || $storedSubtotal !== $itemSubtotal
            || $storedTotal !== $storedSubtotal + $storedShipping
            || $storedTotal <= 0) {
            throw new MidtransException(
                'Snapshot total pesanan tidak valid. Periksa kembali pesanan sebelum membuat pembayaran.',
            );
        }
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function applyProviderData(PaymentTransaction $transaction, array $payload, bool $verifiedAmount): void
    {
        if ($verifiedAmount && ! $this->amountMatches($transaction, $payload)) {
            throw new MidtransException('Nominal pembayaran tidak sesuai dengan pesanan.');
        }

        $status = $this->midtrans->mapStatus((string) ($payload['transaction_status'] ?? ''));
        if ($status === null) {
            return;
        }

        DB::transaction(function () use ($transaction, $payload, $status) {
            $locked = PaymentTransaction::with('order')->lockForUpdate()->findOrFail($transaction->id);
            $order = $locked->order;

            if ($locked->status === PaymentTransaction::STATUS_SETTLEMENT
                && $status !== PaymentTransaction::STATUS_SETTLEMENT) {
                return;
            }
            if (in_array($locked->status, [
                PaymentTransaction::STATUS_EXPIRE,
                PaymentTransaction::STATUS_CANCEL,
                PaymentTransaction::STATUS_DENY,
            ], true) && $status === PaymentTransaction::STATUS_PENDING) {
                return;
            }
            if ($order?->status === 'dibatalkan' && $status === PaymentTransaction::STATUS_SETTLEMENT) {
                return;
            }

            $locked->status = $status;
            $locked->midtrans_transaction_id = $payload['transaction_id'] ?? $locked->midtrans_transaction_id;
            $locked->fraud_status = $payload['fraud_status'] ?? $locked->fraud_status;
            if ($status === PaymentTransaction::STATUS_SETTLEMENT) {
                $locked->paid_at = $this->parseDate($payload['settlement_time'] ?? null)
                    ?? $this->parseDate($payload['transaction_time'] ?? null)
                    ?? now();
            }
            $locked->save();

            if ($order !== null) {
                if ($status === PaymentTransaction::STATUS_SETTLEMENT) {
                    $this->markOrderPaid($order, $locked, $locked->paid_at ?? now());
                } elseif ($order->payment_status !== 'lunas') {
                    $order->payment_status = 'belum_bayar';
                    $order->save();
                }
            }
        });
    }

    private function markOrderPaid(Order $order, PaymentTransaction $transaction, Carbon $paidAt): void
    {
        $order->payment_status = 'lunas';

        if (in_array($order->status, ['menunggu_pembayaran', 'menunggu_konfirmasi'], true)) {
            $order->status = 'dibayar';
        }

        $order->save();
        $transaction->forceFill(['paid_at' => $paidAt])->saveQuietly();
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function amountMatches(PaymentTransaction $transaction, array $payload): bool
    {
        $gross = $payload['gross_amount'] ?? null;
        if (! is_numeric($gross)) {
            return false;
        }

        $amount = (int) round((float) $gross);
        $orderTotal = (int) ($transaction->order?->total_harga ?? 0);

        return $amount === (int) $transaction->gross_amount
            && ($orderTotal === 0 || $amount === $orderTotal);
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function recordNotification(PaymentTransaction $transaction, array $payload, string $fingerprint): void
    {
        $transaction->raw_notification = $payload;
        $transaction->notification_hash = $fingerprint;
        $transaction->notification_count = (int) $transaction->notification_count + 1;
    }

    /**
     * @param  array<string, mixed>  $payload
     */
    private function fingerprint(array $payload): string
    {
        return hash('sha256', json_encode([
            'order_id' => $payload['order_id'] ?? null,
            'transaction_id' => $payload['transaction_id'] ?? null,
            'transaction_status' => $payload['transaction_status'] ?? null,
            'status_code' => $payload['status_code'] ?? null,
            'gross_amount' => $payload['gross_amount'] ?? null,
            'fraud_status' => $payload['fraud_status'] ?? null,
            'settlement_time' => $payload['settlement_time'] ?? null,
        ], JSON_UNESCAPED_SLASHES));
    }

    private function parseDate(mixed $value): ?Carbon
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
}
