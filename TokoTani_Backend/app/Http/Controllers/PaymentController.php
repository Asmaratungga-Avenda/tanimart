<?php

namespace App\Http\Controllers;

use App\Exceptions\MidtransException;
use App\Models\Order;
use App\Models\PaymentTransaction;
use App\Services\MidtransService;
use App\Services\PaymentService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;

class PaymentController extends Controller
{
    public function __construct(
        private readonly MidtransService $midtrans,
        private readonly PaymentService $payments,
    ) {}

    public function banks()
    {
        return $this->jsonResponse(
            'sukses',
            200,
            'Daftar bank pembayaran berhasil diambil',
            [
                'configured' => $this->midtrans->isConfigured(),
                'banks' => $this->midtrans->banks(),
            ]
        );
    }

    public function start(Request $request, $id)
    {
        $order = Order::find($id);
        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }
        if (! $this->owns($request, $order)) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        $validator = Validator::make($request->all(), [
            'bank' => ['required', 'string', Rule::in(array_keys(PaymentTransaction::BANKS))],
        ]);
        if ($validator->fails()) {
            return $this->jsonResponse('gagal', 422, 'Validasi gagal', null, $validator->errors());
        }

        try {
            $payment = $this->payments->initiate($order, $validator->validated()['bank']);
        } catch (MidtransException $e) {
            return $this->midtransError($e);
        }

        return $this->jsonResponse(
            'sukses',
            201,
            'Instruksi pembayaran berhasil dibuat.',
            ['payment' => $payment->toPublicArray()]
        );
    }

    public function show(Request $request, $id)
    {
        $order = Order::find($id);
        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }
        if (! $this->owns($request, $order)) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Data pembayaran berhasil diambil',
            [
                'payment' => $this->payments->latest($order)?->toPublicArray(),
                'history' => $this->payments->history($order)
                    ->map(fn ($payment) => $payment->toPublicArray())
                    ->values()
                    ->all(),
            ]
        );
    }

    public function refresh(Request $request, $id)
    {
        $order = Order::find($id);
        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }
        if (! $this->owns($request, $order)) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        try {
            $this->payments->refresh($order);
        } catch (MidtransException $e) {
            return $this->midtransError($e);
        }

        return $this->show($request, $id);
    }

    public function history(Request $request, $id)
    {
        $order = Order::find($id);
        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }
        if (! $this->owns($request, $order)) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Riwayat pembayaran berhasil diambil',
            $this->payments->history($order)
                ->map(fn ($payment) => $payment->toPublicArray())
                ->values()
                ->all()
        );
    }

    private function owns(Request $request, Order $order): bool
    {
        return (int) $order->customer_id === (int) $request->user()->id;
    }

    private function midtransError(MidtransException $e)
    {
        $message = $e->getMessage();
        $code = str_contains($message, 'belum dikonfigurasi') ? 503 : ($e->providerCode !== null ? 502 : 409);

        return $this->jsonResponse('gagal', $code, $message);
    }

    private function jsonResponse($status, $code, $message, $data = null, $errors = null)
    {
        $response = [
            'success' => $status === 'sukses',
            'status' => $status,
            'code' => (string) $code,
            'message' => $message,
            'data' => $data,
        ];

        if ($errors !== null) {
            $response['errors'] = $errors;
        }

        return response()->json($response, (int) $code);
    }
}
