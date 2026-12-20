<?php

namespace App\Models;

use App\Traits\HandleImageStorage;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use App\Models\Category;
use App\Models\ProductImage;
use App\Models\OrderItem;
use App\Models\Cart;

class Product extends Model
{
    use HasFactory, HandleImageStorage;

    protected $appends = [
        'gambar_url',
        'image_url',
        'harga_akhir',
        'is_promo',
        'is_kenaikan_harga',
        'rating_rata_rata',
        'jumlah_rating',
    ];

    protected $hidden = [
        'ratings_count',
        'ratings_avg_rating',
    ];

    // Melindungi kolom id agar tidak bisa diisi sembarang, sisanya mass-assignable
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'harga' => 'integer',
            'harga_diskon' => 'integer',
            'stok' => 'integer',
            'berat_gram' => 'integer',
            'category_id' => 'integer',
            'tersedia' => 'boolean',
            'mudah_rusak' => 'boolean',
            'gambar' => 'string',
            'promo_mulai' => 'datetime',
            'promo_selesai' => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        static::saving(function (Product $product) {
            if ($product->stok < 0) {
                $product->stok = 0;
            }

            if ($product->stok <= 0) {
                $product->tersedia = false;
            }

            if (empty($product->category_id) && ! empty($product->kategori)) {
                $category = Category::where('nama_kategori', $product->kategori)->first();
                if ($category) {
                    $product->category_id = $category->id;
                }
            }
        });

        static::deleted(function (Product $product) {
            $product->deleteImage($product->gambar);
        });
    }

    public function getIsPromoAttribute(): bool
    {
        $diskon = $this->harga_diskon;
        if ($diskon === null || $diskon <= 0 || $diskon >= $this->harga) {
            return false;
        }

        $now = now();
        if ($this->promo_mulai && $now->lt($this->promo_mulai)) {
            return false;
        }
        if ($this->promo_selesai && $now->gt($this->promo_selesai)) {
            return false;
        }

        return true;
    }

    public function getHargaAkhirAttribute(): int
    {
        if ($this->getIsPromoAttribute()) {
            return (int) $this->harga_diskon;
        }
        if ($this->isPeakPricingActive()) {
            return (int) round((int) $this->harga * 1.1);
        }
        return (int) $this->harga;
    }

    /**
     * Harga naik otomatis 10% saat jam sibuk (18.00-21.00) atau akhir pekan.
     * Promo yang aktif selalu diprioritaskan dan mengunci harga promo.
     */
    public function isPeakPricingActive(?\Illuminate\Support\Carbon $at = null): bool
    {
        if ($this->getIsPromoAttribute()) {
            return false;
        }

        $at ??= now();
        $hour = (int) $at->format('H');

        return $hour >= 18 && $hour < 21 || $at->isWeekend();
    }

    public function getIsKenaikanHargaAttribute(): bool
    {
        return $this->isPeakPricingActive();
    }

    /**
     * Rata-rata rating pelanggan (skala 1-5, satu angka desimal).
     */
    public function getRatingRataRataAttribute(): float
    {
        if (array_key_exists('ratings_avg_rating', $this->attributes)) {
            return round((float) ($this->attributes['ratings_avg_rating'] ?? 0), 1);
        }

        if ($this->relationLoaded('ratings')) {
            return round((float) ($this->ratings->avg('rating') ?? 0), 1);
        }

        return round((float) ($this->ratings()->avg('rating') ?? 0), 1);
    }

    public function getJumlahRatingAttribute(): int
    {
        if (array_key_exists('ratings_count', $this->attributes)) {
            return (int) $this->attributes['ratings_count'];
        }

        if ($this->relationLoaded('ratings')) {
            return $this->ratings->count();
        }

        return $this->ratings()->count();
    }

    public function getGambarUrlAttribute(): ?string
    {
        if (! $this->gambar) {
            return null;
        }

        if (Str::startsWith($this->gambar, ['http://', 'https://'])) {
            return $this->gambar;
        }

        return Storage::disk('public')->url($this->gambar);
    }

    public function getImageUrlAttribute(): ?string
    {
        return $this->getGambarUrlAttribute();
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    public function productImages(): HasMany
    {
        return $this->hasMany(ProductImage::class)->orderBy('sort_order', 'asc');
    }

    public function orderItems(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function orderDetails(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function carts(): HasMany
    {
        return $this->hasMany(Cart::class);
    }

    public function ratings(): HasMany
    {
        return $this->hasMany(ProductRating::class);
    }

    /**
     * Scope untuk produk yang siap dibeli (tersedia dan memiliki stok).
     */
    public function scopeTersedia($query)
    {
        return $query->where('tersedia', true)->where('stok', '>', 0);
    }

    /**
     * Scope untuk produk yang tergolong mudah rusak (perishable).
     */
    public function scopeMudahRusak($query)
    {
        return $query->where('mudah_rusak', true);
    }
}
