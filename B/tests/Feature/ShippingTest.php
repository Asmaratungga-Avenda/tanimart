<?php

namespace Tests\Feature;

use App\Models\Courier;
use App\Models\Order;
use App\Services\RajaOngkirService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\Support\CheckoutFixtures;
use Tests\TestCase;

class ShippingTest extends TestCase
{
    use CheckoutFixtures;
    use RefreshDatabase;

    public function test_shipping_status_reports_configuration_and_mapped_couriers(): void
    {
        config([
            'services.rajaongkir.enabled' => false,
            'services.rajaongkir.key' => null,
            'services.rajaongkir.origin_id' => null,
        ]);
        Courier::create(['nama' => 'Kurir Toko', 'tarif' => 10000, 'aktif' => true]);
        Courier::create(['nama' => 'JNE', 'kode' => 'jne', 'tarif' => 0, 'aktif' => true]);

        $this->getJson('/api/shipping/status')
            ->assertOk()
            ->assertJsonPath('data.configured', false)
            ->assertJsonCount(1, 'data.couriers');

        $this->configureRajaOngkir();

        $this->getJson('/api/shipping/status')
            ->assertOk()
            ->assertJsonPath('data.configured', true)
            ->assertJsonCount(1, 'data.couriers')
            ->assertJsonPath('data.couriers.0.kode', 'jne')
            ->assertJsonPath('data.couriers.0.aktif', true);
    }

    public function test_shipping_endpoints_require_authentication(): void
    {
        $this->app['auth']->forgetGuards();

        $this->withHeader('Authorization', '')
            ->getJson('/api/shipping/status')
            ->assertUnauthorized();
    }

