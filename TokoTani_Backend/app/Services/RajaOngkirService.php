<?php

namespace App\Services;

use App\Exceptions\RajaOngkirException;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;

class RajaOngkirService
{
    public function isConfigured(): bool
    {
        return (bool) config('services.rajaongkir.enabled')
            && filled(config('services.rajaongkir.key'))
            && filled(config('services.rajaongkir.origin_id'));
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    public function searchDestinations(string $search, int $limit = 10, int $offset = 0): array
    {
        $this->ensureConfigured();

        $cacheKey = 'rajaongkir:destinations:'.md5(
            $this->baseUrl().'|'.Str::lower(trim($search)).'|'.$limit.'|'.$offset
        );

        return Cache::remember($cacheKey, $this->cacheTtl(), function () use ($search, $limit, $offset) {
            try {
                $response = $this->request()
                    ->get($this->baseUrl().'/destination/domestic-destination', [
                        'search' => $search,
                        'limit' => $limit,
                        'offset' => $offset,
                    ]);
            } catch (ConnectionException) {
                throw new RajaOngkirException('Tidak dapat terhubung ke layanan RajaOngkir.', 502);
            }

            $this->ensureSuccessful($response->status(), $response->json(), 'Pencarian tujuan pengiriman gagal.');

            return collect($response->json('data', []))
                ->map(fn (array $destination) => [
                    'id' => (int) ($destination['id'] ?? 0),
                    'label' => (string) ($destination['label'] ?? ''),
                    'province_name' => $destination['province_name'] ?? null,
                    'city_name' => $destination['city_name'] ?? null,
                    'district_name' => $destination['district_name'] ?? null,
                    'subdistrict_name' => $destination['subdistrict_name'] ?? null,
                    'zip_code' => $destination['zip_code'] ?? null,
                ])
                ->filter(fn (array $destination) => $destination['id'] > 0)
                ->values()
                ->all();
        });
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    public function calculateDomesticCost(int $destinationId, int $weightGram, string $courierCode): array
    {
        $this->ensureConfigured();

        $weightGram = max(1, $weightGram);
        $courierCode = Str::lower(trim($courierCode));
        $originId = (string) config('services.rajaongkir.origin_id');

        $cacheKey = 'rajaongkir:cost:'.md5(
            $this->baseUrl().'|'.$originId.'|'.$destinationId.'|'.$weightGram.'|'.$courierCode
        );

        return Cache::remember($cacheKey, $this->cacheTtl(), function () use ($destinationId, $weightGram, $courierCode, $originId) {
            try {
                $response = $this->request()
                    ->asForm()
                    ->post($this->baseUrl().'/calculate/domestic-cost', [
                        'origin' => $originId,
                        'destination' => (string) $destinationId,
                        'weight' => (string) $weightGram,
                        'courier' => $courierCode,
                        'price' => 'lowest',
                    ]);
            } catch (ConnectionException) {
                throw new RajaOngkirException('Tidak dapat terhubung ke layanan RajaOngkir.', 502);
            }

            $this->ensureSuccessful($response->status(), $response->json(), 'Perhitungan ongkos kirim gagal.');

            return collect($response->json('data', []))
                ->map(fn (array $service) => [
                    'courier_code' => (string) ($service['code'] ?? $courierCode),
                    'courier_name' => (string) ($service['name'] ?? Str::upper($courierCode)),
                    'service' => (string) ($service['service'] ?? ''),
                    'description' => $service['description'] ?? null,
                    'cost' => (int) ($service['cost'] ?? 0),
                    'etd' => $service['etd'] ?? null,
                ])
                ->filter(fn (array $service) => $service['service'] !== '' && $service['cost'] >= 0)
                ->values()
                ->all();
        });
    }

    private function request()
    {
        return Http::timeout((int) config('services.rajaongkir.timeout', 15))
            ->acceptJson()
            ->withHeaders(['key' => (string) config('services.rajaongkir.key')])
            ->retry(1, 150, throw: false);
    }

    private function ensureConfigured(): void
    {
        if (! $this->isConfigured()) {
            throw new RajaOngkirException(
                'Layanan RajaOngkir belum dikonfigurasi. Hubungi administrator.',
                503
            );
        }
    }

    private function ensureSuccessful(int $status, ?array $body, string $fallbackMessage): void
    {
        if ($status >= 200 && $status < 300) {
            return;
        }

        $message = $body['meta']['message']
            ?? $body['message']
            ?? $fallbackMessage;

        throw new RajaOngkirException($message, $status === 422 ? 422 : 502);
    }

    private function baseUrl(): string
    {
        return rtrim((string) config('services.rajaongkir.base_url'), '/');
    }

    private function cacheTtl(): int
    {
        return max(0, (int) config('services.rajaongkir.cache_ttl', 600));
    }
}
