<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class Order extends Model
{
    use SoftDeletes;
    protected $appends = [
        'nomor_pesanan',
    ];

    public function getNomorPesananAttribute(): string
    {
        return '#TRX' . str_pad($this->id, 10, '0', STR_PAD_LEFT);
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
        'cancellation_requested_at',
        'cancellation_admin_approved_at',
        'cancellation_user_confirmed_at',
        'cancellation_rejected_reason',
        'cancellation_rejected_by',
        'cancellation_history',
        'subtotal',
        'ongkir',
        'total_harga',
        'status',
        'payment_status',
        'tanggal_pengantaran',
        'slot_pengantaran',
        'tanggal_antar',
        'dikirim_at',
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
            'tiba_at' => 'datetime',
            'selesai_at' => 'datetime',
            'cancellation_requested_at' => 'datetime',
            'cancellation_admin_approved_at' => 'datetime',
            'cancellation_user_confirmed_at' => 'datetime',
            'cancellation_history' => 'array',
            'payment_status' => 'string',
        ];
    }

    protected static function booted(): void
    {
        static::deleting(function (Order $order) {
            if ($order->isForceDeleting()) {
                $order->documentations()->get()->each->delete();
            }
        });

        static::updating(function (Order $order) {
            if ($order->isDirty('status')) {
                $oldStatus = $order->getOriginal('status');
                $newStatus = $order->status;

                if ($newStatus === 'dibatalkan' && $oldStatus !== 'dibatalkan') {
                    foreach ($order->items as $item) {
                        $product = $item->product;
                        if ($product) {
                            $product->increment('stok', $item->quantity);
                            if ($product->stok > 0 && ! $product->tersedia) {
                                $product->tersedia = true;
                                $product->save();
                            }
                        }
                    }
                }
            }
        });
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
        ];

        return in_array($status, $transitions[$this->status] ?? [], true);
    }

    public function orderItems(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }
}
