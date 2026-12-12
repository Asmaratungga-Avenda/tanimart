<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Courier extends Model
{
    use SoftDeletes;

    public const TIPE_INTERNAL = 'internal';

    public const TIPE_EXTERNAL = 'external';

    protected $fillable = [
        'nama',
        'kode',
        'tipe',
        'wilayah',
        'tarif',
        'aktif',
    ];

    protected function casts(): array
    {
        return [
            'tarif' => 'integer',
            'aktif' => 'boolean',
        ];
    }

    protected static function booted(): void
    {
        static::saving(function (Courier $courier): void {
            if (filled($courier->kode)) {
                $courier->tipe = self::TIPE_EXTERNAL;
            } elseif (blank($courier->tipe)) {
                $courier->tipe = self::TIPE_INTERNAL;
            }
        });
    }

    public function isExternal(): bool
    {
        return $this->tipe === self::TIPE_EXTERNAL || filled($this->kode);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class, 'kurir_id');
    }
}
