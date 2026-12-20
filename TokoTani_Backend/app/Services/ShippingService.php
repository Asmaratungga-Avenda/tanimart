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
     * Produk tanpa berat valid akan ditolak agar tidak menghasilkan ongkir palsu.
     *
     * @param  array<int, array{product_id: int|string, quantity: int|string}>  $items
     */
    public function weightForItems(array $items): int
    {
        $productIds = collect($items)->pluck('product_id')->map(fn ($id) => (int) $id)->unique()->values();
        $products = Product::whereIn('id', $productIds)->get(['id', 'nama', 'berat_gram'])->keyBy('id');

        $totalWeight = 0;
        $missing = [];

        foreach ($items as $item) {
            $productId = (int) ($item['product_id'] ?? 0);
            $quantity = max(1, (int) ($item['quantity'] ?? 1));
            $product = $products->get($productId);

            if ($product === null) {
                continue;
            }

            $weight = (int) ($product->berat_gram ?? 0);
            if ($weight <= 0) {
                $missing[] = $product->nama !== '' ? $product->nama : "Produk #{$productId}";

                continue;
            }

            $totalWeight += $weight * $quantity;
        }

        if ($missing !== []) {
            $names = implode(', ', array_values(array_unique($missing)));

            throw new RajaOngkirException(
                "Berat produk belum diisi untuk: {$names}. Lengkapi berat produk sebelum menghitung ongkir.",
                422
            );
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

    /**
     * Cocokkan alamat administratif hasil reverse geocoding dengan destination
     * RajaOngkir. Hasil pencarian pertama tidak langsung dipakai; kandidat harus
     * lolos validasi kota/kabupaten dan provinsi lebih dulu.
     *
     * @param  array<string, mixed>  $address
     * @return array<string, mixed>
     */
    public function resolveDestination(array $address): array
    {
        $village = trim((string) ($address['village'] ?? ''));
        $district = trim((string) ($address['district'] ?? ''));
        $city = trim((string) ($address['city'] ?? ''));
        $province = trim((string) ($address['province'] ?? ''));
        $postalCode = trim((string) ($address['postal_code'] ?? ''));
        $addressLine = trim((string) ($address['address'] ?? ''));

        // Kecamatan adalah acuan utama. Desa/kelurahan hanya dipakai sebagai
        // pendukung skor dan fallback bila kecamatan tidak tersedia. Kota dan
        // provinsi wajib dipakai untuk validasi kandidat.
        $terms = collect([$district, $city, $village])
            ->map(fn ($value) => trim((string) $value))
            ->filter(fn ($value) => $value !== '')
            ->unique()
            ->values();

        // Tanpa kecamatan maupun desa/kelurahan, kecocokan otomatis tidak dapat
        // dipastikan. Jangan memilih sembarang destination hanya dari nama kota.
        if ($city === '' || ($district === '' && $village === '') || $terms->isEmpty()) {
            return $this->destinationResult(
                false,
                'incomplete_address',
                null,
                [],
                null,
                'Komponen alamat administratif tidak lengkap untuk mencocokkan tujuan.'
            );
        }

        $haystack = $this->normalizeRegion(implode(' ', array_filter([
            $addressLine,
            $village,
            $district,
            $city,
            $province,
            $postalCode,
        ], fn ($value) => trim((string) $value) !== '')));

        $usedTerm = null;
        $candidates = [];
        $allCandidates = [];
        $scored = [];
        $seen = [];

        // Coba setiap komponen wilayah (kecamatan, kota, lalu desa/kelurahan).
        // Bila hasil satu komponen tidak lolos validasi wilayah, lanjut ke
        // komponen berikutnya sebelum menyatakan gagal.
        foreach ($terms as $term) {
            $termCandidates = $this->rajaOngkir->searchDestinations($term, 20, 0);
            if ($termCandidates === []) {
                continue;
            }

            $usedTerm ??= $term;
            $candidates = $termCandidates;

            foreach ($termCandidates as $candidate) {
                if (! is_array($candidate)) {
                    continue;
                }

                $id = (int) ($candidate['id'] ?? 0);
                if ($id > 0) {
                    $allCandidates[$id] = $candidate;
                }
                if ($id <= 0 || isset($seen[$id])) {
                    continue;
                }

                $candidateCity = (string) ($candidate['city_name'] ?? '');
                $candidateDistrict = (string) ($candidate['district_name'] ?? '');
                $candidateSubdistrict = (string) ($candidate['subdistrict_name'] ?? '');

                // Validasi kecamatan. Nominatim kadang menaruh kotamadya pada
                // field district (mis. "Jakarta Selatan"); dalam kasus itu
                // kotamadya boleh dicocokkan dengan city_name kandidat.
                if ($district !== '') {
                    $districtMatched = $this->districtMatches($district, $candidateDistrict)
                        || $this->cityMatches($district, $candidateCity);

                    if (! $districtMatched) {
                        continue;
                    }
                }

                // Nominatim kadang menaruh nama provinsi (mis. DKI Jakarta) di
                // field city dan nama kotamadya di district. Terima kecocokan
                // kota dari salah satu komponen agar Jakarta tetap valid.
                $cityMatched = $this->cityMatches($city, $candidateCity)
                    || ($district !== '' && $this->cityMatches($district, $candidateCity));

                if (! $cityMatched) {
                    continue;
                }
                if ($province !== '' && ! $this->provinceMatches($province, (string) ($candidate['province_name'] ?? ''))) {
                    continue;
                }

                // Jika kecamatan tidak tersedia, desa/kelurahan harus benar-benar
                // cocok agar kandidat dari wilayah lain tidak ikut terpilih.
                if ($district === '' && $village !== '') {
                    $villageMatched = $this->districtMatches($village, $candidateSubdistrict)
                        || $this->districtMatches($village, $candidateDistrict);

                    if (! $villageMatched) {
                        continue;
                    }
                }

                $seen[$id] = true;
                $scored[] = [
                    'destination' => $candidate,
                    'score' => $this->destinationScore($candidate, $haystack, $postalCode),
                ];
            }

            if ($scored !== []) {
                $usedTerm = $term;
                break;
            }
        }

        if ($scored === []) {
            if ($allCandidates === []) {
                return $this->destinationResult(
                    false,
                    'not_found',
                    null,
                    [],
                    $usedTerm,
                    'Tujuan pengiriman tidak ditemukan untuk alamat ini. Pilih tujuan secara manual.'
                );
            }

            return $this->destinationResult(
                false,
                'invalid_region',
                null,
                $this->destinationSuggestions(array_values($allCandidates)),
                $usedTerm,
                'Hasil pencarian tidak cocok dengan kota/kabupaten atau provinsi alamat. Pilih tujuan secara manual.'
            );
        }

        usort($scored, fn (array $left, array $right) => $right['score'] <=> $left['score']);
        $topScore = $scored[0]['score'];
        $top = array_values(array_filter(
            $scored,
            fn (array $item) => $item['score'] === $topScore
        ));

        if (count($top) > 1) {
            return $this->destinationResult(
                false,
                'ambiguous',
                null,
                $this->destinationSuggestions(array_column($top, 'destination')),
                $usedTerm,
                'Alamat cocok dengan beberapa tujuan pengiriman. Pilih tujuan secara manual.'
            );
        }

        return [
            'matched' => true,
            'reason' => null,
            'query' => $usedTerm,
            'destination' => $top[0]['destination'],
            'suggestions' => $this->destinationSuggestions(array_column($scored, 'destination')),
            'message' => 'Tujuan pengiriman cocok otomatis.',
        ];
    }

    /**
     * @param  array<int, array<string, mixed>>  $suggestions
     * @return array<string, mixed>
     */
    private function destinationResult(
        bool $matched,
        string $reason,
        ?array $destination,
        array $suggestions,
        ?string $query,
        string $message
    ): array {
        return [
            'matched' => $matched,
            'reason' => $reason,
            'query' => $query,
            'destination' => $destination,
            'suggestions' => $suggestions,
            'message' => $message,
        ];
    }

    private function destinationScore(array $candidate, string $haystack, string $postalCode): int
    {
        $score = 0;

        $subdistrict = $this->regionBase($this->normalizeRegion((string) ($candidate['subdistrict_name'] ?? '')));
        if ($subdistrict !== '' && $this->regionContains($haystack, $subdistrict)) {
            $score += 6;
        }

        $district = $this->regionBase($this->normalizeRegion((string) ($candidate['district_name'] ?? '')));
        if ($district !== '' && $this->regionContains($haystack, $district)) {
            $score += 4;
        }

        $city = $this->regionBase($this->normalizeRegion((string) ($candidate['city_name'] ?? '')));
        if ($city !== '' && $this->regionContains($haystack, $city)) {
            $score += 3;
        }

        $province = $this->normalizeProvince((string) ($candidate['province_name'] ?? ''));
        if ($province !== '' && $this->regionContains($haystack, $province)) {
            $score += 2;
        }

        $candidatePostal = trim((string) ($candidate['zip_code'] ?? ''));
        if ($postalCode !== '' && $candidatePostal !== '' && $candidatePostal === $postalCode) {
            $score += 3;
        }

        return $score;
    }

    /**
     * @param  array<int, array<string, mixed>>  $candidates
     * @return array<int, array<string, mixed>>
     */
    private function destinationSuggestions(array $candidates): array
    {
        return collect($candidates)
            ->filter(fn ($candidate) => is_array($candidate) && (int) ($candidate['id'] ?? 0) > 0)
            ->take(5)
            ->values()
            ->all();
    }

    private function cityMatches(string $expected, string $actual): bool
    {
        $expected = $this->normalizeRegion($expected);
        $actual = $this->normalizeRegion($actual);

        if ($expected === '' || $actual === '') {
            return false;
        }

        [$expectedType, $expectedBase] = $this->regionParts($expected);
        [$actualType, $actualBase] = $this->regionParts($actual);

        if ($expectedBase === '' || $actualBase === '' || $expectedBase !== $actualBase) {
            return false;
        }

        return $expectedType === '' || $actualType === '' || $expectedType === $actualType;
    }

    /**
     * Mencocokkan nama kecamatan/kelurahan tanpa membedakan prefiks
     * KECAMATAN/KELURAHAN/DESA yang kadang ditambahkan provider geocoding.
     */
    private function districtMatches(string $expected, string $actual): bool
    {
        $expected = $this->normalizeRegion($expected);
        $actual = $this->normalizeRegion($actual);

        if ($expected === '' || $actual === '') {
            return false;
        }

        [, $expectedBase] = $this->regionParts($expected);
        [, $actualBase] = $this->regionParts($actual);

        return $expectedBase !== '' && $actualBase !== '' && $expectedBase === $actualBase;
    }

    private function regionContains(string $haystack, string $needle): bool
    {
        if ($haystack === '' || $needle === '') {
            return false;
        }

        return preg_match('/\b'.preg_quote($needle, '/').'\b/', $haystack) === 1;
    }

    private function provinceMatches(string $expected, string $actual): bool
    {
        $expected = $this->normalizeProvince($expected);
        $actual = $this->normalizeProvince($actual);

        return $expected !== '' && $actual !== '' && $expected === $actual;
    }

    private function normalizeRegion(?string $value): string
    {
        $normalized = Str::upper(trim((string) $value));
        $normalized = preg_replace('/[^A-Z0-9]+/', ' ', $normalized) ?? '';
        $normalized = trim(preg_replace('/\s+/', ' ', $normalized) ?? '');

        if ($normalized === '') {
            return '';
        }

        $aliases = [
            'KAB' => 'KABUPATEN',
            'KEC' => 'KECAMATAN',
            'KEL' => 'KELURAHAN',
            'DS' => 'DESA',
            'ADM' => 'ADMINISTRASI',
            'PROV' => '',
        ];

        $tokens = array_map(
            fn (string $token) => $aliases[$token] ?? $token,
            explode(' ', $normalized)
        );

        $normalized = trim(implode(' ', array_filter($tokens, fn (string $token) => $token !== '')));

        return preg_replace('/\bKOTA ADM\b/', 'KOTA ADMINISTRASI', $normalized) ?? $normalized;
    }

    private function normalizeProvince(?string $value): string
    {
        $normalized = $this->normalizeRegion($value);

        $englishMap = [
            'EAST JAVA' => 'JAWA TIMUR',
            'WEST JAVA' => 'JAWA BARAT',
            'CENTRAL JAVA' => 'JAWA TENGAH',
            'SPECIAL REGION OF YOGYAKARTA' => 'YOGYAKARTA',
            'SPECIAL CAPITAL REGION OF JAKARTA' => 'JAKARTA',
            'NORTH SUMATRA' => 'SUMATERA UTARA',
            'WEST SUMATRA' => 'SUMATERA BARAT',
            'SOUTH SUMATRA' => 'SUMATERA SELATAN',
            'WEST KALIMANTAN' => 'KALIMANTAN BARAT',
            'CENTRAL KALIMANTAN' => 'KALIMANTAN TENGAH',
            'SOUTH KALIMANTAN' => 'KALIMANTAN SELATAN',
            'EAST KALIMANTAN' => 'KALIMANTAN TIMUR',
            'NORTH KALIMANTAN' => 'KALIMANTAN UTARA',
            'NORTH SULAWESI' => 'SULAWESI UTARA',
            'CENTRAL SULAWESI' => 'SULAWESI TENGAH',
            'SOUTH SULAWESI' => 'SULAWESI SELATAN',
            'SOUTHEAST SULAWESI' => 'SULAWESI TENGGARA',
            'WEST SULAWESI' => 'SULAWESI BARAT',
            'WEST NUSA TENGGARA' => 'NUSA TENGGARA BARAT',
            'EAST NUSA TENGGARA' => 'NUSA TENGGARA TIMUR',
            'WEST PAPUA' => 'PAPUA BARAT',
            'BANGKA BELITUNG ISLANDS' => 'KEPULAUAN BANGKA BELITUNG',
            'RIAU ISLANDS' => 'KEPULAUAN RIAU',
            'NORTH MALUKU' => 'MALUKU UTARA',
        ];
        if (isset($englishMap[$normalized])) {
            $normalized = $englishMap[$normalized];
        }

        $normalized = preg_replace('/\bDAERAH KHUSUS IBUKOTA\b/', '', $normalized) ?? $normalized;
        $normalized = preg_replace('/\bDAERAH ISTIMEWA\b/', '', $normalized) ?? $normalized;

        $tokens = array_filter(
            explode(' ', $normalized),
            fn (string $token) => ! in_array($token, ['DKI', 'DI', 'PROVINSI'], true)
        );

        return trim(preg_replace('/\s+/', ' ', implode(' ', $tokens)) ?? '');
    }

    /**
     * @return array{0: string, 1: string}
     */
    private function regionParts(string $normalized): array
    {
        $prefixes = [
            'KOTA ADMINISTRASI' => 'KOTA',
            'KABUPATEN' => 'KABUPATEN',
            'KOTA' => 'KOTA',
            'KECAMATAN' => 'KECAMATAN',
            'KELURAHAN' => 'KELURAHAN',
            'DESA' => 'DESA',
        ];

        foreach ($prefixes as $prefix => $type) {
            if ($normalized === $prefix) {
                return [$type, ''];
            }
            if (str_starts_with($normalized, $prefix.' ')) {
                return [$type, trim(substr($normalized, strlen($prefix)))];
            }
        }

        return ['', $normalized];
    }

    private function regionBase(string $normalized): string
    {
        return $this->regionParts($normalized)[1];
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
