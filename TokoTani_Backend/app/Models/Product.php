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

    protected $appends = ['gambar_url', 'image_url'];

    // Melindungi kolom id agar tidak bisa diisi sembarang, sisanya mass-assignable
    protected $guarded = ['id'];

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
