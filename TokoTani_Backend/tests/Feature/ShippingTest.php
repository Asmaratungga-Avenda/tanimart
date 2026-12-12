<?php

namespace Tests\Feature;

use App\Models\Courier;
use App\Models\Order;
use Illuminate\Foundation\Testing\RefreshDatabase;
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
                && (string) $request['origin'] === 'origin-test';
        });
    }

    public function test_shipping_cost_uses_default_weight_when_product_weight_is_missing(): void
    {
        $this->configureRajaOngkir();
        $this->fakeDomesticCost();
        $this->createCourier(['kode' => 'jne']);
        config(['shipping.default_weight_gram' => 1000]);
        $product = $this->createProduct();

        $this->postJson('/api/shipping/cost', [
            'destination_id' => 12345,
            'couriers' => ['jne'],
            'items' => [
                ['product_id' => $product->id, 'quantity' => 2],
            ],
        ])
            ->assertOk()
            ->assertJsonPath('data.weight_gram', 2000);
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
            'services.rajaongkir.origin_id' => 'origin-a',
        ]);
        $this->createCourier(['kode' => 'jne']);
        $product = $this->createProduct(['berat_gram' => 500]);

        Http::fake(function ($request) {
            $origin = (string) $request['origin'];
            $cost = $origin === 'origin-a' ? 10000 : 20000;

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

        config(['services.rajaongkir.origin_id' => 'origin-b']);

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
            ->assertJsonPath('message', 'Layanan sedang gangguan');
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

    private function configureRajaOngkir(): void
    {
        config([
            'services.rajaongkir.enabled' => true,
            'services.rajaongkir.key' => 'test-key',
            'services.rajaongkir.base_url' => 'https://rajaongkir.test/api/v1',
            'services.rajaongkir.origin_id' => 'origin-test',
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
