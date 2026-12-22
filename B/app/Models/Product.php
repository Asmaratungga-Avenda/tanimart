<?php

namespace App\Models;

use App\Traits\HandleImageStorage;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Schema;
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
        'image_path',
        'resolved_image_path',
        'rating_rata_rata',
        'jumlah_rating',
    ];

    protected $hidden = [
        'ratings_count',
        'ratings_avg_rating',
    ];

    // Melindungi kolom id agar tidak bisa diisi sembarang, sisanya mass-assignable
    protected $fillable = [
        'nama',
        'harga',
        'harga_diskon',
        'promo_mulai',
        'promo_selesai',
        'kategori',
        'category_id',
        'image_path',
        'stok',
        'tersedia',
        'deskripsi',
        'satuan_jual',
        'berat_gram',
        'mudah_rusak',
        'gambar',
    ];

    protected function casts(): array
    {
        return [
            'harga' => 'integer',
            'stok' => 'integer',
            'berat_gram' => 'integer',
            'category_id' => 'integer',
            'tersedia' => 'boolean',
            'mudah_rusak' => 'boolean',
            'gambar' => 'string',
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

    /**
     * Rata-rata rating pelanggan (skala 1-5, satu angka desimal).
     */
    public function getRatingRataRataAttribute(): float
    {
        if (! Schema::hasTable('product_ratings')) {
            return 0.0;
        }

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
        if (! Schema::hasTable('product_ratings')) {
            return 0;
        }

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

    public function getImagePathAttribute($value): ?string
    {
        $path = is_string($value) ? trim($value) : '';

        if ($path === '') {
            $legacy = $this->attributes['gambar'] ?? null;
            $path = is_string($legacy) ? trim($legacy) : '';
        }

        return $path === '' ? null : str_replace('\\', '/', $path);
    }

    public function getResolvedImagePathAttribute(): ?string
    {
        return $this->image_path;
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
