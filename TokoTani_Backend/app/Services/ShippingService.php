<?php

namespace App\Services;

use App\Exceptions\RajaOngkirException;
use App\Models\Courier;
use App\Models\Product;
use Illuminate\Support\Str;

class ShippingService
{
    public function __construct(private readonly RajaOngkirService $rajaOngkir) {}

    public function isConfigured(): bool
    {
        return $this->rajaOngkir->isConfigured();
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    public function searchDestinations(string $search, int $limit = 10, int $offset = 0): array
    {
        return $this->rajaOngkir->searchDestinations($search, $limit, $offset);
    }

    /**
     * Menghitung berat dari item pesanan di server. Berat klien tidak dipakai.
     *
     * @param  array<int, array{product_id: int|string, quantity: int|string}>  $items
     */
    public function weightForItems(array $items): int
    {
        $productIds = collect($items)->pluck('product_id')->map(fn ($id) => (int) $id)->unique()->values();
        $productWeights = Product::whereIn('id', $productIds)->pluck('berat_gram', 'id');
        $defaultWeight = max(1, (int) config('shipping.default_weight_gram', 1000));
        $totalWeight = 0;

        foreach ($items as $item) {
            $productId = (int) ($item['product_id'] ?? 0);
            $quantity = max(1, (int) ($item['quantity'] ?? 1));
            $weight = (int) ($productWeights[$productId] ?? 0);

            $totalWeight += ($weight > 0 ? $weight : $defaultWeight) * $quantity;
        }

        return max(1, $totalWeight);
    }

    /**
     * @param  array<int, array{product_id: int|string, quantity: int|string}>  $items
     * @param  array<int, string>  $courierCodes
     * @return array{weight_gram: int, services: array<int, array<string, mixed>>}
     */
    public function quotesForItems(int $destinationId, array $courierCodes, array $items): array
    {
        if (! $this->isConfigured()) {
            throw new RajaOngkirException(
                'Layanan RajaOngkir belum dikonfigurasi. Hubungi administrator.',
                503
            );
        }

        $weight = $this->weightForItems($items);
        $requestedCodes = collect($courierCodes)
            ->map(fn ($code) => Str::lower(trim((string) $code)))
            ->filter()
            ->unique()
            ->values();
        $activeCodes = collect($this->activeCourierCodes());
        $codes = $requestedCodes->isEmpty()
            ? $activeCodes
            : $requestedCodes->intersect($activeCodes)->values();

        $services = [];
        foreach ($codes as $code) {
            foreach ($this->rajaOngkir->calculateDomesticCost($destinationId, $weight, $code) as $service) {
                $services[] = $service;
            }
        }

        return [
            'weight_gram' => $weight,
            'services' => $services,
        ];
    }

    /**
     * @param  array<int, array{product_id: int|string, quantity: int|string}>  $items
     * @return array<string, mixed>|null
     */
    public function findService(
        int $destinationId,
        string $courierCode,
        string $serviceCode,
        array $items
    ): ?array {
        $quote = $this->quotesForItems($destinationId, [$courierCode], $items);
        $normalizedCourier = Str::lower(trim($courierCode));
        $normalizedService = Str::lower(trim($serviceCode));

        foreach ($quote['services'] as $service) {
            if (
                Str::lower((string) $service['courier_code']) === $normalizedCourier
                && Str::lower((string) $service['service']) === $normalizedService
            ) {
                return $service + ['weight_gram' => $quote['weight_gram']];
            }
        }

        return null;
    }

    public function courierForCode(string $code): ?Courier
    {
        return Courier::query()
            ->where('kode', Str::lower(trim($code)))
            ->where('aktif', true)
            ->first();
    }

    /**
     * @return array<int, string>
     */
    public function activeCourierCodes(): array
    {
        return Courier::query()
            ->where('aktif', true)
            ->whereNotNull('kode')
            ->pluck('kode')
            ->map(fn ($code) => Str::lower(trim((string) $code)))
            ->filter()
            ->unique()
            ->values()
            ->all();
    }
}
