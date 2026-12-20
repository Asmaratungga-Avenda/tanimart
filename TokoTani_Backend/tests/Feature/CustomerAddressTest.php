<?php

namespace Tests\Feature;

use App\Models\CustomerAddress;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Support\CheckoutFixtures;
use Tests\TestCase;

class CustomerAddressTest extends TestCase
{
    use CheckoutFixtures;
    use RefreshDatabase;

    private function addressPayload(array $overrides = []): array
    {
        return array_merge([
            'label' => 'Rumah',
            'nama_penerima' => 'Sari Penerima',
            'alamat' => 'Jl. Panen Raya No. 12, Sleman, Yogyakarta',
            'latitude' => -7.7828,
            'longitude' => 110.3671,
            'accuracy' => 15.5,
            'village' => 'Sinduadi',
            'district' => 'Mlati',
            'city' => 'Sleman',
            'province' => 'DI Yogyakarta',
            'postal_code' => '55284',
        ], $overrides);
    }

    public function test_alamat_pertama_otomatis_menjadi_default_dan_alamat_baru_dapat_menggantikannya(): void
    {
        $customer = $this->createPelanggan();
        app('auth')->forgetGuards();
        $this->withToken('');

        $this->getJson('/api/alamat')->assertUnauthorized();
        $this->postJson('/api/alamat', $this->addressPayload())->assertUnauthorized();

        $this->authenticateAs($customer);

        $first = $this->postJson('/api/alamat', $this->addressPayload())
            ->assertCreated()
            ->assertJsonPath('data.is_default', true)
            ->assertJsonPath('data.label', 'Rumah')
            ->assertJsonPath('data.latitude', -7.7828)
            ->assertJsonPath('data.longitude', 110.3671);

        $firstId = (int) $first->json('data.id');

        $second = $this->postJson('/api/alamat', $this->addressPayload([
            'label' => 'Kantor',
            'nama_penerima' => 'Sari Kantor',
            'is_default' => false,
        ]))
            ->assertCreated()
            ->assertJsonPath('data.is_default', false);

        $secondId = (int) $second->json('data.id');

        $this->assertDatabaseHas('customer_addresses', [
            'id' => $firstId,
            'is_default' => true,
        ]);
        $this->assertDatabaseHas('customer_addresses', [
            'id' => $secondId,
            'is_default' => false,
        ]);

        $this->postJson("/api/alamat/{$secondId}/utama")
            ->assertOk()
            ->assertJsonPath('data.is_default', true);

        $this->assertDatabaseHas('customer_addresses', [
            'id' => $firstId,
            'is_default' => false,
        ]);
        $this->assertDatabaseHas('customer_addresses', [
            'id' => $secondId,
            'is_default' => true,
        ]);

        // Saat menambah alamat dengan is_default=true, default lama dilepas.
        $third = $this->postJson('/api/alamat', $this->addressPayload([
            'label' => 'Kos',
            'is_default' => true,
        ]))->assertCreated();

        $this->assertDatabaseHas('customer_addresses', [
            'id' => (int) $third->json('data.id'),
            'is_default' => true,
        ]);
        $this->assertDatabaseHas('customer_addresses', [
            'id' => $secondId,
            'is_default' => false,
        ]);

        $this->getJson('/api/alamat')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.id', (int) $third->json('data.id'))
            ->assertJsonPath('data.0.is_default', true);
    }

    public function test_pelanggan_dapat_memperbarui_dan_menghapus_alamat_default(): void
    {
        $customer = $this->createPelanggan();
        $this->authenticateAs($customer);

        $first = $this->postJson('/api/alamat', $this->addressPayload(['label' => 'Rumah']))
            ->assertCreated();
        $firstId = (int) $first->json('data.id');

        $second = $this->postJson('/api/alamat', $this->addressPayload(['label' => 'Kantor']))
            ->assertCreated();
        $secondId = (int) $second->json('data.id');

        $this->putJson("/api/alamat/{$firstId}", [
            'label' => 'Rumah Baru',
            'nama_penerima' => 'Nama Diperbarui',
            'alamat' => 'Jl. Baru No. 9, Sleman, Yogyakarta',
            'latitude' => -7.8,
            'longitude' => 110.4,
        ])
            ->assertOk()
            ->assertJsonPath('data.label', 'Rumah Baru')
            ->assertJsonPath('data.nama_penerima', 'Nama Diperbarui')
            ->assertJsonPath('data.is_default', true);

        // Menghapus alamat default mengangkat alamat tersisa menjadi default.
        $this->deleteJson("/api/alamat/{$firstId}")->assertOk();
        $this->assertDatabaseMissing('customer_addresses', ['id' => $firstId]);
        $this->assertDatabaseHas('customer_addresses', [
            'id' => $secondId,
            'is_default' => true,
        ]);
    }

    public function test_alamat_divalidasi_dan_terisolasi_per_pelanggan(): void
    {
        $sari = $this->createPelanggan(['name' => 'Sari']);
        $budi = $this->createPelanggan(['name' => 'Budi']);

        $this->authenticateAs($sari);

        $this->postJson('/api/alamat', [
            'nama_penerima' => 'Sari',
            'alamat' => 'pendek',
            'latitude' => 91,
            'longitude' => 200,
        ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['alamat', 'latitude', 'longitude']);

        $addressId = (int) $this->postJson('/api/alamat', $this->addressPayload())
            ->assertCreated()
            ->json('data.id');

        $this->authenticateAs($budi);

        $this->getJson('/api/alamat')
            ->assertOk()
            ->assertJsonCount(0, 'data');

        $this->putJson("/api/alamat/{$addressId}", $this->addressPayload(['label' => 'Bajak']))
            ->assertNotFound();
        $this->postJson("/api/alamat/{$addressId}/utama")->assertNotFound();
        $this->deleteJson("/api/alamat/{$addressId}")->assertNotFound();

        $this->assertDatabaseHas('customer_addresses', [
            'id' => $addressId,
            'user_id' => $sari->id,
            'label' => 'Rumah',
        ]);
        $this->assertSame(1, CustomerAddress::where('user_id', $sari->id)->count());
    }
}
