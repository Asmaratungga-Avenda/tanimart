<?php

namespace App\Http\Controllers;

use App\Exceptions\RajaOngkirException;
use App\Http\Requests\DestinationResolveRequest;
use App\Http\Requests\DestinationSearchRequest;
use App\Http\Requests\ShippingCostRequest;
use App\Models\Courier;
use App\Services\ShippingService;

class ShippingController extends Controller
{
    public function __construct(private readonly ShippingService $shipping) {}

    private function jsonResponse($status, $code, $message, $data = null, $errors = null, $meta = null)
    {
        $response = [
            'success' => $status === 'sukses',
            'status' => $status,
            'code' => (string) $code,
            'message' => $message,
            'data' => $data,
            'meta' => $meta,
        ];

        if ($errors !== null) {
            $response['errors'] = $errors;
        }

        return response()->json($response, (int) $code);
    }

    public function status()
    {
        $couriers = Courier::query()
            ->where('aktif', true)
            ->whereNotNull('kode')
            ->orderBy('nama')
            ->get(['id', 'nama', 'kode', 'tipe', 'tarif', 'aktif']);

        return $this->jsonResponse(
            'sukses',
            200,
            'Status layanan pengiriman berhasil diambil',
            [
                'configured' => $this->shipping->isConfigured(),
                'couriers' => $couriers,
            ]
        );
    }

    public function destinations(DestinationSearchRequest $request)
    {
        $validated = $request->validated();

        try {
            $destinations = $this->shipping->searchDestinations(
                $validated['search'],
                (int) ($validated['limit'] ?? 10),
                (int) ($validated['offset'] ?? 0)
            );
        } catch (RajaOngkirException $e) {
            return $this->jsonResponse('gagal', $e->httpStatus, $e->getMessage());
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Tujuan pengiriman berhasil diambil',
            $destinations
        );
    }

    public function resolveDestination(DestinationResolveRequest $request)
    {
        $validated = $request->validated();

        try {
            $result = $this->shipping->resolveDestination($validated);
        } catch (RajaOngkirException $e) {
            return $this->jsonResponse('gagal', $e->httpStatus, $e->getMessage());
        }

        return $this->jsonResponse(
            'sukses',
            200,
            $result['message'],
            $result
        );
    }

    public function cost(ShippingCostRequest $request)
    {
        $validated = $request->validated();

        try {
            $quote = $this->shipping->quotesForItems(
                (int) $validated['destination_id'],
                $validated['couriers'] ?? [],
                $validated['items']
            );
        } catch (RajaOngkirException $e) {
            return $this->jsonResponse('gagal', $e->httpStatus, $e->getMessage());
        }

        if ($quote['services'] === []) {
            return $this->jsonResponse(
                'gagal',
                422,
                'Tidak ada layanan pengiriman yang tersedia untuk tujuan tersebut.',
                $quote
            );
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Ongkos kirim berhasil dihitung',
            [
                'destination_id' => (int) $validated['destination_id'],
                'weight_gram' => $quote['weight_gram'],
                'services' => $quote['services'],
            ]
        );
    }
}
