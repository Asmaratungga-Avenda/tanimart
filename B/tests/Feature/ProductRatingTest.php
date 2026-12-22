<?php

namespace Tests\Feature;

use App\Models\Order;
use App\Models\Product;
use App\Models\ProductRating;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Support\CheckoutFixtures;
use Tests\TestCase;

class ProductRatingTest extends TestCase
{
    use CheckoutFixtures;
    use RefreshDatabase;

    private function createOrderWithProduct(
        $customer,
        Product $product,
        string $status = 'menunggu_pembayaran'
    ): Order {
        $courier = $this->createCourier();
        $paymentMethod = $this->createPaymentMethod();

        $order = Order::create([
            'customer_id' => $customer->id,
            'nama_penerima' => $customer->name,
            'alamat_penerima' => 'Jl. Pengujian No. 10',
            'kurir_id' => $courier->id,
            'payment_method_id' => $paymentMethod->id,
            'subtotal' => $product->harga,
            'ongkir' => $courier->tarif,
            'total_harga' => $product->harga + $courier->tarif,
            'status' => $status,
            'tanggal_antar' => now()->toDateString(),
        ]);

        $order->items()->create([
            'product_id' => $product->id,
            'nama_produk' => $product->nama,
            'quantity' => 1,
            'harga_satuan' => $product->harga,
            'subtotal' => $product->harga,
        ]);

        return $order;
    }

    public function test_pelanggan_dapat_memberi_dan_memperbarui_rating_produk(): void
    {
        $product = $this->createProduct(['nama' => 'Tomat Rating']);
        $customer = $this->createPelanggan(['name' => 'Sari Pelanggan']);

        app('auth')->forgetGuards();
        $this->withToken('');
        $this->postJson("/api/produk/{$product->id}/rating", [
            'rating' => 5,
            'ulasan' => 'Segar dan manis.',
        ])->assertUnauthorized();

        $this->authenticateAs($customer);

        // Sebelum checkout tidak boleh memberi rating.
        $this->postJson("/api/produk/{$product->id}/rating", [
            'rating' => 5,
            'ulasan' => 'Segar dan manis.',
        ])
            ->assertForbidden()
            ->assertJsonPath('message', 'Rating hanya dapat diberikan setelah pesanan selesai dikirim.');

        // Pesanan yang belum selesai dikirim maupun dibatalkan tidak mengizinkan rating.
        foreach ([
            'dibatalkan',
            'menunggu_pembayaran',
            'menunggu_konfirmasi',
            'dibayar',
            'diproses',
            'dikirim',
            'tiba',
        ] as $status) {
            $this->createOrderWithProduct($customer, $product, $status);
            $this->postJson("/api/produk/{$product->id}/rating", [
                'rating' => 5,
            ])
                ->assertForbidden()
                ->assertJsonPath('message', 'Rating hanya dapat diberikan setelah pesanan selesai dikirim.');
        }

        // Setelah pesanan selesai dikirim, pelanggan dapat memberi dan memperbarui rating.
        $this->createOrderWithProduct($customer, $product, 'selesai');

        $this->postJson("/api/produk/{$product->id}/rating", [
            'rating' => 5,
            'ulasan' => '  Segar dan manis.  ',
        ])
            ->assertCreated()
            ->assertJsonPath('data.rating_rata_rata', 5)
            ->assertJsonPath('data.jumlah_rating', 1)
            ->assertJsonPath('data.rating_saya.rating', 5)
            ->assertJsonPath('data.rating_saya.ulasan', 'Segar dan manis.')
            ->assertJsonPath('data.ulasan.0.nama', 'Sari Pelanggan');

        $this->assertDatabaseCount('product_ratings', 1);

        // Satu pelanggan hanya punya satu rating per produk; kiriman berikutnya memperbarui.
        $this->postJson("/api/produk/{$product->id}/rating", [
            'rating' => 3,
            'ulasan' => '',
        ])
            ->assertOk()
            ->assertJsonPath('data.rating_rata_rata', 3)
            ->assertJsonPath('data.jumlah_rating', 1)
            ->assertJsonPath('data.rating_saya.rating', 3)
            ->assertJsonPath('data.rating_saya.ulasan', null);

        $this->assertDatabaseCount('product_ratings', 1);
        $this->assertDatabaseHas('product_ratings', [
            'product_id' => $product->id,
            'user_id' => $customer->id,
            'rating' => 3,
            'ulasan' => null,
        ]);
    }

    public function test_rating_produk_divalidasi_dan_produk_harus_ada(): void
    {
        $product = $this->createProduct();
        $customer = $this->createPelanggan();
        $this->authenticateAs($customer);

        foreach ([0, 6, 'bintang'] as $invalid) {
            $this->postJson("/api/produk/{$product->id}/rating", [
                'rating' => $invalid,
            ])
                ->assertUnprocessable()
                ->assertJsonValidationErrors(['rating']);
        }

        $this->postJson("/api/produk/{$product->id}/rating", [
            'rating' => 4,
            'ulasan' => str_repeat('a', 1001),
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['ulasan']);

        $this->postJson('/api/produk/999999/rating', ['rating' => 4])
            ->assertNotFound();

        $this->getJson('/api/produk/999999/rating')
            ->assertNotFound();
    }

    public function test_ringkasan_rating_dan_ulasan_dikembalikan_di_api_produk(): void
    {
        $product = $this->createProduct(['nama' => 'Cabai Rating']);
        $sari = $this->createPelanggan(['name' => 'Sari']);
        $budi = $this->createPelanggan(['name' => 'Budi']);

        ProductRating::create([
            'product_id' => $product->id,
            'user_id' => $sari->id,
            'rating' => 5,
            'ulasan' => 'Bagus sekali.',
        ]);
        ProductRating::create([
            'product_id' => $product->id,
            'user_id' => $budi->id,
            'rating' => 4,
            'ulasan' => null,
        ]);

        $this->getJson("/api/produk/{$product->id}")
            ->assertOk()
            ->assertJsonPath('data.rating_rata_rata', 4.5)
            ->assertJsonPath('data.jumlah_rating', 2)
            ->assertJsonMissingPath('data.ratings_count')
            ->assertJsonMissingPath('data.ratings_avg_rating');

        $this->getJson('/api/produk')
            ->assertOk()
            ->assertJsonPath('data.0.rating_rata_rata', 4.5)
            ->assertJsonPath('data.0.jumlah_rating', 2);

        $this->getJson("/api/produk/{$product->id}/rating")
            ->assertOk()
            ->assertJsonPath('data.rating_rata_rata', 4.5)
            ->assertJsonPath('data.jumlah_rating', 2)
            ->assertJsonPath('data.rating_saya', null)
            ->assertJsonCount(2, 'data.ulasan')
            ->assertJsonFragment(['nama' => 'Sari', 'rating' => 5, 'ulasan' => 'Bagus sekali.'])
            ->assertJsonFragment(['nama' => 'Budi', 'rating' => 4, 'ulasan' => null]);

        $this->authenticateAs($budi);
        $this->getJson("/api/produk/{$product->id}/rating")
            ->assertOk()
            ->assertJsonPath('data.rating_saya.rating', 4)
            ->assertJsonPath('data.rating_saya.nama', 'Budi');
    }
}
