<?php

namespace App\Models;

use Carbon\Carbon;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class Order extends Model
{
    use SoftDeletes;

    public const CANCELLATION_REASONS = [
        'salah_pilih_produk' => 'Salah memilih produk',
        'ubah_jumlah' => 'Saya ingin mengubah jumlah pesanan',
        'ubah_alamat' => 'Saya ingin mengubah alamat pengiriman',
        'ubah_metode_pembayaran' => 'Saya ingin mengubah metode pembayaran',
        'pesanan_lama' => 'Pesanan terlalu lama diproses',
        'harga_lebih_murah' => 'Saya menemukan harga yang lebih murah',
        'tidak_jadi_beli' => 'Saya tidak jadi membeli',
        'lainnya' => 'Alasan lainnya',
    ];

    public const CANCELLATION_ELIGIBLE_STATUSES = [
        'menunggu_pembayaran',
        'menunggu_konfirmasi',
        'dibayar',
        'diproses',
    ];

    public const TRACKING_STEPS = [
        ['key' => 'created', 'title' => 'Pesanan Dibuat', 'description' => 'Pesanan berhasil dibuat.'],
        ['key' => 'paid', 'title' => 'Pembayaran Dikonfirmasi', 'description' => 'Pembayaran pesanan telah dikonfirmasi.'],
        ['key' => 'processed', 'title' => 'Pesanan Diproses', 'description' => 'Penjual mulai menyiapkan pesanan.'],
        ['key' => 'packed', 'title' => 'Pesanan Dikemas', 'description' => 'Pesanan telah dikemas dan siap dikirim.'],
        ['key' => 'shipped', 'title' => 'Diserahkan ke Kurir', 'description' => 'Pesanan telah diserahkan kepada kurir.'],
        ['key' => 'in_transit', 'title' => 'Dalam Perjalanan', 'description' => 'Pesanan sedang dalam perjalanan menuju alamat tujuan.'],
        ['key' => 'arrived', 'title' => 'Pesanan Tiba', 'description' => 'Pesanan telah tiba di alamat tujuan.'],
        ['key' => 'completed', 'title' => 'Pesanan Selesai', 'description' => 'Pesanan telah diterima oleh pelanggan.'],
    ];

    private const STATUS_HISTORY_META = [
        'menunggu_pembayaran' => [
            'step' => 'created',
            'title' => 'Pesanan Dibuat',
            'description' => 'Pesanan berhasil dibuat dan menunggu pembayaran.',
        ],
        'menunggu_konfirmasi' => [
            'step' => 'payment_submitted',
            'title' => 'Konfirmasi Pembayaran Diajukan',
            'description' => 'Pembayaran dikonfirmasi dan menunggu verifikasi toko.',
        ],
        'dibayar' => [
            'step' => 'paid',
            'title' => 'Pembayaran Dikonfirmasi',
            'description' => 'Pembayaran pesanan telah dikonfirmasi.',
        ],
        'diproses' => [
            'step' => 'processing',
            'title' => 'Pesanan Diproses',
            'description' => 'Pesanan sedang disiapkan oleh penjual.',
        ],
        'dikirim' => [
            'step' => 'shipped',
            'title' => 'Diserahkan ke Kurir',
            'description' => 'Pesanan telah diserahkan kepada kurir.',
        ],
        'tiba' => [
            'step' => 'arrived',
            'title' => 'Pesanan Tiba',
            'description' => 'Pesanan telah tiba di alamat tujuan.',
        ],
        'selesai' => [
            'step' => 'completed',
            'title' => 'Pesanan Selesai',
            'description' => 'Pesanan telah diterima dan diselesaikan.',
        ],
        'dibatalkan' => [
            'step' => 'cancelled',
            'title' => 'Pesanan Dibatalkan',
            'description' => 'Pesanan telah dibatalkan.',
        ],
        'cancellation_requested' => [
            'step' => 'cancellation_requested',
            'title' => 'Permintaan Pembatalan Diajukan',
            'description' => 'Permintaan pembatalan menunggu persetujuan admin.',
        ],
    ];

    protected $appends = [
        'nomor_pesanan',
    ];

    public function getNomorPesananAttribute(): string
    {
        return '#TRX'.str_pad((string) $this->id, 10, '0', STR_PAD_LEFT);
    }

    protected $hidden = [
        'idempotency_key',
        'idempotency_request_hash',
    ];

    protected $fillable = [
        'customer_id',
        'pelanggan_id',
        'nama_penerima',
        'alamat_penerima',
        'latitude',
        'longitude',
        'accuracy',
        'kurir_id',
        'payment_method_id',
        'cancellation_reason',
        'cancellation_reason_code',
        'cancellation_reason_other',
        'cancellation_previous_status',
        'cancellation_requested_at',
        'cancellation_admin_approved_at',
        'cancellation_user_confirmed_at',
        'cancellation_rejected_reason',
        'cancellation_rejected_by',
        'cancellation_history',
        'cancellation_refund_status',
        'cancellation_refunded_at',
        'stock_restored_at',
        'subtotal',
        'ongkir',
        'total_harga',
        'status',
        'payment_status',
        'tanggal_pengantaran',
        'slot_pengantaran',
        'tanggal_antar',
        'dikirim_at',
        'packed_at',
        'tracking_number',
        'shipping_note',
        'tiba_at',
        'selesai_at',
        'idempotency_key',
        'idempotency_request_hash',
    ];

    protected function casts(): array
    {
        return [
            'subtotal' => 'integer',
            'ongkir' => 'integer',
            'total_harga' => 'integer',
            'latitude' => 'float',
            'longitude' => 'float',
            'accuracy' => 'float',
            'tanggal_antar' => 'date:Y-m-d',
            'dikirim_at' => 'datetime',
            'packed_at' => 'datetime',
            'tiba_at' => 'datetime',
            'selesai_at' => 'datetime',
            'cancellation_requested_at' => 'datetime',
            'cancellation_admin_approved_at' => 'datetime',
            'cancellation_user_confirmed_at' => 'datetime',
            'cancellation_refunded_at' => 'datetime',
            'stock_restored_at' => 'datetime',
            'cancellation_history' => 'array',
            'payment_status' => 'string',
        ];
    }

    protected static function booted(): void
    {
        static::created(function (Order $order): void {
            $meta = self::STATUS_HISTORY_META[$order->status] ?? null;
            if ($meta !== null) {
                $order->recordStatusHistory(
                    $meta['step'],
                    $order->status,
                    $meta['title'],
                    $meta['description'],
                    $order->created_at ?? now(),
                );
            }
        });

        static::deleting(function (Order $order) {
            if ($order->isForceDeleting()) {
                $order->documentations()->get()->each->delete();
            }
        });

        static::updating(function (Order $order): void {
            if (! $order->isDirty('status')) {
                return;
            }

            $oldStatus = (string) $order->getOriginal('status');
            $newStatus = (string) $order->status;

            // Stok dikembalikan tepat satu kali, hanya saat pembatalan benar-benar selesai.
            if ($newStatus === 'dibatalkan' && $oldStatus !== 'dibatalkan' && $order->stock_restored_at === null) {
                $items = $order->items()->get();
                foreach ($items as $item) {
                    $product = Product::whereKey($item->product_id)->lockForUpdate()->first();
                    if (! $product) {
                        continue;
                    }
                    $product->stok = (int) $product->stok + (int) $item->quantity;
                    if ($product->stok > 0) {
                        $product->tersedia = true;
                    }
                    $product->save();
                }
                $order->stock_restored_at = now();
            }
        });

        static::updated(function (Order $order): void {
            if ($order->wasChanged('status')) {
                $newStatus = (string) $order->status;
                $meta = self::STATUS_HISTORY_META[$newStatus] ?? null;
                if ($meta !== null) {
                    $occurredAt = match ($newStatus) {
                        'dikirim' => $order->dikirim_at,
                        'tiba' => $order->tiba_at,
                        'selesai' => $order->selesai_at,
                        default => now(),
                    };
                    $order->recordStatusHistory(
                        $meta['step'],
                        $newStatus,
                        $meta['title'],
                        $meta['description'],
                        $occurredAt ?? now(),
                    );
                }

                self::notifyStatusChange($order, $newStatus);
            }

            if ($order->wasChanged('packed_at') && $order->packed_at !== null
                && $order->statusHistories()->where('step', 'packed')->doesntExist()) {
                $order->recordStatusHistory(
                    'packed',
                    (string) $order->status,
                    'Pesanan Dikemas',
                    'Pesanan telah dikemas dan siap diserahkan kepada kurir.',
                    $order->packed_at,
                );
            }
        });
    }

    private static function notifyStatusChange(Order $order, string $status): void
    {
        $userId = (int) ($order->customer_id ?? 0);
        if ($userId <= 0) {
            return;
        }

        $number = $order->nomor_pesanan;
        $messages = [
            'dibayar' => ['Pembayaran Dikonfirmasi', "Pembayaran pesanan {$number} telah dikonfirmasi.", 'payment'],
            'diproses' => ['Pesanan Diproses', "Pesanan {$number} sedang diproses oleh penjual.", 'order'],
            'dikirim' => ['Pesanan Dikirim', "Pesanan {$number} telah diserahkan kepada kurir.", 'order'],
            'tiba' => ['Pesanan Tiba', "Pesanan {$number} telah tiba di alamat tujuan.", 'order'],
            'selesai' => ['Pesanan Selesai', "Pesanan {$number} telah selesai. Terima kasih telah berbelanja di TaniMart.", 'order'],
        ];

        if (isset($messages[$status])) {
            AppNotification::notifyUser(
                $userId,
                $messages[$status][0],
                $messages[$status][1],
                $messages[$status][2],
                $order->id,
            );
        }
    }

    public function recordStatusHistory(
        string $step,
        string $status,
        string $title,
        ?string $description = null,
        ?Carbon $occurredAt = null,
        string $source = 'system',
        ?string $note = null,
    ): OrderStatusHistory {
        return $this->statusHistories()->create([
            'status' => $status,
            'step' => $step,
            'title' => $title,
            'description' => $description,
            'note' => $note,
            'tracking_number' => $this->tracking_number,
            'source' => $source,
            'occurred_at' => $occurredAt ?? now(),
        ]);
    }

    public function isCancellationEligible(): bool
    {
        return in_array($this->status, self::CANCELLATION_ELIGIBLE_STATUSES, true);
    }

    public function isPaid(): bool
    {
        return $this->payment_status === 'lunas'
            || $this->payments()->where('status', PaymentTransaction::STATUS_SETTLEMENT)->exists();
    }

    /**
     * Lini masa pelacakan berdasarkan status dan riwayat nyata di backend.
     *
     * @return list<array<string, mixed>>
     */
    public function trackingTimeline(): array
    {
        $history = $this->statusHistories()->orderBy('occurred_at')->orderBy('id')->get();

        $historyAt = function (array $steps, array $statuses = []) use ($history): ?Carbon {
            $event = $history->first(function (OrderStatusHistory $item) use ($steps, $statuses): bool {
                return in_array($item->step, $steps, true) || in_array($item->status, $statuses, true);
            });

            return $event?->occurred_at;
        };

        $paidTransaction = $this->payments()
            ->where('status', PaymentTransaction::STATUS_SETTLEMENT)
            ->latest('id')
            ->first();

        $occurredAt = [
            'created' => $this->created_at,
            'paid' => $historyAt(['paid'], ['dibayar']) ?? $paidTransaction?->paid_at,
            'processed' => $historyAt(['processing'], ['diproses']),
            'packed' => $this->packed_at ?? $historyAt(['packed']),
            'shipped' => $this->dikirim_at ?? $historyAt(['shipped'], ['dikirim']),
            'in_transit' => in_array($this->status, ['tiba', 'selesai'], true)
                ? ($this->tiba_at ?? $historyAt(['arrived'], ['tiba']))
                : null,
            'arrived' => $this->tiba_at ?? $historyAt(['arrived'], ['tiba']),
            'completed' => $this->selesai_at ?? $historyAt(['completed'], ['selesai']),
        ];

        $historyKeys = [
            'paid' => $historyAt(['paid'], ['dibayar']) !== null,
            'processed' => $historyAt(['processing'], ['diproses']) !== null,
            'packed' => $this->packed_at !== null || $historyAt(['packed']) !== null,
            'shipped' => $this->dikirim_at !== null || $historyAt(['shipped'], ['dikirim']) !== null,
            'arrived' => $this->tiba_at !== null || $historyAt(['arrived'], ['tiba']) !== null,
            'completed' => $this->selesai_at !== null || $historyAt(['completed'], ['selesai']) !== null,
        ];

        $rank = $this->statusRank();
        $timeline = [];

        if ($this->status === 'dibatalkan') {
            foreach (self::TRACKING_STEPS as $definition) {
                $key = $definition['key'];
                if ($key === 'created') {
                    $timeline[] = $this->timelineEntry($definition, 'done', $occurredAt[$key]);

                    continue;
                }
                $happened = $historyKeys[$key] ?? false;
                if ($happened) {
                    $timeline[] = $this->timelineEntry($definition, 'done', $occurredAt[$key] ?? null);
                }
            }

            $cancellationEvents = $history->filter(function (OrderStatusHistory $item): bool {
                return in_array($item->status, ['cancellation_requested', 'dibatalkan'], true);
            })->values();

            foreach ($cancellationEvents as $index => $event) {
                $timeline[] = [
                    'key' => $event->step,
                    'title' => $event->title,
                    'description' => $event->description,
                    'status' => $index === $cancellationEvents->count() - 1 ? 'active' : 'done',
                    'occurred_at' => $event->occurred_at?->toIso8601String(),
                ];
            }

            return $timeline;
        }

        $currentKey = match ($this->status) {
            'menunggu_pembayaran', 'menunggu_konfirmasi' => 'created',
            'dibayar' => 'paid',
            'diproses' => 'processed',
            'dikirim' => 'shipped',
            'tiba' => 'arrived',
            'selesai' => 'completed',
            default => 'created',
        };
        $currentIndex = collect(self::TRACKING_STEPS)->search(fn (array $step): bool => $step['key'] === $currentKey);

        foreach (self::TRACKING_STEPS as $index => $definition) {
            $key = $definition['key'];
            $happened = match ($key) {
                'created' => $this->created_at !== null,
                'paid' => $historyKeys['paid'] ?? false,
                'processed' => $historyKeys['processed'] ?? false,
                'packed' => $historyKeys['packed'] ?? false,
                'shipped' => $historyKeys['shipped'] ?? false,
                'in_transit' => in_array($this->status, ['tiba', 'selesai'], true),
                'arrived' => $historyKeys['arrived'] ?? false,
                'completed' => $historyKeys['completed'] ?? false,
            };

            if ($index === $currentIndex) {
                $timeline[] = $this->timelineEntry($definition, 'active', $occurredAt[$key] ?? null);
            } elseif ($happened) {
                $timeline[] = $this->timelineEntry($definition, 'done', $occurredAt[$key] ?? null);
            } else {
                $timeline[] = $this->timelineEntry($definition, 'upcoming', null);
            }
        }

        return $timeline;
    }

    /**
     * @param  array{key: string, title: string, description: string}  $definition
     * @return array<string, mixed>
     */
    private function timelineEntry(array $definition, string $status, ?Carbon $occurredAt): array
    {
        return [
            'key' => $definition['key'],
            'title' => $definition['title'],
            'description' => $definition['description'],
            'status' => $status,
            'occurred_at' => $occurredAt?->toIso8601String(),
        ];
    }

    private function statusRank(): int
    {
        return match ($this->status) {
            'menunggu_pembayaran' => 0,
            'menunggu_konfirmasi' => 1,
            'dibayar' => 2,
            'diproses' => 3,
            'dikirim' => 4,
            'tiba' => 5,
            'selesai' => 6,
            default => -1,
        };
    }

    public function courier(): BelongsTo
    {
        return $this->belongsTo(Courier::class, 'kurir_id')->withTrashed();
    }

    public function kurir(): BelongsTo
    {
        return $this->belongsTo(Courier::class, 'kurir_id')->withTrashed();
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function paymentMethod(): BelongsTo
    {
        return $this->belongsTo(PaymentMethod::class);
    }

    public function metodePembayaran(): BelongsTo
    {
        return $this->belongsTo(PaymentMethod::class);
    }

    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function documentations(): HasMany
    {
        return $this->hasMany(OrderDocumentation::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(PaymentTransaction::class)->latest('id');
    }

    public function latestPayment(): HasOne
    {
        return $this->hasOne(PaymentTransaction::class)->latestOfMany();
    }

    public function statusHistories(): HasMany
    {
        return $this->hasMany(OrderStatusHistory::class, 'order_id')->orderBy('occurred_at')->orderBy('id');
    }

    public function canTransitionTo(string $status): bool
    {
        $transitions = [
            'menunggu_pembayaran' => ['menunggu_konfirmasi', 'dibatalkan'],
            'menunggu_konfirmasi' => ['dibayar', 'dibatalkan'],
            'dibayar' => ['diproses'],
            'diproses' => ['dikirim'],
            'dikirim' => ['tiba', 'selesai'],
            'tiba' => ['selesai'],
            'selesai' => [],
            'dibatalkan' => [],
            'cancellation_requested' => [],
        ];

        return in_array($status, $transitions[$this->status] ?? [], true);
    }

    public function orderItems(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }
}
