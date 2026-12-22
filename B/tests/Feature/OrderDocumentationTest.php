<?php

namespace Tests\Feature;

use App\Models\Courier;
use App\Models\Order;
use App\Models\OrderDocumentation;
use App\Models\PaymentMethod;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\Support\AuthenticatedApiRequests;
use Tests\TestCase;

class OrderDocumentationTest extends TestCase
{
    use AuthenticatedApiRequests;
    use RefreshDatabase;

    private function createCustomer(): User
    {
        return User::factory()->create(['role' => 'customer']);
    }

    private function createAdmin(): User
    {
        return User::factory()->create(['role' => 'admin']);
    }

    private function createOrderFor(User $customer, string $status = 'dikirim'): Order
    {
        $courier = Courier::create([
            'nama' => 'Kurir Dokumentasi '.Str::random(6),
            'tarif' => 10000,
            'aktif' => true,
        ]);
        $payment = PaymentMethod::create([
            'nama' => 'Pembayaran Dokumentasi '.Str::random(6),
            'aktif' => true,
        ]);

        return Order::create([
            'customer_id' => $customer->id,
            'pelanggan_id' => $customer->id,
            'nama_penerima' => 'Penerima Uji',
            'alamat_penerima' => 'Jl. Pengujian No. 1',
            'kurir_id' => $courier->id,
            'payment_method_id' => $payment->id,
            'subtotal' => 10000,
            'ongkir' => 10000,
            'total_harga' => 20000,
            'status' => $status,
            'payment_status' => 'lunas',
            'tanggal_antar' => now()->toDateString(),
        ]);
    }

    public function test_owner_can_upload_documentation_for_all_paid_order_statuses(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $this->authenticateAs($owner);

        foreach (['dibayar', 'diproses', 'dikirim', 'tiba', 'selesai'] as $status) {
            $order = $this->createOrderFor($owner, $status);

            $this->post("/api/pesanan/{$order->id}/dokumentasi", [
                'photos' => [UploadedFile::fake()->image("status-{$status}.jpg", 40, 40)],
            ])->assertCreated()
                ->assertJsonPath('status', 'sukses')
                ->assertJsonPath('data.documentation.order_id', $order->id);
        }

        $this->assertDatabaseCount('order_documentations', 5);
        $this->assertCount(5, Storage::disk('local')->allFiles());
    }

