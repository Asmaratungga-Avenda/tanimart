<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Appends;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Storage;
use Throwable;

#[Appends(['file_url'])]
#[Fillable([
    'order_id',
    'user_id',
    'disk',
    'path',
    'original_filename',
    'mime_type',
    'file_size',
    'description',
])]
#[Hidden(['disk', 'path'])]
class OrderDocumentation extends Model
{
    protected function casts(): array
    {
        return [
            'order_id' => 'integer',
            'user_id' => 'integer',
            'file_size' => 'integer',
        ];
    }

    protected static function booted(): void
    {
        static::deleting(function (OrderDocumentation $documentation) {
            try {
                $disk = Storage::disk($documentation->disk ?: 'local');

                if ($disk->exists($documentation->path)) {
                    $disk->delete($documentation->path);
                }
            } catch (Throwable $e) {
                report($e);
            }
        });
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function uploader(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function getFileUrlAttribute(): string
    {
        return url("/api/pesanan/{$this->order_id}/dokumentasi/{$this->id}/file");
    }
}
