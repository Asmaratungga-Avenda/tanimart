<?php

namespace Tests\Feature;

use App\Models\ProductRating;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Support\CheckoutFixtures;
use Tests\TestCase;

class ProductRatingReplyTest extends TestCase
{
    use CheckoutFixtures;
    use RefreshDatabase;

    public function test_admin_can_reply_to_and_update_product_review(): void
    {
        $product = $this->createProduct(['nama' => 'Bayam Ulasan']);
        $customer = $this->createPelanggan(['name' => 'Sari']);
        $admin = User::factory()->create(['name' => 'Admin Toko', 'role' => 'admin']);

        $rating = ProductRating::create([
            'product_id' => $product->id,
            'user_id' => $customer->id,
            'rating' => 5,
            'ulasan' => 'Segar sekali.',
        ]);

        $this->getJson("/api/produk/{$product->id}/rating")
            ->assertOk()
            ->assertJsonPath('data.ulasan.0.balasan_admin', null)
            ->assertJsonPath('data.ulasan.0.dibalas_at', null);

        app('auth')->forgetGuards();
        $this->withToken('');
        $this->postJson("/api/produk/{$product->id}/rating/{$rating->id}/balasan", [
            'balasan_admin' => 'Terima kasih sudah berbelanja.',
        ])->assertUnauthorized();

        $this->authenticateAs($customer);
        $this->postJson("/api/produk/{$product->id}/rating/{$rating->id}/balasan", [
            'balasan_admin' => 'Terima kasih sudah berbelanja.',
        ])->assertForbidden();

        $this->authenticateAs($admin);
        $this->postJson("/api/produk/{$product->id}/rating/{$rating->id}/balasan", [
            'balasan_admin' => '   ',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['balasan_admin']);

        $this->postJson("/api/produk/{$product->id}/rating/{$rating->id}/balasan", [
            'balasan_admin' => str_repeat('a', 1001),
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['balasan_admin']);

        $this->postJson("/api/produk/{$product->id}/rating/{$rating->id}/balasan", [
            'balasan_admin' => '  Terima kasih sudah berbelanja.  ',
        ])->assertOk()
            ->assertJsonPath('data.ulasan.0.balasan_admin', 'Terima kasih sudah berbelanja.')
            ->assertJsonPath('data.ulasan.0.dibalas_at', fn ($value) => is_string($value) && $value !== '');

        $rating->refresh();
        $this->assertSame('Terima kasih sudah berbelanja.', $rating->balasan_admin);
        $this->assertSame($admin->id, $rating->dibalas_oleh);
        $this->assertNotNull($rating->dibalas_at);

        $this->postJson("/api/produk/{$product->id}/rating/{$rating->id}/balasan", [
            'balasan_admin' => 'Silakan mampir lagi.',
        ])->assertOk()
            ->assertJsonPath('data.ulasan.0.balasan_admin', 'Silakan mampir lagi.');

        $this->assertSame('Silakan mampir lagi.', $rating->fresh()->balasan_admin);

        $this->getJson("/api/produk/{$product->id}/rating")
            ->assertOk()
            ->assertJsonPath('data.ulasan.0.balasan_admin', 'Silakan mampir lagi.')
            ->assertJsonPath('data.ulasan.0.dibalas_at', fn ($value) => is_string($value) && $value !== '');
    }

    public function test_reply_returns_404_for_unknown_or_mismatched_review(): void
    {
        $product = $this->createProduct();
        $otherProduct = $this->createProduct(['nama' => 'Produk Lain']);
        $customer = $this->createPelanggan();
        $admin = User::factory()->create(['role' => 'admin']);

        $rating = ProductRating::create([
            'product_id' => $otherProduct->id,
            'user_id' => $customer->id,
            'rating' => 4,
            'ulasan' => 'Cukup baik.',
        ]);

        $this->authenticateAs($admin);

        $this->postJson("/api/produk/999999/rating/{$rating->id}/balasan", [
            'balasan_admin' => 'Terima kasih.',
        ])->assertNotFound();

        $this->postJson("/api/produk/{$product->id}/rating/{$rating->id}/balasan", [
            'balasan_admin' => 'Terima kasih.',
        ])->assertNotFound();

        $this->assertNull($rating->fresh()->balasan_admin);
    }

    public function test_admin_can_open_product_ratings_page(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);

        $this->actingAs($admin)
            ->get('/admin/product-ratings')
            ->assertSuccessful();
    }
}