    public function test_owner_cannot_upload_documentation_for_unpaid_or_cancelling_order_statuses(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $this->authenticateAs($owner);

        foreach (['menunggu_pembayaran', 'menunggu_konfirmasi', 'pending_cancellation'] as $status) {
            $order = $this->createOrderFor($owner, $status);

            $this->post("/api/pesanan/{$order->id}/dokumentasi", [
                'photos' => [UploadedFile::fake()->image("status-{$status}.jpg", 40, 40)],
            ])->assertStatus(409)
                ->assertJsonPath('success', false)
                ->assertJsonPath('status', 'gagal')
                ->assertJsonPath('code', '409');
        }

        $this->assertDatabaseCount('order_documentations', 0);
        $this->assertCount(0, Storage::disk('local')->allFiles());
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_order_status_is_rechecked_after_locking_before_documentation_is_saved(): void
    {
        Storage::fake('local');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner, 'dikirim');
        $this->authenticateAs($owner);

        $statusChanged = false;
        Order::retrieved(function (Order $retrievedOrder) use ($order, &$statusChanged): void {
            if (! $statusChanged && $retrievedOrder->is($order)) {
                DB::table('orders')
                    ->where('id', $order->id)
                    ->update(['status' => 'pending_cancellation']);
                $statusChanged = true;
            }
        });

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('berubah-status.png', 40, 40)],
        ])->assertStatus(409)
            ->assertJsonPath('success', false)
            ->assertJsonPath('status', 'gagal');

        $this->assertTrue($statusChanged);
        $this->assertSame(
            'pending_cancellation',
            DB::table('orders')->where('id', $order->id)->value('status')
        );
        $this->assertDatabaseCount('order_documentations', 0);
        $this->assertCount(0, Storage::disk('local')->allFiles());
    }

    public function test_cancelled_order_cannot_receive_documentation(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner, 'dibatalkan');
        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('dibatalkan.jpg', 40, 40)],
        ])->assertStatus(409)
            ->assertJsonPath('success', false)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonPath('code', '409');

        $this->assertDatabaseCount('order_documentations', 0);
        $this->assertCount(0, Storage::disk('local')->allFiles());
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_guest_cannot_access_order_documentation_endpoints(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $documentation = OrderDocumentation::create([
            'order_id' => $order->id,
            'user_id' => $owner->id,
            'disk' => 'local',
            'path' => "order-documentations/{$order->id}/".Str::uuid().'.jpg',
            'original_filename' => 'foto.jpg',
            'mime_type' => 'image/jpeg',
            'file_size' => 100,
        ]);
        Storage::disk('local')->put($documentation->path, 'dummy');

        $this->withoutHeader('Authorization');
        $this->withHeader('Accept', 'application/json');
        app('auth')->forgetGuards();

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('foto.jpg', 20, 20)],
        ])->assertUnauthorized();

        $this->getJson("/api/pesanan/{$order->id}/dokumentasi")->assertUnauthorized();
        $this->getJson("/api/pesanan/{$order->id}/dokumentasi/{$documentation->id}/file")->assertUnauthorized();

        $this->assertDatabaseCount('order_documentations', 1);
        $this->assertCount(1, Storage::disk('local')->allFiles());
    }

    public function test_owner_can_upload_documentation_to_private_storage_and_view_it(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $this->authenticateAs($owner);

        $response = $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('kondisi-barang.jpg', 120, 120)],
            'description' => 'Barang diterima dalam kondisi baik',
        ]);

        $response->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('code', '201')
            ->assertJsonPath('data.documentation.order_id', $order->id)
            ->assertJsonPath('data.documentation.user_id', $owner->id)
            ->assertJsonPath('data.documentation.disk', null)
            ->assertJsonMissingPath('data.documentation.path')
            ->assertJsonPath('data.documentation.original_filename', 'kondisi-barang.jpg')
            ->assertJsonPath('data.documentation.mime_type', 'image/jpeg')
            ->assertJsonPath('data.documentation.description', 'Barang diterima dalam kondisi baik');

        $documentation = OrderDocumentation::firstOrFail();

        $this->assertSame($order->id, $documentation->order_id);
        $this->assertSame($owner->id, $documentation->user_id);
        $this->assertSame('local', $documentation->disk);
        $this->assertSame('image/jpeg', $documentation->mime_type);
        $this->assertGreaterThan(0, $documentation->file_size);
        $this->assertStringStartsWith("order-documentations/{$order->id}/", $documentation->path);
        $this->assertMatchesRegularExpression('/^[0-9a-f-]{36}\.jpg$/', basename($documentation->path));
        $this->assertStringNotContainsString('kondisi-barang', $documentation->path);
        $this->assertTrue(Storage::disk('local')->exists($documentation->path));
        $this->assertCount(0, Storage::disk('public')->allFiles());
        $this->assertSame(url("/api/pesanan/{$order->id}/dokumentasi/{$documentation->id}/file"), $documentation->file_url);

        $this->getJson("/api/pesanan/{$order->id}/dokumentasi")
            ->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('meta.total', 1)
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $documentation->id)
            ->assertJsonPath('data.0.file_url', $documentation->file_url)
            ->assertJsonMissingPath('data.0.path');

        $fileResponse = $this->get("/api/pesanan/{$order->id}/dokumentasi/{$documentation->id}/file");

        $fileResponse->assertOk()
            ->assertHeader('content-type', 'image/jpeg');

        $this->assertSame(
            Storage::disk('local')->get($documentation->path),
            $fileResponse->streamedContent()
        );
    }

    public function test_owner_can_upload_multiple_supported_formats_and_alias_fields(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [
                UploadedFile::fake()->image('pertama.jpg', 40, 40),
                UploadedFile::fake()->image('kedua.png', 40, 40),
                UploadedFile::fake()->image('ketiga.webp', 40, 40),
            ],
        ])->assertCreated()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonCount(3, 'data.documentations');

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'foto' => UploadedFile::fake()->image('keempat.jpg', 40, 40),
            'keterangan' => 'Foto tambahan',
        ])->assertCreated()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.documentation.description', 'Foto tambahan');

        $documentations = OrderDocumentation::orderBy('id')->get();

        $this->assertSame(['image/jpeg', 'image/png', 'image/webp', 'image/jpeg'], $documentations->pluck('mime_type')->all());
        $this->assertSame(['jpg', 'png', 'webp', 'jpg'], $documentations->map(fn ($doc) => pathinfo($doc->path, PATHINFO_EXTENSION))->all());
        $this->assertCount(4, Storage::disk('local')->allFiles());
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_invalid_files_and_size_are_rejected_without_storing_anything(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $this->authenticateAs($owner);

        $invalidCases = [
            ['photos' => [UploadedFile::fake()->create('dokumen.txt', 10, 'text/plain')]],
            ['photos' => [UploadedFile::fake()->create('palsu.jpg', 10, 'text/plain')]],
            ['photos' => [UploadedFile::fake()->image('besar.jpg', 20, 20)->size(5121)]],
            ['photos' => array_map(
                fn ($i) => UploadedFile::fake()->image("foto-{$i}.jpg", 20, 20),
                range(1, 6)
            )],
            ['description' => 'tanpa file'],
        ];

        foreach ($invalidCases as $payload) {
            $this->post("/api/pesanan/{$order->id}/dokumentasi", $payload)
                ->assertStatus(422)
                ->assertJsonPath('success', false)
                ->assertJsonPath('status', 'gagal')
                ->assertJsonPath('code', '422')
                ->assertJsonStructure(['errors']);
        }

        $this->assertDatabaseCount('order_documentations', 0);
        $this->assertCount(0, Storage::disk('local')->allFiles());
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_documentation_image_dimensions_are_limited_to_4096_pixels_per_side(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('batas.png', 4096, 1)],
        ])->assertCreated();

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('melewati-batas.png', 4097, 1)],
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['photos.0']);

        $this->assertDatabaseCount('order_documentations', 1);
        $this->assertCount(1, Storage::disk('local')->allFiles());
    }

    public function test_order_documentation_is_limited_to_five_photos_per_order(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => array_map(
                fn ($i) => UploadedFile::fake()->image("awal-{$i}.jpg", 20, 20),
                range(1, 4)
            ),
        ])->assertCreated();

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [
                UploadedFile::fake()->image('lebih-1.jpg', 20, 20),
                UploadedFile::fake()->image('lebih-2.jpg', 20, 20),
            ],
        ])->assertStatus(422)
            ->assertJsonPath('status', 'gagal');

        $this->assertDatabaseCount('order_documentations', 4);
        $this->assertCount(4, Storage::disk('local')->allFiles());

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('kelima.jpg', 20, 20)],
        ])->assertCreated();

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('keenam.jpg', 20, 20)],
        ])->assertStatus(422)
            ->assertJsonPath('status', 'gagal');

        $this->assertDatabaseCount('order_documentations', 5);
        $this->assertCount(5, Storage::disk('local')->allFiles());
    }

    public function test_non_owner_cannot_upload_list_or_download_and_admin_can_only_view(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $other = $this->createCustomer();
        $admin = $this->createAdmin();
        $order = $this->createOrderFor($owner);

        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('foto.jpg', 40, 40)],
        ])->assertCreated();

        $documentation = OrderDocumentation::firstOrFail();

        $this->authenticateAs($other);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('lain.jpg', 40, 40)],
        ])->assertStatus(403)
            ->assertJsonPath('status', 'gagal');

        $this->getJson("/api/pesanan/{$order->id}/dokumentasi")
            ->assertStatus(403)
            ->assertJsonPath('status', 'gagal');

        $this->getJson("/api/pesanan/{$order->id}/dokumentasi/{$documentation->id}/file")
            ->assertStatus(403);

        $this->authenticateAs($admin);

        $this->getJson("/api/pesanan/{$order->id}/dokumentasi")
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $documentation->id);

        $this->get("/api/pesanan/{$order->id}/dokumentasi/{$documentation->id}/file")
            ->assertOk()
            ->assertHeader('content-type', 'image/jpeg');

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('admin.jpg', 40, 40)],
        ])->assertStatus(403);

        $this->assertDatabaseCount('order_documentations', 1);
        $this->assertCount(1, Storage::disk('local')->allFiles());
    }

    public function test_documentation_from_another_order_cannot_be_accessed_through_route_manipulation(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $other = $this->createCustomer();
        $firstOrder = $this->createOrderFor($owner);
        $secondOrder = $this->createOrderFor($other);

        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$firstOrder->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('pertama.jpg', 40, 40)],
        ])->assertCreated();

        $documentation = OrderDocumentation::firstOrFail();

        $this->authenticateAs($other);

        $this->getJson("/api/pesanan/{$secondOrder->id}/dokumentasi/{$documentation->id}/file")
            ->assertNotFound();

        $this->getJson('/api/pesanan/999999/dokumentasi')
            ->assertNotFound();

        $this->post('/api/pesanan/999999/dokumentasi', [
            'photos' => [UploadedFile::fake()->image('hilang.jpg', 40, 40)],
        ])->assertNotFound();
    }

    public function test_client_supplied_ownership_and_path_fields_are_ignored(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $other = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('../../bukti.jpg', 40, 40)],
            'user_id' => $other->id,
            'order_id' => 999999,
            'disk' => 'public',
            'path' => '../../public/evil.jpg',
            'original_filename' => '../../evil.php',
        ])->assertCreated()
            ->assertJsonPath('data.documentation.user_id', $owner->id)
            ->assertJsonPath('data.documentation.order_id', $order->id);

        $documentation = OrderDocumentation::firstOrFail();

        $this->assertSame($owner->id, $documentation->user_id);
        $this->assertSame($order->id, $documentation->order_id);
        $this->assertSame('local', $documentation->disk);
        $this->assertStringStartsWith("order-documentations/{$order->id}/", $documentation->path);
        $this->assertStringNotContainsString('..', $documentation->path);
        $this->assertStringNotContainsString('evil', $documentation->path);
        $this->assertSame('bukti.jpg', $documentation->original_filename);
        $this->assertCount(0, Storage::disk('public')->allFiles());
        $this->assertCount(1, Storage::disk('local')->allFiles());
    }

    public function test_deleting_documentation_removes_its_private_file(): void
    {
        Storage::fake('local');
        Storage::fake('public');

        $owner = $this->createCustomer();
        $order = $this->createOrderFor($owner);
        $this->authenticateAs($owner);

        $this->post("/api/pesanan/{$order->id}/dokumentasi", [
            'photos' => [UploadedFile::fake()->image('hapus.jpg', 40, 40)],
        ])->assertCreated();

        $documentation = OrderDocumentation::firstOrFail();
        $path = $documentation->path;

        $this->assertTrue(Storage::disk('local')->exists($path));

        $documentation->delete();

        $this->assertDatabaseCount('order_documentations', 0);
        $this->assertFalse(Storage::disk('local')->exists($path));
        $this->assertCount(0, Storage::disk('local')->allFiles());
    }
}
