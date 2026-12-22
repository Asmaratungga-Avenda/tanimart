<?php

namespace Tests\Feature;

use App\Models\User;
use App\Models\UserAddress;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AddressTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_save_address_with_shipping_fields(): void
    {
        $user = User::factory()->create(['role' => 'customer']);
        Sanctum::actingAs($user);

        $response = $this->postJson('/api/addresses', [
            'label' => 'Rumah',
            'alamat' => 'Jl. Coblong No. 1, Bandung',
            'latitude' => -6.88,
            'longitude' => 107.61,
            'village' => 'Dago',
            'district' => 'Coblong',
            'city' => 'Bandung',
            'province' => 'Jawa Barat',
            'postal_code' => '40135',
            'destination_id' => 22,
            'destination_label' => 'COBLONG, BANDUNG',
        ])->assertCreated()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.destination_id', 22)
            ->assertJsonPath('data.district', 'Coblong');

        $this->assertDatabaseHas('user_addresses', [
            'user_id' => $user->id,
            'label' => 'Rumah',
            'city' => 'Bandung',
            'destination_id' => 22,
            'destination_label' => 'COBLONG, BANDUNG',
        ]);
    }

    public function test_legacy_payload_without_shipping_fields_still_accepted(): void
    {
        $user = User::factory()->create(['role' => 'customer']);
        Sanctum::actingAs($user);

        $this->postJson('/api/addresses', [
            'label' => 'Kantor',
            'alamat' => 'Jl. Asia Afrika No. 8, Bandung',
            'latitude' => -6.92,
            'longitude' => 107.61,
        ])->assertCreated()
            ->assertJsonPath('data.destination_id', null);
    }

    public function test_address_shipping_fields_are_validated(): void
    {
        $user = User::factory()->create(['role' => 'customer']);
        Sanctum::actingAs($user);

        $this->postJson('/api/addresses', [
            'label' => 'Rumah',
            'alamat' => 'Jl. Coblong No. 1, Bandung',
            'latitude' => -6.88,
            'longitude' => 107.61,
            'destination_id' => 'bukan-angka',
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['destination_id']);
    }

    public function test_customer_only_sees_and_deletes_own_addresses(): void
    {
        $owner = User::factory()->create(['role' => 'customer']);
        $other = User::factory()->create(['role' => 'customer']);

        $mine = UserAddress::create([
            'user_id' => $owner->id,
            'label' => 'Rumah',
            'alamat' => 'Jl. Coblong No. 1',
            'latitude' => -6.88,
            'longitude' => 107.61,
        ]);
        $theirs = UserAddress::create([
            'user_id' => $other->id,
            'label' => 'Rahasia',
            'alamat' => 'Jl. Lain No. 2',
            'latitude' => -6.89,
            'longitude' => 107.62,
        ]);

        Sanctum::actingAs($owner);

        $this->getJson('/api/addresses')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $mine->id);

        $this->deleteJson("/api/addresses/{$theirs->id}")->assertNotFound();
        $this->assertDatabaseHas('user_addresses', ['id' => $theirs->id]);

        $this->deleteJson("/api/addresses/{$mine->id}")->assertOk();
        $this->assertDatabaseMissing('user_addresses', ['id' => $mine->id]);
    }
}
