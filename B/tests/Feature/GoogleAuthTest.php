<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class GoogleAuthTest extends TestCase
{
    use RefreshDatabase;

    private function validPayload(array $overrides = []): array
    {
        return array_merge([
            'aud' => 'test-google-client-id',
            'iss' => 'https://accounts.google.com',
            'sub' => 'google-user-123456',
            'exp' => (string) (time() + 3600),
            'email' => 'petani.google@example.com',
            'email_verified' => 'true',
            'name' => 'Petani Google',
        ], $overrides);
    }

    public function test_google_login_requires_configured_client_id(): void
    {
        config(['services.google.client_id' => null]);

        $this->postJson('/api/auth/google', ['id_token' => 'some-token'])
            ->assertStatus(503)
            ->assertJsonPath('status', 'gagal');
    }

    public function test_google_login_with_valid_token_registers_new_customer_and_returns_sanctum_token(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::response($this->validPayload(), 200),
        ]);

        $response = $this->postJson('/api/auth/google', ['id_token' => 'valid-id-token']);

        $response->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.user.email', 'petani.google@example.com')
            ->assertJsonStructure(['data' => ['token', 'user']]);

        $this->assertDatabaseHas('users', [
            'email' => 'petani.google@example.com',
            'role' => 'customer',
            'name' => 'Petani Google',
        ]);
        $this->assertSame(1, User::where('email', 'petani.google@example.com')->count());
    }

    public function test_google_login_with_existing_account_does_not_modify_data_or_duplicate(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        $existing = User::factory()->create([
            'name' => 'Nama Asli',
            'email' => 'petani.google@example.com',
            'password' => Hash::make('password-lama'),
            'role' => 'admin',
        ]);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::response(
                $this->validPayload(['name' => 'Nama Baru Dari Google']),
                200
            ),
        ]);

        $response = $this->postJson('/api/auth/google', ['id_token' => 'valid-id-token']);

        $response->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.user.id', $existing->id)
            ->assertJsonStructure(['data' => ['token', 'user']]);

        $existing->refresh();
        $this->assertSame('Nama Asli', $existing->name);
        $this->assertSame('admin', $existing->role);
        $this->assertTrue(Hash::check('password-lama', $existing->password));
        $this->assertSame(1, User::where('email', 'petani.google@example.com')->count());
    }

    public function test_google_login_rejects_missing_or_zero_exp(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        $withoutExp = $this->validPayload();
        unset($withoutExp['exp']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::sequence()
                ->push($withoutExp, 200)
                ->push($this->validPayload(['exp' => 0]), 200)
                ->push($this->validPayload(['exp' => '0']), 200),
        ]);

        $this->postJson('/api/auth/google', ['id_token' => 'no-exp'])->assertStatus(401);
        $this->postJson('/api/auth/google', ['id_token' => 'zero-exp-int'])->assertStatus(401);
        $this->postJson('/api/auth/google', ['id_token' => 'zero-exp-str'])->assertStatus(401);
    }

    public function test_google_login_rejects_expired_token(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::response(
                $this->validPayload(['exp' => (string) (time() - 60)]),
                200
            ),
        ]);

        $this->postJson('/api/auth/google', ['id_token' => 'expired'])
            ->assertStatus(401)
            ->assertJsonPath('status', 'gagal');
    }

    public function test_google_login_rejects_mismatched_audience(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::response(
                $this->validPayload(['aud' => 'other-client-id']),
                200
            ),
        ]);

        $this->postJson('/api/auth/google', ['id_token' => 'wrong-aud-token'])
            ->assertStatus(401)
            ->assertJsonPath('status', 'gagal');

        $this->assertNull(User::where('email', 'petani.google@example.com')->first());
    }

    public function test_google_login_rejects_invalid_issuer(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::response(
                $this->validPayload(['iss' => 'https://evil.example.com']),
                200
            ),
        ]);

        $this->postJson('/api/auth/google', ['id_token' => 'bad-iss'])
            ->assertStatus(401)
            ->assertJsonPath('status', 'gagal');
    }

    public function test_google_login_rejects_unverified_email(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::sequence()
                ->push($this->validPayload(['email_verified' => 'false']), 200)
                ->push($this->validPayload(['email_verified' => false]), 200),
        ]);

        $this->postJson('/api/auth/google', ['id_token' => 'unverified-str'])->assertStatus(401);
        $this->postJson('/api/auth/google', ['id_token' => 'unverified-bool'])->assertStatus(401);
    }

    public function test_google_login_rejects_empty_sub(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        $withoutSub = $this->validPayload();
        unset($withoutSub['sub']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => Http::sequence()
                ->push($withoutSub, 200)
                ->push($this->validPayload(['sub' => '   ']), 200),
        ]);

        $this->postJson('/api/auth/google', ['id_token' => 'no-sub'])->assertStatus(401);
        $this->postJson('/api/auth/google', ['id_token' => 'blank-sub'])->assertStatus(401);
    }

    public function test_google_login_handles_connection_timeout_without_500(): void
    {
        config(['services.google.client_id' => 'test-google-client-id']);

        Http::fake([
            'https://oauth2.googleapis.com/tokeninfo*' => function () {
                throw new ConnectionException('cURL error 28: Operation timed out');
            },
        ]);

        $this->postJson('/api/auth/google', ['id_token' => 'timeout-token'])
            ->assertStatus(503)
            ->assertJsonPath('status', 'gagal');
    }
}
