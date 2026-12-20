<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AppNotification extends Model
{
    protected $table = 'app_notifications';

    protected $fillable = [
        'user_id',
        'title',
        'message',
        'type',
        'reference_id',
        'is_read',
    ];

    protected function casts(): array
    {
        return [
            'user_id' => 'integer',
            'reference_id' => 'integer',
            'is_read' => 'boolean',
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function toApiArray(): array
    {
        return [
            'id' => $this->id,
            'title' => $this->title,
            'message' => $this->message,
            'type' => $this->type,
            'reference_id' => $this->reference_id,
            'is_read' => (bool) $this->is_read,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }

    /**
     * Menyimpan notifikasi in-app untuk pelanggan yang masih ada.
     *
     * @param  array<string, mixed>  $attributes
     */
    public static function notifyUser(int $userId, string $title, string $message, string $type = 'order', ?int $referenceId = null): ?self
    {
        if ($userId <= 0 || ! \App\Models\User::whereKey($userId)->exists()) {
            return null;
        }

        return self::create([
            'user_id' => $userId,
            'title' => $title,
            'message' => $message,
            'type' => $type,
            'reference_id' => $referenceId,
        ]);
    }
}
