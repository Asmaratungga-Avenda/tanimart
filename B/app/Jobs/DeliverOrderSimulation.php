<?php

namespace App\Jobs;

use App\Models\Order;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class DeliverOrderSimulation implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public int $orderId;

    public function __construct(int $orderId)
    {
        $this->orderId = $orderId;
    }

    public function handle(): void
    {
        if (! config('delivery.enabled', true)) {
            Log::info('DeliverOrderSimulation: delivery simulation is disabled, skipping auto arrival', [
                'order_id' => $this->orderId,
            ]);
            return;
        }

        DB::transaction(function (): void {
            $order = Order::whereKey($this->orderId)->lockForUpdate()->first();

            if (! $order) {
                Log::warning('DeliverOrderSimulation: order not found', ['order_id' => $this->orderId]);
                return;
            }

            if ($order->status !== 'dikirim') {
                Log::info('DeliverOrderSimulation: order tidak dalam status dikirim, dilewati', [
                    'order_id' => $this->orderId,
                    'status' => $order->status,
                ]);
                return;
            }

            if ($order->dikirim_at === null) {
                Log::warning('DeliverOrderSimulation: waktu mulai pengiriman tidak tersedia', [
                    'order_id' => $this->orderId,
                ]);
                return;
            }

            $durationSeconds = max(1, (int) config('delivery.seconds', 5));
            $estimatedArrivalAt = $order->dikirim_at->copy()->addSeconds($durationSeconds);
            if (now()->lt($estimatedArrivalAt)) {
                Log::info('DeliverOrderSimulation: durasi pengiriman belum selesai', [
                    'order_id' => $this->orderId,
                ]);
                return;
            }

            if (! $order->canTransitionTo('tiba')) {
                return;
            }

            $order->status = 'tiba';
            $order->tiba_at = $order->tiba_at ?? $estimatedArrivalAt;
            $order->save();

            Log::info('DeliverOrderSimulation: order berubah menjadi tiba', [
                'order_id' => $this->orderId,
            ]);
        });
    }
}
