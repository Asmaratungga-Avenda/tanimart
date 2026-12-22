<?php

namespace Tests\Feature;

use App\Jobs\DeliverOrderSimulation;
use App\Models\Courier;
use App\Models\Order;
use App\Models\PaymentMethod;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Str;
use Tests\Support\AuthenticatedApiRequests;
use Tests\TestCase;

class DeliveryTrackingTest extends TestCase
{
    use AuthenticatedApiRequests;
    use RefreshDatabase;

    private const ORIGIN_LATITUDE = -7.986825949247221;

    private const ORIGIN_LONGITUDE = 112.6195899003077;

    private const DESTINATION_LATITUDE = -7.975;

    private const DESTINATION_LONGITUDE = 112.63;

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        parent::tearDown();
    }

    public function test_order_owner_can_read_tracking(): void
    {
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner);
        $this->authenticateAs($owner);

        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('status', 'sukses')
            ->assertJsonPath('data.order_id', $order->id)
            ->assertJsonPath('data.status', 'dikirim')
            ->assertJsonPath('data.is_simulation', true)
            ->assertJsonStructure([
                'data' => [
                    'origin' => ['latitude', 'longitude'],
                    'destination' => ['latitude', 'longitude'],
                    'current_position' => ['latitude', 'longitude'],
                    'progress_percentage',
                    'estimated_remaining_seconds',
                    'started_at',
                    'estimated_arrival_at',
                ],
            ]);
    }

    public function test_another_customer_cannot_read_tracking_or_order_data(): void
    {
        $owner = User::factory()->create(['role' => 'customer']);
        $otherCustomer = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner);
        $this->authenticateAs($otherCustomer);

        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertNotFound()
            ->assertJsonPath('message', 'Pesanan tidak ditemukan')
            ->assertJsonPath('data', null);
    }

    public function test_order_that_has_not_been_shipped_has_no_active_tracking(): void
    {
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, 'diproses');
        $this->authenticateAs($owner);

        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertStatus(409)
            ->assertJsonPath('status', 'gagal')
            ->assertJsonPath('message', 'Tracking aktif setelah pesanan dikirim.')
            ->assertJsonPath('data', null);
    }

    public function test_initial_position_is_the_configured_warehouse(): void
    {
        $this->setSimulationDuration(100);
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt);
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, startedAt: $startedAt);
        $this->authenticateAs($owner);

        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('data.origin.latitude', self::ORIGIN_LATITUDE)
            ->assertJsonPath('data.origin.longitude', self::ORIGIN_LONGITUDE)
            ->assertJsonPath('data.current_position.latitude', self::ORIGIN_LATITUDE)
            ->assertJsonPath('data.current_position.longitude', self::ORIGIN_LONGITUDE)
            ->assertJsonPath('data.progress_percentage', 0);
    }

    public function test_tracking_progress_increases_as_time_passes(): void
    {
        $this->setSimulationDuration(100);
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt);
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, startedAt: $startedAt);
        $this->authenticateAs($owner);

        Carbon::setTestNow($startedAt->copy()->addSeconds(25));
        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('data.progress_percentage', 25);

        Carbon::setTestNow($startedAt->copy()->addSeconds(60));
        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('data.progress_percentage', 60);
    }

    public function test_tracking_progress_never_exceeds_one_hundred_percent(): void
    {
        $this->setSimulationDuration(100);
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt);
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, startedAt: $startedAt);
        $this->authenticateAs($owner);

        Carbon::setTestNow($startedAt->copy()->addSeconds(150));
        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('data.progress_percentage', 100)
            ->assertJsonPath('data.estimated_remaining_seconds', 0);
    }

    public function test_final_position_is_the_saved_order_destination(): void
    {
        $this->setSimulationDuration(30);
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt);
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, startedAt: $startedAt);
        $this->authenticateAs($owner);

        Carbon::setTestNow($startedAt->copy()->addSeconds(30));
        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('data.current_position.latitude', self::DESTINATION_LATITUDE)
            ->assertJsonPath('data.current_position.longitude', self::DESTINATION_LONGITUDE);
    }

    public function test_order_becomes_tiba_when_the_configured_duration_finishes(): void
    {
        $this->setSimulationDuration(45);
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt);
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, startedAt: $startedAt);
        $this->authenticateAs($owner);

        Carbon::setTestNow($startedAt->copy()->addSeconds(45));
        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('data.status', 'tiba');

        $this->assertSame('tiba', $order->fresh()->status);
        $this->assertEquals($startedAt->copy()->addSeconds(45), $order->fresh()->tiba_at);
    }

    public function test_finished_order_stays_finished_when_the_simulation_job_runs(): void
    {
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt->copy()->addMinutes(2));
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, 'selesai', $startedAt);
        $this->authenticateAs($owner);

        (new DeliverOrderSimulation($order->id))->handle();

        $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->assertJsonPath('data.status', 'selesai')
            ->assertJsonPath('data.progress_percentage', 100);

        $this->assertSame('selesai', $order->fresh()->status);
    }

    public function test_repeated_tracking_requests_do_not_restart_the_journey(): void
    {
        $this->setSimulationDuration(100);
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt);
        $owner = User::factory()->create(['role' => 'customer']);
        $order = $this->createOrder($owner, startedAt: $startedAt);
        $this->authenticateAs($owner);

        Carbon::setTestNow($startedAt->copy()->addSeconds(35));
        $first = $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->json('data');
        $second = $this->getJson("/api/pesanan/{$order->id}/tracking")
            ->assertOk()
            ->json('data');

        $this->assertSame($first['started_at'], $second['started_at']);
        $this->assertSame($first['current_position'], $second['current_position']);
        $this->assertSame($startedAt->toIso8601String(), $order->fresh()->dikirim_at->toIso8601String());
    }

    public function test_admin_status_transition_starts_and_schedules_the_simulation(): void
    {
        Queue::fake();
        $startedAt = Carbon::parse('2026-12-22 10:00:00');
        Carbon::setTestNow($startedAt);
        $order = $this->createOrder($this->apiUser, 'diproses');

        $this->patchJson("/api/pesanan/{$order->id}/status", ['status' => 'dikirim'])
            ->assertOk()
            ->assertJsonPath('data.status', 'dikirim');

        $this->assertEquals($startedAt, $order->fresh()->dikirim_at);
        Queue::assertPushed(DeliverOrderSimulation::class, fn (DeliverOrderSimulation $job) => $job->orderId === $order->id);
    }

    private function createOrder(
        User $customer,
        string $status = 'dikirim',
        ?Carbon $startedAt = null,
    ): Order {
        config(['delivery.enabled' => true]);

        $courier = Courier::create([
            'nama' => 'Kurir Tracking '.Str::random(8),
            'tarif' => 10000,
            'aktif' => true,
        ]);
        $paymentMethod = PaymentMethod::create([
            'nama' => 'Pembayaran Tracking '.Str::random(8),
            'aktif' => true,
        ]);
        $startedAt ??= now();

        return Order::create([
            'customer_id' => $customer->id,
            'pelanggan_id' => $customer->id,
            'nama_penerima' => 'Penerima Tracking',
            'alamat_penerima' => 'Jl. Tujuan Tracking No. 1',
            'latitude' => self::DESTINATION_LATITUDE,
            'longitude' => self::DESTINATION_LONGITUDE,
            'kurir_id' => $courier->id,
            'payment_method_id' => $paymentMethod->id,
            'subtotal' => 10000,
            'ongkir' => 10000,
            'total_harga' => 20000,
            'status' => $status,
            'payment_status' => 'lunas',
            'tanggal_antar' => now()->toDateString(),
            'dikirim_at' => in_array($status, ['dikirim', 'tiba', 'selesai'], true)
                ? $startedAt
                : null,
            'tiba_at' => in_array($status, ['tiba', 'selesai'], true)
                ? $startedAt->copy()->addSeconds((int) config('delivery.seconds', 5))
                : null,
            'selesai_at' => $status === 'selesai' ? now() : null,
        ]);
    }

    private function setSimulationDuration(int $seconds): void
    {
        config([
            'delivery.enabled' => true,
            'delivery.seconds' => $seconds,
        ]);
    }
}
