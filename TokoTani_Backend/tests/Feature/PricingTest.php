<?php

namespace Tests\Feature;

use App\Models\Product;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\Support\CheckoutFixtures;
use Tests\TestCase;

class PricingTest extends TestCase
{
    use CheckoutFixtures;
    use RefreshDatabase;

    private function productPayload(array $overrides = []): array
    {
        return array_merge([
            'nama' => 'Produk Harga Dinamis',
            'harga' => 10000,
            'kategori' => 'Sayuran',
            'stok' => 10,
            'tersedia' => true,
            'deskripsi' => 'Produk untuk pengujian harga dinamis.',
            'satuan_jual' => 'kg',
            'berat_gram' => 1000,
            'mudah_rusak' => false,
        ], $overrides);
    }

    public function test_harga_normal_pada_hari_kerja_di_luar_jam_sibuk(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-12-14 10:00:00'));

        $product = $this->createProduct(['harga' => 10000]);

        $this->assertSame(10000, $product->harga_akhir);
        $this->assertFalse($product->is_promo);
        $this->assertFalse($product->is_kenaikan_harga);

        $this->getJson("/api/produk/{$product->id}")
            ->assertOk()
            ->assertJsonPath('data.harga', 10000)
            ->assertJsonPath('data.harga_akhir', 10000)
            ->assertJsonPath('data.is_promo', false)
            ->assertJsonPath('data.is_kenaikan_harga', false);
    }

    public function test_kenaikan_harga_otomatis_pada_jam_sibuk_hari_kerja(): void
    {
        $product = $this->createProduct(['harga' => 10000]);

        $cases = [
            '2026-12-14 17:59:00' => [10000, false],
            '2026-12-14 18:00:00' => [11000, true],
            '2026-12-14 20:59:00' => [11000, true],
            '2026-12-14 21:00:00' => [10000, false],
        ];

        foreach ($cases as $time => [$expectedPrice, $expectedIncrease]) {
            Carbon::setTestNow(Carbon::parse($time));

            $this->assertSame($expectedPrice, $product->harga_akhir, $time);
            $this->assertSame($expectedIncrease, $product->is_kenaikan_harga, $time);
            $this->assertFalse($product->is_promo, $time);
        }
    }

    public function test_kenaikan_harga_otomatis_berlaku_sepanjang_hari_akhir_pekan(): void
    {
        $product = $this->createProduct(['harga' => 10000]);

        foreach (['2026-12-19 10:00:00', '2026-12-20 22:00:00'] as $time) {
            Carbon::setTestNow(Carbon::parse($time));

            $this->assertSame(11000, $product->harga_akhir, $time);
            $this->assertTrue($product->is_kenaikan_harga, $time);
            $this->assertFalse($product->is_promo, $time);
        }
    }

    public function test_diskon_hanya_berlaku_selama_periode_promo_dan_mengunci_harga(): void
    {
        $product = $this->createProduct([
            'harga' => 10000,
            'harga_diskon' => 8000,
            'promo_mulai' => Carbon::parse('2026-12-14 00:00:00'),
            'promo_selesai' => Carbon::parse('2026-12-16 23:59:59'),
        ]);

        // Sebelum promo dimulai: Minggu (akhir pekan) memakai harga naik 10%.
        Carbon::setTestNow(Carbon::parse('2026-12-13 10:00:00'));
        $this->assertFalse($product->is_promo);
        $this->assertTrue($product->is_kenaikan_harga);
        $this->assertSame(11000, $product->harga_akhir);

        // Di dalam periode promo pada hari kerja biasa.
        Carbon::setTestNow(Carbon::parse('2026-12-14 10:00:00'));
        $this->assertTrue($product->is_promo);
        $this->assertFalse($product->is_kenaikan_harga);
        $this->assertSame(8000, $product->harga_akhir);

        // Di dalam periode promo pada jam sibuk: harga promo tetap diprioritaskan.
        Carbon::setTestNow(Carbon::parse('2026-12-15 19:00:00'));
        $this->assertTrue($product->is_promo);
        $this->assertFalse($product->is_kenaikan_harga);
        $this->assertSame(8000, $product->harga_akhir);

        // Setelah promo berakhir: kembali ke harga normal.
        Carbon::setTestNow(Carbon::parse('2026-12-17 10:00:00'));
        $this->assertFalse($product->is_promo);
        $this->assertFalse($product->is_kenaikan_harga);
        $this->assertSame(10000, $product->harga_akhir);
    }

