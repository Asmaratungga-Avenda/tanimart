<?php

namespace Tests\Feature;

use App\Models\AppNotification;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class NotificationTest extends TestCase
{
    use RefreshDatabase;

    private function createNotification(User $user, bool $isRead = false, string $title = 'Notifikasi'): AppNotification
    {
        return AppNotification::create([
            'user_id' => $user->id,
            'title' => $title,
            'message' => 'Pesan '.$title,
            'type' => 'order',
            'reference_id' => 1,
            'is_read' => $isRead,
        ]);
    }

    public function test_unauthenticated_user_cannot_mark_all_notifications_read(): void
    {
        $this->patchJson('/api/notifications/read-all')
            ->assertStatus(401);
    }

    public function test_authenticated_user_can_mark_all_own_notifications_as_read(): void
    {
        $user = User::factory()->create(['role' => 'customer']);
        $first = $this->createNotification($user, false, 'Pesanan Dibuat');
        $second = $this->createNotification($user, false, 'Pembayaran Diterima');

        Sanctum::actingAs($user, ['customer']);

        $response = $this->patchJson('/api/notifications/read-all');

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('code', '200')
            ->assertJsonPath('message', 'Semua notifikasi ditandai sudah dibaca')
            ->assertJsonPath('data.updated_count', 2)
            ->assertJsonPath('unread_count', 0);

        $this->assertTrue($first->fresh()->is_read);
        $this->assertTrue($second->fresh()->is_read);
    }

    public function test_mark_all_read_does_not_affect_other_users_notifications(): void
    {
        $userA = User::factory()->create(['role' => 'customer']);
        $userB = User::factory()->create(['role' => 'customer']);

        $notifA = $this->createNotification($userA, false, 'Milik A');
        $notifB = $this->createNotification($userB, false, 'Milik B');

        Sanctum::actingAs($userA, ['customer']);

        $this->patchJson('/api/notifications/read-all')
            ->assertOk()
            ->assertJsonPath('data.updated_count', 1)
            ->assertJsonPath('unread_count', 0);

        $this->assertTrue($notifA->fresh()->is_read);
        $this->assertFalse($notifB->fresh()->is_read);
    }

    public function test_already_read_notifications_are_not_recounted_in_updated_count(): void
    {
        $user = User::factory()->create(['role' => 'customer']);
        $this->createNotification($user, true, 'Sudah Dibaca 1');
        $this->createNotification($user, true, 'Sudah Dibaca 2');
        $unread = $this->createNotification($user, false, 'Belum Dibaca');

        Sanctum::actingAs($user, ['customer']);

        $this->patchJson('/api/notifications/read-all')
            ->assertOk()
            ->assertJsonPath('data.updated_count', 1)
            ->assertJsonPath('unread_count', 0);

        $this->assertTrue($unread->fresh()->is_read);

        // Panggilan ulang tidak menghitung ulang notifikasi yang sudah dibaca.
        $this->patchJson('/api/notifications/read-all')
            ->assertOk()
            ->assertJsonPath('data.updated_count', 0)
            ->assertJsonPath('unread_count', 0);
    }

    public function test_mark_single_read_is_isolated_per_user(): void
    {
        $userA = User::factory()->create(['role' => 'customer']);
        $userB = User::factory()->create(['role' => 'customer']);
        $notifB = $this->createNotification($userB, false, 'Milik B');

        Sanctum::actingAs($userA, ['customer']);

        $this->patchJson("/api/notifications/{$notifB->id}/read")
            ->assertStatus(404)
            ->assertJsonPath('status', 'gagal');

        $this->assertFalse($notifB->fresh()->is_read);
    }
}
