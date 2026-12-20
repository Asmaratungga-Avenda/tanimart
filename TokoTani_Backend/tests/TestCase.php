<?php

namespace Tests;

use Carbon\Carbon;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;

abstract class TestCase extends BaseTestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        // Waktu dikunci di hari kerja di luar jam sibuk agar harga dasar
        // deterministik. Pengujian harga dinamis mengatur waktunya sendiri.
        Carbon::setTestNow(Carbon::parse('2026-12-14 10:00:00'));
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();

        parent::tearDown();
    }
}
