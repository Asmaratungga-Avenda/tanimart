<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class OrderStatusHistory extends Model
{
    protected $table = 'order_status_histories';

    protected $fillable = [
        'order_id',
        'status',
        'step',
        'title',
        'description',
        'note',
        'tracking_number',
        'source',
        'occurred_at',
    ];

    protected function casts(): array
    {
        return [
            'order_id' => 'integer',
            'occurred_at' => 'datetime',
        ];
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    /**
     * @return array<string, mixed>
     */
    public function toApiArray(): array
    {
        return [
            'id' => $this->id,
            'status' => $this->status,
            'step' => $this->step,
            'title' => $this->title,
            'description' => $this->description,
            'note' => $this->note,
            'tracking_number' => $this->tracking_number,
            'source' => $this->source,
            'occurred_at' => $this->occurred_at?->toIso8601String(),
        ];
    }
}
