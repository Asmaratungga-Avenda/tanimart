<?php

namespace App\Services;

use App\Models\Order;

class DeliveryTrackingService
{
    /**
     * The caller must load the order with a row lock inside a transaction.
     *
     * @return array<string, mixed>
     */
    public function snapshot(Order $order): array
    {
        $durationSeconds = max(1, (int) config('delivery.seconds', 5));
        $startedAt = $order->dikirim_at;
        $estimatedArrivalAt = $startedAt->copy()->addSeconds($durationSeconds);
        $elapsedSeconds = max(0, now()->getTimestamp() - $startedAt->getTimestamp());
        $fraction = min(1, $elapsedSeconds / $durationSeconds);

        if ($order->status === 'dikirim' && $elapsedSeconds >= $durationSeconds) {
            if ($order->canTransitionTo('tiba')) {
                $order->status = 'tiba';
                $order->tiba_at = $estimatedArrivalAt;
                $order->save();
            }
        }

        $originLatitude = (float) config('shipping.origin.latitude');
        $originLongitude = (float) config('shipping.origin.longitude');
        $destinationLatitude = (float) $order->latitude;
        $destinationLongitude = (float) $order->longitude;
        $hasArrived = in_array($order->status, ['tiba', 'selesai'], true);
        $progress = $hasArrived ? 1.0 : $fraction;

        return [
            'order_id' => $order->id,
            'status' => $order->status,
            'origin' => [
                'label' => config('shipping.origin.label'),
                'latitude' => $originLatitude,
                'longitude' => $originLongitude,
            ],
            'destination' => [
                'label' => $order->alamat_penerima,
                'latitude' => $destinationLatitude,
                'longitude' => $destinationLongitude,
            ],
            'current_position' => [
                'latitude' => $originLatitude + (($destinationLatitude - $originLatitude) * $progress),
                'longitude' => $originLongitude + (($destinationLongitude - $originLongitude) * $progress),
            ],
            'progress_percentage' => round($progress * 100, 2),
            'estimated_remaining_seconds' => $hasArrived
                ? 0
                : max(0, $durationSeconds - $elapsedSeconds),
            'started_at' => $startedAt->toIso8601String(),
            'estimated_arrival_at' => $estimatedArrivalAt->toIso8601String(),
            'is_simulation' => true,
        ];
    }
}