    public function test_api_menolak_diskon_dan_periode_promo_yang_tidak_valid(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-12-14 10:00:00'));

        $this->postJson('/api/produk', $this->productPayload([
            'harga_diskon' => 10000,
        ]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['harga_diskon']);

        $this->postJson('/api/produk', $this->productPayload([
            'harga_diskon' => 0,
        ]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['harga_diskon']);

        $this->postJson('/api/produk', $this->productPayload([
            'harga_diskon' => 8000,
            'promo_mulai' => '2026-12-16 00:00:00',
            'promo_selesai' => '2026-12-14 23:59:59',
        ]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['promo_selesai']);
    }

    public function test_api_admin_dapat_mengatur_dan_memperbarui_diskon_serta_periode_promo(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-12-14 10:00:00'));

        $created = $this->postJson('/api/produk', $this->productPayload([
            'harga_diskon' => 7500,
            'promo_mulai' => '2026-12-14 00:00:00',
            'promo_selesai' => '2026-12-20 23:59:59',
        ]))
            ->assertCreated()
            ->assertJsonPath('data.harga_diskon', 7500)
            ->assertJsonPath('data.harga_akhir', 7500)
            ->assertJsonPath('data.is_promo', true)
            ->assertJsonPath('data.is_kenaikan_harga', false);

        $productId = (int) $created->json('data.id');

        // Memperbarui diskon saja tetap membandingkan dengan harga produk yang ada.
        $this->putJson("/api/produk/{$productId}", ['harga_diskon' => 8000])
            ->assertOk()
            ->assertJsonPath('data.harga_diskon', 8000)
            ->assertJsonPath('data.harga_akhir', 8000)
            ->assertJsonPath('data.is_promo', true);

        // Harga normal tidak boleh diturunkan hingga sama atau di bawah diskon.
        $this->putJson("/api/produk/{$productId}", ['harga' => 8000])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['harga']);

        // Diskon tidak boleh menyamai atau melebihi harga produk.
        $this->putJson("/api/produk/{$productId}", ['harga_diskon' => 10000])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['harga_diskon']);

        // Tanggal selesai tidak boleh mendahului tanggal mulai yang tersimpan.
        $this->putJson("/api/produk/{$productId}", [
            'promo_selesai' => '2026-12-13 23:59:59',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['promo_selesai']);

        // Tanggal mulai tidak boleh melewati tanggal selesai yang tersimpan.
        $this->putJson("/api/produk/{$productId}", [
            'promo_mulai' => '2026-12-21 00:00:00',
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['promo_mulai']);

        $this->putJson("/api/produk/{$productId}", [
            'promo_mulai' => '2026-12-15 00:00:00',
            'promo_selesai' => '2026-12-18 23:59:59',
        ])->assertOk();
    }

    public function test_keranjang_dan_checkout_memakai_harga_diskon_dari_server(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-12-14 10:00:00'));

        $customer = $this->createPelanggan();
        $this->authenticateAs($customer);

        $product = $this->createProduct([
            'harga' => 10000,
            'harga_diskon' => 8000,
            'stok' => 10,
            'promo_mulai' => Carbon::parse('2026-12-14 00:00:00'),
            'promo_selesai' => Carbon::parse('2026-12-16 23:59:59'),
        ]);
        $courier = $this->createCourier(['tarif' => 5000]);
        $payment = $this->createPaymentMethod();

        $this->postJson('/api/keranjang', [
            'product_id' => $product->id,
            'quantity' => 2,
        ])->assertCreated();

        $this->getJson('/api/keranjang')
            ->assertOk()
            ->assertJsonPath('data.subtotal', 16000)
            ->assertJsonPath('data.items.0.harga', 8000)
            ->assertJsonPath('data.items.0.produk.is_promo', true)
            ->assertJsonPath('data.items.0.produk.harga_normal', 10000);

        $this->postJson('/api/checkout', $this->checkoutPayload(
            $product,
            $courier,
            $payment,
            now()->toDateString(),
            2,
        ))
            ->assertCreated()
            ->assertJsonPath('data.subtotal', 16000)
            ->assertJsonPath('data.ongkir', 5000)
            ->assertJsonPath('data.total_harga', 21000)
            ->assertJsonPath('data.items.0.harga_satuan', 8000)
            ->assertJsonPath('data.items.0.subtotal', 16000);

        $this->assertDatabaseHas('order_items', [
            'product_id' => $product->id,
            'quantity' => 2,
            'harga_satuan' => 8000,
            'subtotal' => 16000,
        ]);
    }

    public function test_checkout_pada_akhir_pekan_memakai_harga_naik_otomatis(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-12-19 10:00:00'));

        $customer = $this->createPelanggan();
        $this->authenticateAs($customer);

        $product = $this->createProduct(['harga' => 10000, 'stok' => 10]);
        $courier = $this->createCourier(['tarif' => 5000]);
        $payment = $this->createPaymentMethod();

        $this->getJson("/api/produk/{$product->id}")
            ->assertOk()
            ->assertJsonPath('data.harga_akhir', 11000)
            ->assertJsonPath('data.is_kenaikan_harga', true);

        $this->postJson('/api/checkout', $this->checkoutPayload(
            $product,
            $courier,
            $payment,
            now()->toDateString(),
            2,
        ))
            ->assertCreated()
            ->assertJsonPath('data.subtotal', 22000)
            ->assertJsonPath('data.ongkir', 5000)
            ->assertJsonPath('data.total_harga', 27000)
            ->assertJsonPath('data.items.0.harga_satuan', 11000)
            ->assertJsonPath('data.items.0.subtotal', 22000);

        $this->assertDatabaseHas('order_items', [
            'product_id' => $product->id,
            'quantity' => 2,
            'harga_satuan' => 11000,
            'subtotal' => 22000,
        ]);
    }
}
