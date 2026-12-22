<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class UserAddress extends Model
{
    protected $fillable = [
        'user_id',
        'label',
        'alamat',
        'latitude',
        'longitude',
        'village',
        'district',
        'city',
        'province',
        'postal_code',
        'destination_id',
        'destination_label',
    ];

    protected $casts = [
        'latitude' => 'float',
        'longitude' => 'float',
        'destination_id' => 'integer',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
