<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminImageUpdateTest extends TestCase
{
    use RefreshDatabase;

    private function createProduct(string $gambar = 'products/lama.jpg'): Product
    {
        return Product::create([
            'nama' => 'Produk Uji Gambar',
            'harga' => 15000,
            'kategori' => 'Sayuran',
            'stok' => 10,
            'tersedia' => true,
            'satuan_jual' => 'kg',
            'mudah_rusak' => true,
            'gambar' => $gambar,
        ]);
    }

    private function createCategory(string $gambar = 'categories/lama.png'): Category
    {
        return Category::create([
            'nama_kategori' => 'Sayuran',
            'gambar' => $gambar,
        ]);
    }

    public function test_guest_cannot_update_product_or_category_image(): void
    {
        $product = $this->createProduct();
        $category = $this->createCategory();

        $this->post("/admin/products/{$product->id}/update-image", [
            'gambar' => 'products/disusupi.jpg',
        ])->assertRedirect('/admin/login');

        $this->post("/admin/categories/{$category->id}/update-image", [
            'gambar' => 'categories/disusupi.png',
        ])->assertRedirect('/admin/login');

        $this->assertSame('products/lama.jpg', $product->fresh()->gambar);
        $this->assertSame('categories/lama.png', $category->fresh()->gambar);
    }

    public function test_non_admin_cannot_update_product_or_category_image(): void
    {
        $customer = User::factory()->create(['role' => 'customer']);
        $product = $this->createProduct();
        $category = $this->createCategory();

        $this->actingAs($customer)
            ->post("/admin/products/{$product->id}/update-image", [
                'gambar' => 'products/disusupi.jpg',
            ])
            ->assertForbidden();

        $this->actingAs($customer)
            ->post("/admin/categories/{$category->id}/update-image", [
                'gambar' => 'categories/disusupi.png',
            ])
            ->assertForbidden();

        $this->assertSame('products/lama.jpg', $product->fresh()->gambar);
        $this->assertSame('categories/lama.png', $category->fresh()->gambar);
    }

    public function test_admin_can_update_product_image(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $product = $this->createProduct();

        $this->actingAs($admin)
            ->post("/admin/products/{$product->id}/update-image", [
                'gambar' => 'products/baru.jpg',
            ])
            ->assertRedirect("/admin/products/{$product->id}/edit")
            ->assertSessionHas('success', 'Gambar produk berhasil diperbarui.');

        $this->assertSame('products/baru.jpg', $product->fresh()->gambar);
    }

    public function test_admin_can_update_category_image(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $category = $this->createCategory();

        $this->actingAs($admin)
            ->post("/admin/categories/{$category->id}/update-image", [
                'gambar' => 'categories/baru.png',
            ])
            ->assertRedirect("/admin/categories/{$category->id}/edit")
            ->assertSessionHas('success', 'Gambar kategori berhasil diperbarui.');

        $this->assertSame('categories/baru.png', $category->fresh()->gambar);
    }
}
