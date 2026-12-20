<?php

namespace App\Http\Controllers;

use App\Services\MidtransService;
use App\Services\PaymentService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

class MidtransNotificationController extends Controller
{
    public function __construct(
        private readonly MidtransService $midtrans,
        private readonly PaymentService $payments,
    ) {}

    public function handle(Request $request)
    {
        $payload = $request->json()->all();
        if (! is_array($payload) || $payload === []) {
            return response()->json([
                'status' => 'gagal',
                'message' => 'Payload notifikasi tidak valid.',
            ], 400);
        }

        if (! $this->midtrans->verifySignature($payload) || ! $this->midtrans->verifyMerchant($payload)) {
            return response()->json([
                'status' => 'gagal',
                'message' => 'Signature notifikasi tidak valid.',
            ], 403);
        }

        try {
            $result = $this->payments->handleNotification($payload);
        } catch (\Throwable $e) {
            Log::warning('Notifikasi Midtrans gagal diproses.', [
                'exception' => $e::class,
                'message' => $e->getMessage(),
            ]);

            return response()->json([
                'status' => 'gagal',
                'message' => 'Notifikasi belum dapat diproses.',
            ], 500);
        }

        if (! $result['handled']) {
            Log::info('Notifikasi Midtrans diabaikan.', ['reason' => $result['reason']]);
        }

        return response()->json([
            'status' => 'sukses',
            'message' => 'Notifikasi diterima.',
        ]);
    }
}
