<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Tests\Support\AuthenticatedApiRequests;
use Tests\TestCase;

class ProfileAvatarTest extends TestCase
{
    use AuthenticatedApiRequests;
    use RefreshDatabase;

    private function createCustomer(array $attributes = []): User
    {
        return User::factory()->create(array_merge([
            'name' => 'Pelanggan Foto',
            'email' => fake()->unique()->safeEmail(),
            'role' => 'customer',
        ], $attributes));
    }

    private function createAvatarFile(User $user, string $filename = 'old.jpg', string $content = 'old-avatar'): string
    {
        $path = 'avatars/'.$user->id.'/'.$filename;
        Storage::disk('public')->put($path, $content);
        $user->update(['avatar' => $path]);

        return $path;
    }

    public function test_guest_cannot_upload_avatar(): void
    {
        Storage::fake('public');
        $this->withoutHeader('Authorization');
        $this->withHeader('Accept', 'application/json');
        app('auth')->forgetGuards();

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('avatar.jpg', 20, 20),
        ])->assertUnauthorized();

        $this->assertDatabaseCount('personal_access_tokens', 1);
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_guest_cannot_delete_avatar(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $path = $this->createAvatarFile($user);

        $this->withoutHeader('Authorization');
        app('auth')->forgetGuards();

        $this->deleteJson('/api/profile/avatar')->assertUnauthorized();

        $this->assertSame($path, $user->fresh()->avatar);
        $this->assertTrue(Storage::disk('public')->exists($path));
    }

    public function test_authenticated_user_can_upload_jpeg_avatar_and_file_is_stored_on_public_disk(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $response = $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('foto.jpg', 200, 200),
        ]);

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('code', '200')
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.name', $user->name)
            ->assertJsonPath('data.user.email', $user->email)
            ->assertJsonMissingPath('data.user.avatar');

        $user->refresh();
        $avatarUrl = $response->json('data.user.avatar_url');

        $this->assertNotNull($user->avatar);
        $this->assertStringStartsWith("avatars/{$user->id}/", $user->avatar);
        $this->assertStringEndsWith('.jpg', $user->avatar);
        $this->assertStringNotContainsString('http', $user->avatar);
        $this->assertTrue(Storage::disk('public')->exists($user->avatar));
        $this->assertSame(Storage::disk('public')->url($user->avatar), $avatarUrl);
        $this->assertStringContainsString('/storage/avatars/'.$user->id.'/', $avatarUrl);
        $this->assertCount(1, Storage::disk('public')->allFiles("avatars/{$user->id}"));
    }

    public function test_authenticated_user_can_upload_png_and_webp_avatars(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        foreach (['png', 'webp'] as $extension) {
            $response = $this->post('/api/profile/avatar', [
                'avatar' => UploadedFile::fake()->image("foto.{$extension}", 64, 64),
            ]);

            $response->assertOk()
                ->assertJsonPath('status', 'sukses');

            $path = $user->fresh()->avatar;

            $this->assertStringStartsWith("avatars/{$user->id}/", $path);
            $this->assertStringEndsWith(".{$extension}", $path);
            $this->assertTrue(Storage::disk('public')->exists($path));
        }
    }

    public function test_avatar_url_appears_on_me_endpoint_and_null_when_avatar_missing(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $this->getJson('/api/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.avatar_url', null)
            ->assertJsonMissingPath('data.user.avatar');

        $upload = $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('foto.jpg', 32, 32),
        ])->assertOk();

        $expectedUrl = $upload->json('data.user.avatar_url');

        $this->assertNotNull($expectedUrl);

        $this->getJson('/api/auth/me')
            ->assertOk()
            ->assertJsonPath('data.user.avatar_url', $expectedUrl)
            ->assertJsonMissingPath('data.user.avatar');
    }

    public function test_upload_replaces_previous_avatar_and_deletes_old_file_after_success(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('pertama.jpg', 40, 40),
        ])->assertOk();

        $oldPath = $user->fresh()->avatar;
        $this->assertTrue(Storage::disk('public')->exists($oldPath));

        $response = $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('kedua.png', 40, 40),
        ]);

        $response->assertOk()
            ->assertJsonPath('status', 'sukses');

        $newPath = $user->fresh()->avatar;

        $this->assertNotSame($oldPath, $newPath);
        $this->assertFalse(Storage::disk('public')->exists($oldPath));
        $this->assertTrue(Storage::disk('public')->exists($newPath));
        $this->assertSame($newPath, $user->fresh()->avatar);
        $this->assertCount(1, Storage::disk('public')->allFiles("avatars/{$user->id}"));
    }

    public function test_non_image_file_is_rejected_without_changing_avatar(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->create('dokumen.txt', 10, 'text/plain'),
        ])->assertStatus(422)
            ->assertJsonPath('success', false)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonPath('code', '422')
            ->assertJsonStructure(['errors' => ['avatar']]);

        $this->assertNull($user->fresh()->avatar);
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_file_larger_than_five_megabytes_is_rejected(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('besar.jpg', 20, 20)->size(5121),
        ])->assertStatus(422)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonStructure(['errors' => ['avatar']]);

        $this->assertNull($user->fresh()->avatar);
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_image_with_excessive_dimensions_is_rejected(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('lebar.jpg', 4097, 10),
        ])->assertStatus(422)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonStructure(['errors' => ['avatar']]);

        $this->assertNull($user->fresh()->avatar);
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_empty_avatar_field_is_rejected(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $this->post('/api/profile/avatar', [])
            ->assertStatus(422)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonStructure(['errors' => ['avatar']]);

        $this->assertNull($user->fresh()->avatar);
        $this->assertCount(0, Storage::disk('public')->allFiles());
    }

    public function test_storage_failure_keeps_previous_avatar_intact(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $oldPath = $this->createAvatarFile($user);
        $fakeDisk = Storage::disk('public');

        $failingDisk = new class
        {
            public function putFileAs($path, $file, $name = null, $options = [])
            {
                return false;
            }

            public function exists($path)
            {
                return false;
            }

            public function delete($paths)
            {
                return false;
            }
        };

        Storage::shouldReceive('disk')->with('public')->andReturn($failingDisk);

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('gagal.jpg', 20, 20),
        ])->assertStatus(500)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonPath('success', false);

        $this->assertSame($oldPath, $user->fresh()->avatar);
        $this->assertTrue($fakeDisk->exists($oldPath));
    }

    public function test_database_failure_removes_new_file_and_keeps_previous_avatar(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $oldPath = $this->createAvatarFile($user);

        User::saving(function (User $savingUser) {
            if ($savingUser->isDirty('avatar')) {
                throw new RuntimeException('Simulated database failure');
            }
        });

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('gagal.jpg', 20, 20),
        ])->assertStatus(500)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonPath('success', false);

        $files = Storage::disk('public')->allFiles("avatars/{$user->id}");

        $this->assertSame($oldPath, $user->fresh()->avatar);
        $this->assertContains($oldPath, $files);
        $this->assertCount(1, $files);
        $this->assertTrue(Storage::disk('public')->exists($oldPath));
    }

    public function test_user_can_delete_avatar_and_file_is_removed(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $upload = $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('foto.jpg', 30, 30),
        ])->assertOk();

        $path = $user->fresh()->avatar;

        $this->deleteJson('/api/profile/avatar')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('code', '200')
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.avatar_url', null)
            ->assertJsonMissingPath('data.user.avatar');

        $this->assertNull($user->fresh()->avatar);
        $this->assertFalse(Storage::disk('public')->exists($path));
        $this->assertCount(0, Storage::disk('public')->allFiles("avatars/{$user->id}"));

        $this->assertNotNull($upload->json('data.user.avatar_url'));
    }

    public function test_deleting_avatar_when_already_null_is_idempotent(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $this->deleteJson('/api/profile/avatar')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.user.avatar_url', null);

        $this->deleteJson('/api/profile/avatar')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.user.avatar_url', null);

        $this->assertNull($user->fresh()->avatar);
    }

    public function test_upload_ignores_client_supplied_user_id_and_only_updates_authenticated_user(): void
    {
        Storage::fake('public');
        $victim = $this->createCustomer();
        $actor = $this->createCustomer();
        $victimPath = $this->createAvatarFile($victim, 'victim.jpg');
        $this->authenticateAs($actor);

        $this->post('/api/profile/avatar', [
            'avatar' => UploadedFile::fake()->image('aktor.jpg', 30, 30),
            'user_id' => $victim->id,
        ])->assertOk();

        $this->assertSame($victimPath, $victim->fresh()->avatar);
        $this->assertStringStartsWith("avatars/{$actor->id}/", $actor->fresh()->avatar);
        $this->assertTrue(Storage::disk('public')->exists($victimPath));
        $this->assertTrue(Storage::disk('public')->exists($actor->fresh()->avatar));
    }

    public function test_delete_only_affects_authenticated_user_and_never_other_users_files(): void
    {
        Storage::fake('public');
        $victim = $this->createCustomer();
        $actor = $this->createCustomer();
        $victimPath = $this->createAvatarFile($victim, 'victim.jpg');
        $actor->update(['avatar' => $victimPath]);
        $this->authenticateAs($actor);

        $this->deleteJson('/api/profile/avatar')
            ->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.user.avatar_url', null);

        $this->assertNull($actor->fresh()->avatar);
        $this->assertSame($victimPath, $victim->fresh()->avatar);
        $this->assertTrue(Storage::disk('public')->exists($victimPath));
    }

    public function test_delete_succeeds_and_keeps_database_consistent_when_file_removal_fails(): void
    {
        Storage::fake('public');
        $user = $this->createCustomer();
        $this->authenticateAs($user);

        $oldPath = $this->createAvatarFile($user);

        $failingDisk = new class
        {
            public function exists($path)
            {
                return true;
            }

            public function delete($paths)
            {
                throw new RuntimeException('Simulated storage delete failure');
            }
        };

        Storage::shouldReceive('disk')->with('public')->andReturn($failingDisk);

        $this->deleteJson('/api/profile/avatar')
            ->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.user.avatar_url', null);

        $this->assertNull($user->fresh()->avatar);
        $this->assertNotSame($oldPath, $user->fresh()->avatar);
    }
}