    public function test_destination_search_proxies_rajaongkir_and_sends_api_key(): void
    {
        $this->configureRajaOngkir();
        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'id' => 12345,
                        'label' => 'Kecamatan Sukamaju, Kota Bandung, Jawa Barat',
                        'province_name' => 'Jawa Barat',
                        'city_name' => 'Kota Bandung',
                        'district_name' => 'Sukamaju',
                        'subdistrict_name' => 'Sukamaju',
                        'zip_code' => '40111',
                    ],
                ],
            ]),
        ]);

        $this->getJson('/api/shipping/destinations?search=Sukamaju&limit=5')
            ->assertOk()
            ->assertJsonPath('data.0.id', 12345)
            ->assertJsonPath('data.0.city_name', 'Kota Bandung');

        Http::assertSent(function ($request) {
            return str_contains($request->url(), '/destination/domestic-destination')
                && $request->hasHeader('key', 'test-key')
                && $request['search'] === 'Sukamaju';
        });
    }

    public function test_destination_search_returns_empty_list_when_no_destination_matches(): void
    {
        $this->configureRajaOngkir();
        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => [
                    'code' => 404,
                    'status' => 'error',
                    'message' => 'Domestic Destinations Data not found',
                ],
            ], 404),
        ]);

        $this->getJson('/api/shipping/destinations?search=no-match-zzq')
            ->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonCount(0, 'data');
    }

    public function test_shipping_cost_uses_weight_calculated_from_server_products(): void
    {
        $this->configureRajaOngkir();
        $this->fakeDomesticCost(18000);
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 250]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'weight' => 999999,
            'items' => [
                ['product_id' => $product->id, 'quantity' => 3],
            ],
        ])
            ->assertOk()
            ->assertJsonPath('data.weight_gram', 750)
            ->assertJsonPath('data.services.0.courier_code', 'jne')
            ->assertJsonPath('data.services.0.service', 'REG')
            ->assertJsonPath('data.services.0.cost', 18000);

        Http::assertSent(function ($request) {
            return str_contains($request->url(), '/calculate/domestic-cost')
                && (string) $request['weight'] === '750'
                && (string) $request['destination'] === '12345'
                && (string) $request['origin'] === '46776';
        });
    }

    public function test_shipping_cost_rejects_products_without_weight(): void
    {
        $this->configureRajaOngkir();
        Http::fake();
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['nama' => 'Bayam Tanpa Berat']);

        $response = $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 2],
            ],
        ]);

        $response->assertUnprocessable()->assertJsonPath('status', 'gagal');
        $this->assertStringContainsString('Bayam Tanpa Berat', $response->json('message'));
        $this->assertStringContainsString('Berat produk belum diisi', $response->json('message'));
        Http::assertNothingSent();
    }

    public function test_shipping_cost_rejects_zero_weight_products(): void
    {
        $this->configureRajaOngkir();
        Http::fake();
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 0]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertUnprocessable()
            ->assertJsonPath('status', 'gagal');

        Http::assertNothingSent();
    }

    public function test_shipping_cost_ignores_courier_codes_without_an_active_mapping(): void
    {
        $this->configureRajaOngkir();
        $this->fakeDomesticCost();
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne', 'fake'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertOk()
            ->assertJsonCount(1, 'data.services')
            ->assertJsonPath('data.services.0.courier_code', 'jne');

        Http::assertSentCount(1);
    }

    public function test_shipping_cost_rejects_when_no_requested_courier_is_mapped(): void
    {
        $this->configureRajaOngkir();
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['fake'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertUnprocessable()
            ->assertJsonPath('status', 'gagal');

        Http::assertNothingSent();
    }

    public function test_shipping_cost_cache_is_scoped_to_origin(): void
    {
        Cache::flush();
        $this->configureRajaOngkir();
        config([
            'services.rajaongkir.cache_ttl' => 600,
            'services.rajaongkir.origin_id' => '11111',
        ]);
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        Http::fake(function ($request) {
            $origin = (string) $request['origin'];
            $cost = $origin === '11111' ? 10000 : 20000;

            return Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'name' => 'JNE',
                        'code' => 'jne',
                        'service' => 'REG',
                        'description' => 'Layanan Reguler',
                        'cost' => $cost,
                        'etd' => '2-3 HARI',
                    ],
                ],
            ]);
        });

        $payload = [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ];

        $this->postJson('/api/shipping/cost', $payload)
            ->assertOk()
            ->assertJsonPath('data.services.0.cost', 10000);

        config(['services.rajaongkir.origin_id' => '22222']);

        $this->postJson('/api/shipping/cost', $payload)
            ->assertOk()
            ->assertJsonPath('data.services.0.cost', 20000);

        Http::assertSentCount(2);
        Cache::flush();
    }

    public function test_shipping_cost_returns_503_when_not_configured(): void
    {
        config(['services.rajaongkir.enabled' => false]);
        $product = $this->createProduct();

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertStatus(503)
            ->assertJsonPath('status', 'gagal');
    }

    public function test_shipping_cost_returns_502_when_rajaongkir_fails(): void
    {
        $this->configureRajaOngkir();
        $this->createCourier(['kode' => 'jne']);
        Http::fake([
            'rajaongkir.test/api/v1/calculate/domestic-cost' => Http::response([
                'meta' => ['message' => 'Layanan sedang gangguan'],
            ], 500),
        ]);
        $product = $this->createProduct(['berat_gram' => 500]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertStatus(502)
            ->assertJsonPath('message', 'Layanan pengiriman sedang gangguan. Coba lagi nanti.');
    }

    public function test_checkout_uses_server_shipping_quote_and_ignores_client_cost(): void
    {
        $this->configureRajaOngkir();
        $this->fakeDomesticCost(18000);
        $product = $this->createProduct(['berat_gram' => 400]);
        $courier = $this->createCourier(['kode' => 'jne', 'tarif' => 10000]);
        $paymentMethod = $this->createPaymentMethod();

        $payload = $this->checkoutPayload($product, $courier, $paymentMethod, now()->toDateString(), 2);
        $payload['ongkir'] = 1;
        $payload['shipping'] = [
            'destination_id' => 12345,
            'courier_code' => 'jne',
            'service' => 'REG',
        ];

        $response = $this->postJson('/api/checkout', $payload, ['X-Kunci-Idempoten' => 'shipping-test-001'])
            ->assertCreated()
            ->assertJsonPath('data.subtotal', 10000)
            ->assertJsonPath('data.ongkir', 18000)
            ->assertJsonPath('data.total_harga', 28000);

        $this->assertDatabaseHas('orders', [
            'id' => $response->json('data.id'),
            'ongkir' => 18000,
            'total_harga' => 28000,
        ]);
    }

    public function test_checkout_rejects_tampered_shipping_service(): void
    {
        $this->configureRajaOngkir();
        $this->fakeDomesticCost(18000);
        $product = $this->createProduct(['berat_gram' => 400]);
        $courier = $this->createCourier(['kode' => 'jne']);
        $paymentMethod = $this->createPaymentMethod();

        $payload = $this->checkoutPayload($product, $courier, $paymentMethod);
        $payload['shipping'] = [
            'destination_id' => 12345,
            'courier_code' => 'jne',
            'service' => 'FAKE',
        ];

        $this->postJson('/api/checkout', $payload)
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['shipping.service']);

        $this->assertDatabaseCount('orders', 0);
        $this->assertSame(10, $product->fresh()->stok);
    }

    public function test_checkout_rejects_shipping_courier_that_does_not_match_kurir_id(): void
    {
        $this->configureRajaOngkir();
        $product = $this->createProduct(['berat_gram' => 400]);
        $courier = $this->createCourier(['kode' => 'jne']);
        $otherCourier = $this->createCourier(['kode' => 'pos']);
        $paymentMethod = $this->createPaymentMethod();

        $payload = $this->checkoutPayload($product, $courier, $paymentMethod);
        $payload['shipping'] = [
            'destination_id' => 12345,
            'courier_code' => 'pos',
            'service' => 'REG',
        ];

        $this->postJson('/api/checkout', $payload)
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['shipping.courier_code']);

        $this->assertDatabaseCount('orders', 0);
    }

    public function test_checkout_with_shipping_returns_503_when_rajaongkir_is_not_configured(): void
    {
        config(['services.rajaongkir.enabled' => false]);
        $product = $this->createProduct(['berat_gram' => 400]);
        $courier = $this->createCourier(['kode' => 'jne']);
        $paymentMethod = $this->createPaymentMethod();

        $payload = $this->checkoutPayload($product, $courier, $paymentMethod);
        $payload['shipping'] = [
            'destination_id' => 12345,
            'courier_code' => 'jne',
            'service' => 'REG',
        ];

        $this->postJson('/api/checkout', $payload)
            ->assertStatus(503)
            ->assertJsonPath('status', 'gagal');

        $this->assertSame(0, Order::count());
    }

    public function test_shipping_cost_sums_weight_across_multiple_products(): void
    {
        $this->configureRajaOngkir();
        $this->fakeDomesticCost();
        $this->createCourier(['kode' => 'jne']);
        $first = $this->createProduct(['berat_gram' => 400]);
        $second = $this->createProduct(['berat_gram' => 600]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $first->id, 'quantity' => 2],
                ['product_id' => $second->id, 'quantity' => 1],
            ],
        ])
            ->assertOk()
            ->assertJsonPath('data.weight_gram', 1400);

        Http::assertSent(function ($request) {
            return str_contains($request->url(), '/calculate/domestic-cost')
                && (string) $request['weight'] === '1400';
        });
    }

    public function test_shipping_cost_returns_503_when_origin_is_missing(): void
    {
        config([
            'services.rajaongkir.enabled' => true,
            'services.rajaongkir.key' => 'test-key',
            'services.rajaongkir.base_url' => 'https://rajaongkir.test/api/v1',
            'services.rajaongkir.origin_id' => '',
        ]);
        Http::fake();
        $product = $this->createProduct(['berat_gram' => 400]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertStatus(503)
            ->assertJsonPath('status', 'gagal');

        Http::assertNothingSent();
    }

    public function test_is_configured_rejects_placeholder_api_key(): void
    {
        config([
            'services.rajaongkir.enabled' => true,
            'services.rajaongkir.key' => 'isi-kunci-rajaongkir',
            'services.rajaongkir.origin_id' => '46776',
        ]);

        $this->assertFalse(app(RajaOngkirService::class)->isConfigured());

        $this->getJson('/api/shipping/status')
            ->assertOk()
            ->assertJsonPath('data.configured', false);
    }

    public function test_is_configured_rejects_non_numeric_origin(): void
    {
        config([
            'services.rajaongkir.enabled' => true,
            'services.rajaongkir.key' => 'test-key',
            'services.rajaongkir.origin_id' => 'origin-a',
        ]);

        $this->assertFalse(app(RajaOngkirService::class)->isConfigured());
    }

    public function test_is_configured_rejects_disabled_service(): void
    {
        config([
            'services.rajaongkir.enabled' => false,
            'services.rajaongkir.key' => 'test-key',
            'services.rajaongkir.origin_id' => '46776',
        ]);

        $this->assertFalse(app(RajaOngkirService::class)->isConfigured());
    }

    public function test_shipping_status_exposes_courier_type(): void
    {
        $this->configureRajaOngkir();
        Courier::create(['nama' => 'Kurir Toko', 'tarif' => 10000, 'aktif' => true]);
        Courier::create(['nama' => 'JNE', 'kode' => 'jne', 'tarif' => 0, 'aktif' => true]);

        $this->getJson('/api/shipping/status')
            ->assertOk()
            ->assertJsonCount(1, 'data.couriers')
            ->assertJsonPath('data.couriers.0.tipe', Courier::TIPE_EXTERNAL);
    }

    public function test_shipping_cost_returns_generic_message_for_invalid_key(): void
    {
        $this->configureRajaOngkir();
        $this->createCourier(['kode' => 'jne']);
        Http::fake([
            'rajaongkir.test/api/v1/calculate/domestic-cost' => Http::response([
                'meta' => ['message' => 'Invalid Api key, key not found'],
            ], 401),
        ]);
        $product = $this->createProduct(['berat_gram' => 500]);

        $response = $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ]);

        $response->assertStatus(502)
            ->assertJsonPath('message', 'Kredensial layanan pengiriman tidak valid. Hubungi administrator.');

        $this->assertStringNotContainsString('Invalid Api key', $response->getContent());
    }

    public function test_shipping_cost_returns_502_on_timeout_without_leaking_details(): void
    {
        $this->configureRajaOngkir();
        $this->createCourier(['kode' => 'jne']);
        Http::fake(function () {
            throw new ConnectionException('cURL error 28: Operation timed out after 5000ms');
        });
        $product = $this->createProduct(['berat_gram' => 500]);

        $response = $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ]);

        $response->assertStatus(502)
            ->assertJsonPath('message', 'Tidak dapat terhubung ke layanan RajaOngkir.');

        $this->assertStringNotContainsString('cURL', $response->getContent());
    }

    public function test_shipping_cost_returns_422_when_provider_returns_no_services(): void
    {
        $this->configureRajaOngkir();
        $this->createCourier(['kode' => 'jne']);
        Http::fake([
            'rajaongkir.test/api/v1/calculate/domestic-cost' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [],
            ]),
        ]);
        $product = $this->createProduct(['berat_gram' => 500]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertUnprocessable()
            ->assertJsonPath('status', 'gagal')
            ->assertJsonPath('message', 'Tidak ada layanan pengiriman yang tersedia untuk tujuan tersebut.');
    }

    public function test_checkout_rejects_external_courier_without_shipping_selection(): void
    {
        $this->configureRajaOngkir();
        Http::fake();
        $product = $this->createProduct(['berat_gram' => 400]);
        $courier = $this->createCourier(['kode' => 'jne', 'tarif' => 0]);
        $paymentMethod = $this->createPaymentMethod();

        $this->postJson('/api/checkout', $this->checkoutPayload($product, $courier, $paymentMethod))
            ->assertUnprocessable()
            ->assertJsonPath('status', 'gagal')
            ->assertJsonPath('message', 'Kurir ini menggunakan tarif RajaOngkir. Pilih layanan pengiriman terlebih dahulu.');

        $this->assertDatabaseCount('orders', 0);
        $this->assertSame(10, $product->fresh()->stok);
        Http::assertNothingSent();
    }

    public function test_checkout_recomputes_weight_for_external_courier_from_quantity(): void
    {
        $this->configureRajaOngkir();
        $this->fakeDomesticCost(21000);
        $product = $this->createProduct(['berat_gram' => 500]);
        $courier = $this->createCourier(['kode' => 'jne']);
        $paymentMethod = $this->createPaymentMethod();

        $payload = $this->checkoutPayload($product, $courier, $paymentMethod, null, 3);
        $payload['shipping'] = [
            'destination_id' => 12345,
            'courier_code' => 'jne',
            'service' => 'REG',
        ];

        $this->postJson('/api/checkout', $payload, ['X-Kunci-Idempoten' => 'shipping-weight-001'])
            ->assertCreated()
            ->assertJsonPath('data.ongkir', 21000);

        Http::assertSent(function ($request) {
            return str_contains($request->url(), '/calculate/domestic-cost')
                && (string) $request['weight'] === '1500';
        });
    }

    public function test_checkout_returns_502_when_provider_fails_for_external_courier(): void
    {
        $this->configureRajaOngkir();
        $product = $this->createProduct(['berat_gram' => 400]);
        $courier = $this->createCourier(['kode' => 'jne']);
        $paymentMethod = $this->createPaymentMethod();
        Http::fake([
            'rajaongkir.test/api/v1/calculate/domestic-cost' => Http::response([
                'meta' => ['message' => 'Provider down'],
            ], 500),
        ]);

        $payload = $this->checkoutPayload($product, $courier, $paymentMethod);
        $payload['shipping'] = [
            'destination_id' => 12345,
            'courier_code' => 'jne',
            'service' => 'REG',
        ];

        $this->postJson('/api/checkout', $payload)
            ->assertStatus(502)
            ->assertJsonPath('status', 'gagal');

        $this->assertDatabaseCount('orders', 0);
        $this->assertSame(10, $product->fresh()->stok);
    }

    public function test_destination_search_resolves_multiple_locations_without_mixing_ids(): void
    {
        Cache::flush();
        $this->configureRajaOngkir();
        config(['services.rajaongkir.cache_ttl' => 600]);

        $fixtures = [
            'Tanjungrejo' => [
                'id' => 46776,
                'label' => 'TANJUNGREJO, SUKUN, KOTA MALANG, JAWA TIMUR',
                'district_name' => 'Sukun',
                'city_name' => 'Kota Malang',
                'province_name' => 'Jawa Timur',
            ],
            'Bandung' => [
                'id' => 22,
                'label' => 'COBLONG, KOTA BANDUNG, JAWA BARAT',
                'district_name' => 'Coblong',
                'city_name' => 'Kota Bandung',
                'province_name' => 'Jawa Barat',
            ],
            'Surabaya' => [
                'id' => 444,
                'label' => 'GUBENG, KOTA SURABAYA, JAWA TIMUR',
                'district_name' => 'Gubeng',
                'city_name' => 'Kota Surabaya',
                'province_name' => 'Jawa Timur',
            ],
            'Ampera' => [
                'id' => 555,
                'label' => 'AMPERA, JAKARTA SELATAN, DKI JAKARTA',
                'district_name' => 'Ampera',
                'city_name' => 'Jakarta Selatan',
                'province_name' => 'DKI Jakarta',
            ],
        ];

        Http::fake(function ($request) use ($fixtures) {
            $search = (string) ($request['search'] ?? '');

            foreach ($fixtures as $keyword => $fixture) {
                if (stripos($search, $keyword) !== false) {
                    return Http::response([
                        'meta' => ['code' => 200, 'status' => 'success'],
                        'data' => [
                            [
                                'id' => $fixture['id'],
                                'label' => $fixture['label'],
                                'province_name' => $fixture['province_name'],
                                'city_name' => $fixture['city_name'],
                                'district_name' => $fixture['district_name'],
                                'subdistrict_name' => $fixture['district_name'],
                                'zip_code' => null,
                            ],
                        ],
                    ]);
                }
            }

            return Http::response([
                'meta' => ['code' => 404, 'status' => 'error', 'message' => 'Domestic Destinations Data not found'],
            ], 404);
        });

        foreach ($fixtures as $keyword => $fixture) {
            $this->getJson('/api/shipping/destinations?search='.urlencode($keyword))
                ->assertOk()
                ->assertJsonPath('data.0.id', $fixture['id'])
                ->assertJsonPath('data.0.label', $fixture['label'])
                ->assertJsonPath('data.0.district_name', $fixture['district_name'])
                ->assertJsonPath('data.0.city_name', $fixture['city_name'])
                ->assertJsonPath('data.0.province_name', $fixture['province_name']);
        }

        Http::assertSentCount(count($fixtures));
        Cache::flush();
    }

    public function test_shipping_cost_forwards_each_destination_and_keeps_warehouse_origin(): void
    {
        Cache::flush();
        $this->configureRajaOngkir();
        config(['services.rajaongkir.cache_ttl' => 600]);
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        $costs = [46776 => 8000, 22 => 12000, 444 => 21000, 555 => 25000];

        Http::fake(function ($request) use ($costs) {
            $destination = (int) $request['destination'];

            return Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'name' => 'JNE',
                        'code' => 'jne',
                        'service' => 'REG',
                        'description' => 'Layanan Reguler',
                        'cost' => $costs[$destination] ?? 0,
                        'etd' => '2-3 HARI',
                    ],
                ],
            ]);
        });

        foreach ($costs as $destinationId => $cost) {
            $this->postJson('/api/shipping/cost', [
                'destination_id' => $destinationId,
                'couriers' => ['jne'],
                'items' => [
                    ['product_id' => $product->id, 'quantity' => 1],
                ],
            ])
                ->assertOk()
                ->assertJsonPath('data.destination_id', $destinationId)
                ->assertJsonPath('data.services.0.cost', $cost);
        }

        Http::assertSentCount(count($costs));
        Http::assertSent(function ($request) use ($costs) {
            return str_contains($request->url(), '/calculate/domestic-cost')
                && (string) $request['origin'] === '46776'
                && array_key_exists((int) $request['destination'], $costs);
        });

        Cache::flush();
    }

    public function test_resolve_destination_matches_multiple_locations_by_region(): void
    {
        $this->configureRajaOngkir();

        $fixtures = [
            'Tanjungrejo' => [
                'id' => 46776,
                'label' => 'TANJUNGREJO, SUKUN, KOTA MALANG, JAWA TIMUR',
                'subdistrict_name' => 'Tanjungrejo',
                'district_name' => 'Sukun',
                'city_name' => 'Kota Malang',
                'province_name' => 'Jawa Timur',
                'zip_code' => '65147',
            ],
            'Coblong' => [
                'id' => 22,
                'label' => 'COBLONG, KOTA BANDUNG, JAWA BARAT',
                'subdistrict_name' => 'Coblong',
                'district_name' => 'Coblong',
                'city_name' => 'Kota Bandung',
                'province_name' => 'Jawa Barat',
                'zip_code' => '40132',
            ],
            'Gubeng' => [
                'id' => 444,
                'label' => 'GUBENG, KOTA SURABAYA, JAWA TIMUR',
                'subdistrict_name' => 'Gubeng',
                'district_name' => 'Gubeng',
                'city_name' => 'Kota Surabaya',
                'province_name' => 'Jawa Timur',
                'zip_code' => '60281',
            ],
            'Ampera' => [
                'id' => 555,
                'label' => 'AMPERA, KEBAYORAN BARU, KOTA JAKARTA SELATAN, DKI JAKARTA',
                'subdistrict_name' => 'Ampera',
                'district_name' => 'Kebayoran Baru',
                'city_name' => 'Kota Jakarta Selatan',
                'province_name' => 'DKI Jakarta',
                'zip_code' => '12130',
            ],
        ];

        Http::fake(function ($request) use ($fixtures) {
            $search = (string) ($request['search'] ?? '');

            foreach ($fixtures as $keyword => $fixture) {
                if (stripos($search, $keyword) !== false) {
                    return Http::response([
                        'meta' => ['code' => 200, 'status' => 'success'],
                        'data' => [$fixture],
                    ]);
                }
            }

            return Http::response(['meta' => ['code' => 404, 'message' => 'not found']], 404);
        });

        $requests = [
            'Tanjungrejo' => [
                'address' => 'Tanjungrejo, Kec. Sukun, Kota Malang, Jawa Timur 65147',
                'village' => 'Tanjungrejo',
                'district' => 'Sukun',
                'city' => 'Kota Malang',
                'province' => 'Jawa Timur',
                'postal_code' => '65147',
                'expected_id' => 46776,
            ],
            'Coblong' => [
                'address' => 'Coblong, Kota Bandung, Jawa Barat 40132',
                'village' => 'Coblong',
                'district' => 'Coblong',
                'city' => 'Kota Bandung',
                'province' => 'Jawa Barat',
                'postal_code' => '40132',
                'expected_id' => 22,
            ],
            'Gubeng' => [
                'address' => 'Gubeng, Kota Surabaya, Jawa Timur 60281',
                'village' => 'Gubeng',
                'district' => 'Gubeng',
                'city' => 'Kota Surabaya',
                'province' => 'Jawa Timur',
                'postal_code' => '60281',
                'expected_id' => 444,
            ],
            'Ampera' => [
                'address' => 'Ampera, Kebayoran Baru, Kota Jakarta Selatan, DKI Jakarta 12130',
                'village' => 'Ampera',
                'district' => 'Kebayoran Baru',
                'city' => 'Kota Jakarta Selatan',
                'province' => 'DKI Jakarta',
                'postal_code' => '12130',
                'expected_id' => 555,
            ],
        ];

        foreach ($requests as $payload) {
            $expectedId = $payload['expected_id'];
            unset($payload['expected_id']);

            $this->postJson('/api/shipping/resolve-destination', $payload)
                ->assertOk()
                ->assertJsonPath('data.matched', true)
                ->assertJsonPath('data.destination.id', $expectedId);
        }
    }

    public function test_resolve_destination_validates_region_instead_of_first_result(): void
    {
        $this->configureRajaOngkir();

        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'id' => 777,
                        'label' => 'AMPERA, MEDAN BARAT, KOTA MEDAN, SUMATERA UTARA',
                        'province_name' => 'Sumatera Utara',
                        'city_name' => 'Kota Medan',
                        'district_name' => 'Medan Barat',
                        'subdistrict_name' => 'Ampera',
                        'zip_code' => '20111',
                    ],
                    [
                        'id' => 555,
                        'label' => 'AMPERA, KEBAYORAN BARU, KOTA JAKARTA SELATAN, DKI JAKARTA',
                        'province_name' => 'DKI Jakarta',
                        'city_name' => 'Kota Jakarta Selatan',
                        'district_name' => 'Kebayoran Baru',
                        'subdistrict_name' => 'Ampera',
                        'zip_code' => '12130',
                    ],
                ],
            ]),
        ]);

        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Ampera, Kebayoran Baru, Kota Jakarta Selatan, DKI Jakarta',
            'village' => 'Ampera',
            'district' => 'Kebayoran Baru',
            'city' => 'Jakarta Selatan',
            'province' => 'DKI Jakarta',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', true)
            ->assertJsonPath('data.destination.id', 555);
    }

    public function test_resolve_destination_reports_ambiguous_match_for_manual_selection(): void
    {
        $this->configureRajaOngkir();

        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'id' => 101,
                        'label' => 'CIBUNTU, SUKAMAJU, KOTA BANDUNG, JAWA BARAT',
                        'province_name' => 'Jawa Barat',
                        'city_name' => 'Kota Bandung',
                        'district_name' => 'Sukamaju',
                        'subdistrict_name' => 'Cibuntu',
                        'zip_code' => '40252',
                    ],
                    [
                        'id' => 102,
                        'label' => 'CIGAGAK, SUKAMAJU, KOTA BANDUNG, JAWA BARAT',
                        'province_name' => 'Jawa Barat',
                        'city_name' => 'Kota Bandung',
                        'district_name' => 'Sukamaju',
                        'subdistrict_name' => 'Cigagak',
                        'zip_code' => '40253',
                    ],
                ],
            ]),
        ]);

        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Sukamaju, Kota Bandung, Jawa Barat',
            'district' => 'Sukamaju',
            'city' => 'Kota Bandung',
            'province' => 'Jawa Barat',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', false)
            ->assertJsonPath('data.reason', 'ambiguous')
            ->assertJsonPath('data.destination', null)
            ->assertJsonCount(2, 'data.suggestions');
    }

    public function test_resolve_destination_requires_city_for_region_validation(): void
    {
        $this->configureRajaOngkir();
        Http::fake();

        $this->postJson('/api/shipping/resolve-destination', [
            'village' => 'Bandung',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['city']);

        Http::assertNothingSent();
    }

    public function test_resolve_destination_returns_502_when_provider_fails(): void
    {
        $this->configureRajaOngkir();
        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['message' => 'Provider down'],
            ], 500),
        ]);

        $this->postJson('/api/shipping/resolve-destination', [
            'village' => 'Tanjungrejo',
            'district' => 'Sukun',
            'city' => 'Kota Malang',
            'province' => 'Jawa Timur',
        ])
            ->assertStatus(502)
            ->assertJsonPath('status', 'gagal');
    }

    public function test_resolved_destination_is_used_for_cost_with_warehouse_origin(): void
    {
        $this->configureRajaOngkir();
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'id' => 444,
                        'label' => 'GUBENG, KOTA SURABAYA, JAWA TIMUR',
                        'province_name' => 'Jawa Timur',
                        'city_name' => 'Kota Surabaya',
                        'district_name' => 'Gubeng',
                        'subdistrict_name' => 'Gubeng',
                        'zip_code' => '60281',
                    ],
                ],
            ]),
            'rajaongkir.test/api/v1/calculate/domestic-cost' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'name' => 'JNE',
                        'code' => 'jne',
                        'service' => 'REG',
                        'description' => 'Layanan Reguler',
                        'cost' => 21000,
                        'etd' => '2-3 HARI',
                    ],
                ],
            ]),
        ]);

        $destinationId = $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Gubeng, Kota Surabaya, Jawa Timur',
            'village' => 'Gubeng',
            'district' => 'Gubeng',
            'city' => 'Kota Surabaya',
            'province' => 'Jawa Timur',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', true)
            ->json('data.destination.id');

        $this->postJson('/api/shipping/cost', [
            'destination_id' => $destinationId,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertOk()
            ->assertJsonPath('data.destination_id', 444)
            ->assertJsonPath('data.services.0.cost', 21000);

        Http::assertSent(function ($request) {
            return str_contains($request->url(), '/calculate/domestic-cost')
                && (string) $request['origin'] === '46776'
                && (string) $request['destination'] === '444';
        });
    }

    public function test_resolve_destination_accepts_jakarta_when_city_field_is_province(): void
    {
        $this->configureRajaOngkir();
        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'id' => 17569,
                        'label' => 'RAGUNAN, PASAR MINGGU, JAKARTA SELATAN, DKI JAKARTA, 12550',
                        'province_name' => 'DKI JAKARTA',
                        'city_name' => 'JAKARTA SELATAN',
                        'district_name' => 'PASAR MINGGU',
                        'subdistrict_name' => 'RAGUNAN',
                        'zip_code' => '12550',
                    ],
                ],
            ]),
        ]);

        // Nominatim menaruh provinsi DKI di field city dan kotamadya di district.
        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Ragunan, Pasar Minggu, Jakarta Selatan, Daerah Khusus Ibukota Jakarta',
            'village' => 'Ragunan',
            'district' => 'Jakarta Selatan',
            'city' => 'Daerah Khusus Ibukota Jakarta',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', true)
            ->assertJsonPath('data.destination.id', 17569);
    }

    public function test_resolve_destination_tries_next_component_when_first_results_fail_region(): void
    {
        $this->configureRajaOngkir();
        Http::fake(function ($request) {
            $search = (string) ($request['search'] ?? '');

            if (stripos($search, 'Tanjungrejo') !== false) {
                return Http::response([
                    'meta' => ['code' => 200, 'status' => 'success'],
                    'data' => [
                        [
                            'id' => 39872,
                            'label' => 'TANJUNGREJO, MADIUN, JAWA TIMUR',
                            'province_name' => 'JAWA TIMUR',
                            'city_name' => 'MADIUN',
                            'district_name' => 'MADIUN',
                            'subdistrict_name' => 'TANJUNGREJO',
                            'zip_code' => '63151',
                        ],
                    ],
                ]);
            }

            if (stripos($search, 'Sukun') !== false) {
                return Http::response([
                    'meta' => ['code' => 200, 'status' => 'success'],
                    'data' => [
                        [
                            'id' => 46776,
                            'label' => 'TANJUNGREJO, SUKUN, MALANG, JAWA TIMUR, 65147',
                            'province_name' => 'JAWA TIMUR',
                            'city_name' => 'MALANG',
                            'district_name' => 'SUKUN',
                            'subdistrict_name' => 'TANJUNGREJO',
                            'zip_code' => '65147',
                        ],
                    ],
                ]);
            }

            return Http::response([
                'meta' => ['code' => 404, 'status' => 'error', 'message' => 'Domestic Destinations Data not found'],
            ], 404);
        });

        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Tanjungrejo, Kec. Sukun, Kota Malang, Jawa Timur 65147',
            'village' => 'Tanjungrejo',
            'district' => 'Sukun',
            'city' => 'Kota Malang',
            'province' => 'Jawa Timur',
            'postal_code' => '65147',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', true)
            ->assertJsonPath('data.destination.id', 46776)
            ->assertJsonPath('data.query', 'Sukun');
    }

    public function test_resolve_destination_uses_district_before_village_with_same_name(): void
    {
        $this->configureRajaOngkir();

        Http::fake(function ($request) {
            $search = (string) ($request['search'] ?? '');

            if (stripos($search, 'Cimaung') !== false) {
                return Http::response([
                    'meta' => ['code' => 200, 'status' => 'success'],
                    'data' => [
                        [
                            'id' => 5062,
                            'label' => 'SUKAMAJU, CIMAUNG, BANDUNG, JAWA BARAT, 40374',
                            'province_name' => 'JAWA BARAT',
                            'city_name' => 'BANDUNG',
                            'district_name' => 'CIMAUNG',
                            'subdistrict_name' => 'SUKAMAJU',
                            'zip_code' => '40374',
                        ],
                    ],
                ]);
            }

            if (stripos($search, 'Sukamaju') !== false) {
                return Http::response([
                    'meta' => ['code' => 200, 'status' => 'success'],
                    'data' => [
                        [
                            'id' => 4908,
                            'label' => 'SUKAMAJU, CIBEUNYING KIDUL, BANDUNG, JAWA BARAT, 40121',
                            'province_name' => 'JAWA BARAT',
                            'city_name' => 'BANDUNG',
                            'district_name' => 'CIBEUNYING KIDUL',
                            'subdistrict_name' => 'SUKAMAJU',
                            'zip_code' => '40121',
                        ],
                    ],
                ]);
            }

            return Http::response(['meta' => ['code' => 404, 'message' => 'not found']], 404);
        });

        // Desa Sukamaju ada di banyak kecamatan. Pencarian harus memakai
        // kecamatan Cimaung lebih dulu, bukan desa Sukamaju yang lebih umum.
        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Sukamaju, Kec. Cimaung, Kabupaten Bandung, Jawa Barat 40374',
            'village' => 'Sukamaju',
            'district' => 'Cimaung',
            'city' => 'Kabupaten Bandung',
            'province' => 'Jawa Barat',
            'postal_code' => '40374',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', true)
            ->assertJsonPath('data.destination.id', 5062)
            ->assertJsonPath('data.query', 'Cimaung');
    }

    public function test_resolve_destination_rejects_candidate_from_another_city(): void
    {
        $this->configureRajaOngkir();

        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'id' => 998,
                        'label' => 'COBLONG, CIMAHI TENGAH, CIMAHI, JAWA BARAT',
                        'province_name' => 'JAWA BARAT',
                        'city_name' => 'CIMAHI',
                        'district_name' => 'CIMAHI TENGAH',
                        'subdistrict_name' => 'COBLONG',
                        'zip_code' => '40511',
                    ],
                ],
            ]),
        ]);

        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Coblong, Kota Bandung, Jawa Barat',
            'village' => 'Coblong',
            'district' => 'Coblong',
            'city' => 'Kota Bandung',
            'province' => 'Jawa Barat',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', false)
            ->assertJsonPath('data.reason', 'invalid_region')
            ->assertJsonPath('data.destination', null);
    }

    public function test_resolve_destination_does_not_guess_from_city_alone(): void
    {
        $this->configureRajaOngkir();
        Http::fake();

        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Kota Bandung, Jawa Barat',
            'city' => 'Kota Bandung',
            'province' => 'Jawa Barat',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', false)
            ->assertJsonPath('data.reason', 'incomplete_address')
            ->assertJsonPath('data.destination', null);

        Http::assertNothingSent();
    }

    public function test_resolve_destination_uses_district_for_jakarta_kecamatan(): void
    {
        $this->configureRajaOngkir();

        Http::fake([
            'rajaongkir.test/api/v1/destination/domestic-destination*' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'id' => 17569,
                        'label' => 'RAGUNAN, PASAR MINGGU, JAKARTA SELATAN, DKI JAKARTA, 12550',
                        'province_name' => 'DKI JAKARTA',
                        'city_name' => 'JAKARTA SELATAN',
                        'district_name' => 'PASAR MINGGU',
                        'subdistrict_name' => 'RAGUNAN',
                        'zip_code' => '12550',
                    ],
                ],
            ]),
        ]);

        $this->postJson('/api/shipping/resolve-destination', [
            'address' => 'Ragunan, Pasar Minggu, Jakarta Selatan, DKI Jakarta 12550',
            'village' => 'Ragunan',
            'district' => 'Pasar Minggu',
            'city' => 'Jakarta Selatan',
            'province' => 'DKI Jakarta',
            'postal_code' => '12550',
        ])
            ->assertOk()
            ->assertJsonPath('data.matched', true)
            ->assertJsonPath('data.destination.id', 17569)
            ->assertJsonPath('data.query', 'Pasar Minggu');
    }

    public function test_shipping_cost_trims_origin_id_before_sending_to_provider(): void
    {
        Cache::flush();
        $this->configureRajaOngkir();
        config(['services.rajaongkir.origin_id' => ' 46776 ']);
        $this->fakeDomesticCost(15000);
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ])
            ->assertOk()
            ->assertJsonPath('data.services.0.cost', 15000);

        Http::assertSent(function ($request) {
            return str_contains($request->url(), '/calculate/domestic-cost')
                && (string) $request['origin'] === '46776';
        });
    }

    public function test_shipping_cost_reports_exhausted_daily_quota_clearly(): void
    {
        Cache::flush();
        $this->configureRajaOngkir();
        Http::fake([
            'rajaongkir.test/api/v1/calculate/domestic-cost' => Http::response([
                'meta' => [
                    'message' => 'Daily limit exceeded',
                    'code' => 429,
                    'status' => 'error',
                ],
                'data' => null,
            ], 429),
        ]);
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        $response = $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 1],
            ],
        ]);

        $response->assertStatus(429)->assertJsonPath('status', 'gagal');
        $this->assertStringContainsString(
            'Kuota layanan pengiriman hari ini telah habis',
            $response->json('message')
        );
        $this->assertStringNotContainsString('test-key', $response->getContent());
    }

    private function configureRajaOngkir(): void
    {
        config([
            'services.rajaongkir.enabled' => true,
            'services.rajaongkir.key' => 'test-key',
            'services.rajaongkir.base_url' => 'https://rajaongkir.test/api/v1',
            'services.rajaongkir.origin_id' => '46776',
            'services.rajaongkir.timeout' => 5,
            'services.rajaongkir.cache_ttl' => 0,
        ]);
    }

    private function fakeDomesticCost(int $cost = 15000): void
    {
        Http::fake([
            'rajaongkir.test/api/v1/calculate/domestic-cost' => Http::response([
                'meta' => ['code' => 200, 'status' => 'success'],
                'data' => [
                    [
                        'name' => 'JNE',
                        'code' => 'jne',
                        'service' => 'REG',
                        'description' => 'Layanan Reguler',
                        'cost' => $cost,
                        'etd' => '2-3 HARI',
                    ],
                ],
            ]),
        ]);
    }
}
