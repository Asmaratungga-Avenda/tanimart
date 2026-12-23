<?php

namespace App\Services;

use App\Exceptions\RajaOngkirException;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class RajaOngkirService
{
    public function isConfigured(): bool
    {
        if (! config('services.rajaongkir.enabled')) {
            return false;
        }

        $key = trim((string) config('services.rajaongkir.key'));
        if ($key === '' || $this->isPlaceholderKey($key)) {
            return false;
        }

        $originId = trim((string) config('services.rajaongkir.origin_id'));
        if ($originId === '' || ! ctype_digit($originId) || (int) $originId <= 0) {
            return false;
        }

        return true;
    }

    private function isPlaceholderKey(string $key): bool
    {
        $normalized = Str::lower($key);

        if (in_array($normalized, ['isi-kunci-rajaongkir', 'your-api-key', 'changeme'], true)) {
            return true;
        }

        return str_starts_with($normalized, 'isi-')
            || str_contains($normalized, 'placeholder');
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

            $status = $response->status();
            $message = (string) ($response->json('meta.message') ?? $response->json('message') ?? '');
            if ($status === 404 && stripos($message, 'not found') !== false) {
                return [];
            }

            $this->ensureSuccessful($status, $response->json(), 'Pencarian tujuan pengiriman gagal.');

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
        $originId = trim((string) config('services.rajaongkir.origin_id'));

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

        $upstreamMessage = $body['meta']['message']
            ?? $body['message']
            ?? null;

        // Detail teknis hanya untuk log server; jangan pernah menyertakan API key.
        Log::warning('RajaOngkir request failed', [
            'status' => $status,
            'upstream_message' => $upstreamMessage,
        ]);

        [$message, $httpStatus] = match (true) {
            $status === 401, $status === 403 => [
                'Kredensial layanan pengiriman tidak valid. Hubungi administrator.',
                502,
            ],
            $status === 422 => ['Permintaan pengiriman tidak valid.', 422],
            $status === 404 => ['Data pengiriman tidak ditemukan.', 404],
            $status === 429 && $this->isQuotaExceeded($upstreamMessage) => [
                'Kuota layanan pengiriman hari ini telah habis. Silakan coba lagi besok atau hubungi administrator.',
                429,
            ],
            $status === 429 => ['Layanan pengiriman sedang sibuk. Coba lagi nanti.', 429],
            $status >= 500 => ['Layanan pengiriman sedang gangguan. Coba lagi nanti.', 502],
            default => [$fallbackMessage, 502],
        };

        throw new RajaOngkirException($message, $httpStatus);
    }

    private function isQuotaExceeded(mixed $upstreamMessage): bool
    {
        if (! is_string($upstreamMessage)) {
            return false;
        }

        return preg_match('/daily limit|quota|limit exceeded|kuota/i', $upstreamMessage) === 1;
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
