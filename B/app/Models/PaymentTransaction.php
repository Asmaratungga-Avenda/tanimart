<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PaymentTransaction extends Model
{
    public const STATUS_PENDING = 'pending';

    public const STATUS_SETTLEMENT = 'settlement';

    public const STATUS_EXPIRE = 'expire';

    public const STATUS_CANCEL = 'cancel';

    public const STATUS_DENY = 'deny';

    public const STATUS_FAILED = 'failed';

    public const STATUS_UNKNOWN = 'unknown';

    public const BANKS = [
        'bca' => ['name' => 'BCA', 'type' => 'Virtual Account', 'payment_type' => 'bank_transfer'],
        'bni' => ['name' => 'BNI', 'type' => 'Virtual Account', 'payment_type' => 'bank_transfer'],
        'bri' => ['name' => 'BRI', 'type' => 'Virtual Account', 'payment_type' => 'bank_transfer'],
        'mandiri' => ['name' => 'Mandiri', 'type' => 'Bill Payment', 'payment_type' => 'echannel'],
        'permata' => ['name' => 'Permata', 'type' => 'Virtual Account', 'payment_type' => 'bank_transfer'],
        'qris' => ['name' => 'QRIS', 'type' => 'QRIS', 'payment_type' => 'qris'],
        'gopay' => ['name' => 'GoPay', 'type' => 'E-Wallet', 'payment_type' => 'gopay'],
        'shopeepay' => ['name' => 'ShopeePay', 'type' => 'E-Wallet', 'payment_type' => 'shopeepay'],
    ];

    protected $fillable = [
        'order_id',
        'provider',
        'midtrans_order_id',
        'midtrans_transaction_id',
        'bank',
        'payment_type',
        'status',
        'gross_amount',
        'va_number',
        'bill_key',
        'biller_code',
        'fraud_status',
        'transaction_time',
        'expiry_time',
        'paid_at',
        'attempt',
        'failure_reason',
        'raw_response',
        'raw_notification',
        'notification_hash',
        'notification_count',
        'refund_status',
        'refund_amount',
        'refund_reason',
        'refunded_at',
        'refund_response',
    ];

    protected $appends = [
        'bank_name',
        'payment_type_label',
        'status_label',
        'instructions',
        'qr_url',
        'deeplink_url',
    ];

    protected $hidden = [
        'raw_response',
        'raw_notification',
        'notification_hash',
        'attempt',
        'failure_reason',
        'notification_count',
        'fraud_status',
    ];

    protected function casts(): array
    {
        return [
            'gross_amount' => 'integer',
            'transaction_time' => 'datetime',
            'expiry_time' => 'datetime',
            'paid_at' => 'datetime',
            'raw_response' => 'array',
            'raw_notification' => 'array',
            'notification_count' => 'integer',
            'refund_amount' => 'integer',
            'refunded_at' => 'datetime',
            'refund_response' => 'array',
        ];
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function getBankNameAttribute(): string
    {
        return self::BANKS[$this->bank]['name'] ?? strtoupper((string) $this->bank);
    }

    public function getPaymentTypeLabelAttribute(): string
    {
        return self::BANKS[$this->bank]['type'] ?? (string) $this->payment_type;
    }

    public function getStatusLabelAttribute(): string
    {
        return match ($this->status) {
            self::STATUS_PENDING => 'Menunggu Pembayaran',
            self::STATUS_SETTLEMENT => 'Pembayaran Berhasil',
            self::STATUS_EXPIRE => 'Pembayaran Kedaluwarsa',
            self::STATUS_CANCEL => 'Pembayaran Dibatalkan',
            self::STATUS_DENY => 'Pembayaran Ditolak',
            self::STATUS_FAILED => 'Gagal Membuat Pembayaran',
            default => 'Status Tidak Diketahui',
        };
    }

    public function isPaid(): bool
    {
        return $this->status === self::STATUS_SETTLEMENT;
    }

    public function isPending(): bool
    {
        return $this->status === self::STATUS_PENDING;
    }

    public function isTerminal(): bool
    {
        return in_array($this->status, [
            self::STATUS_SETTLEMENT,
            self::STATUS_EXPIRE,
            self::STATUS_CANCEL,
            self::STATUS_DENY,
            self::STATUS_FAILED,
        ], true);
    }

    public function isExpired(): bool
    {
        return $this->status === self::STATUS_EXPIRE
            || ($this->expiry_time !== null && $this->expiry_time->isPast());
    }

    /**
     * Petunjuk pembayaran tanpa kredensial provider.
     *
     * @return list<string>
     */
    public function getInstructionsAttribute(): array
    {
        if ($this->bank === 'mandiri') {
            return [
                'Buka aplikasi Mandiri Online, ATM, atau payment point Mandiri.',
                'Pilih menu Bayar, lalu Bill Payment.',
                'Masukkan Biller Code dan Bill Key yang tertera.',
                'Masukkan nominal sesuai total pembayaran.',
                'Periksa data lalu selesaikan pembayaran.',
            ];
        }

        if ($this->bank === 'permata') {
            return [
                'Buka ATM Permata atau aplikasi mobile banking.',
                'Pilih Transfer ke rekening Permata Virtual Account.',
                'Masukkan nomor Virtual Account yang tertera.',
                'Masukkan nominal sesuai total pembayaran.',
                'Periksa data lalu selesaikan pembayaran.',
            ];
        }

        if ($this->bank === 'qris') {
            return [
                'Buka aplikasi pembayaran yang mendukung QRIS.',
                'Pindai kode QR yang tertera pada halaman pembayaran.',
                'Pastikan nama merchant dan nominal sesuai pesanan.',
                'Selesaikan pembayaran melalui aplikasi tersebut.',
                'Status pembayaran diperbarui setelah penyedia mengonfirmasi.',
            ];
        }

        if (in_array($this->bank, ['gopay', 'shopeepay'], true)) {
            $label = $this->bank === 'gopay' ? 'GoPay' : 'ShopeePay';

            return [
                "Buka tautan pembayaran {$label} yang tertera atau pindai kode QR-nya.",
                "Pastikan saldo {$label} mencukupi total pembayaran.",
                'Konfirmasi pembayaran di aplikasi.',
                'Kembali ke TaniMart dan periksa status pembayaran.',
            ];
        }

        return [
            'Buka aplikasi mobile banking atau ATM bank yang dipilih.',
            'Pilih menu Transfer, lalu Virtual Account.',
            'Masukkan nomor Virtual Account yang tertera.',
            'Masukkan nominal sesuai total pembayaran.',
            'Periksa data lalu selesaikan pembayaran.',
        ];
    }

    /**
     * Data pembayaran yang aman dikirim ke aplikasi pelanggan.
     *
     * @return array<string, mixed>
     */
    public function toPublicArray(): array
    {
        return [
            'id' => $this->id,
            'order_id' => $this->order_id,
            'provider' => $this->provider,
            'midtrans_order_id' => $this->midtrans_order_id,
            'midtrans_transaction_id' => $this->midtrans_transaction_id,
            'bank' => $this->bank,
            'bank_name' => $this->bank_name,
            'payment_type' => $this->payment_type,
            'payment_type_label' => self::BANKS[$this->bank]['type'] ?? $this->payment_type,
            'status' => $this->status,
            'status_label' => $this->status_label,
            'gross_amount' => $this->gross_amount,
            'va_number' => $this->va_number,
            'bill_key' => $this->bill_key,
            'biller_code' => $this->biller_code,
            'qr_url' => $this->qr_url,
            'deeplink_url' => $this->deeplink_url,
            'transaction_time' => $this->transaction_time?->toIso8601String(),
            'expiry_time' => $this->expiry_time?->toIso8601String(),
            'paid_at' => $this->paid_at?->toIso8601String(),
            'instructions' => $this->instructions,
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }

    public function getQrUrlAttribute(): ?string
    {
        $actions = is_array($this->raw_response) ? ($this->raw_response['actions'] ?? []) : [];
        if (! is_array($actions)) {
            return null;
        }
        foreach ($actions as $action) {
            if (in_array($action['name'] ?? '', ['generate-qr-code-v2', 'generate-qr-code'], true)) {
                return isset($action['url']) ? (string) $action['url'] : null;
            }
        }

        return null;
    }

    public function getDeeplinkUrlAttribute(): ?string
    {
        $actions = is_array($this->raw_response) ? ($this->raw_response['actions'] ?? []) : [];
        if (! is_array($actions)) {
            return null;
        }
        foreach ($actions as $action) {
            if (($action['name'] ?? '') === 'deeplink-redirect') {
                return isset($action['url']) ? (string) $action['url'] : null;
            }
        }

        return null;
    }
}
