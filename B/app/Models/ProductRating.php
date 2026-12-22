<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ProductRating extends Model
{
    protected $fillable = [
        'product_id',
        'user_id',
        'rating',
        'ulasan',
        'balasan_admin',
        'dibalas_at',
        'dibalas_oleh',
    ];

    protected function casts(): array
    {
        return [
            'product_id' => 'integer',
            'user_id' => 'integer',
            'rating' => 'integer',
            'dibalas_at' => 'datetime',
            'dibalas_oleh' => 'integer',
        ];
    }

    public function dibalasOleh(): BelongsTo
    {
        return $this->belongsTo(User::class, 'dibalas_oleh');
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
