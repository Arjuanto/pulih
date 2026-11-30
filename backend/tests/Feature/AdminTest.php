<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class AdminTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_login_verification_retries_and_logout_are_enforced(): void
    {
        $admin = User::factory()->create(['password' => 'test-password-123']);
        $admin->is_admin = true;
        $admin->save();
        $resident = User::factory()->create(['password' => 'test-password-123']);
        $this->postJson('/api/admin/login', ['email' => $resident->email, 'password' => 'test-password-123'])->assertUnprocessable();
        $this->postJson('/api/admin/login', ['email' => $admin->email, 'password' => 'wrong'])->assertUnprocessable();
        $token = $this->postJson('/api/admin/login', ['email' => $admin->email, 'password' => 'test-password-123'])
            ->assertOk()->json('token');
        $headers = ['Authorization' => 'Bearer '.$token];
        $this->getJson('/api/admin/reports')->assertUnauthorized();
        $this->getJson('/api/admin/reports', $headers)->assertOk();
        $id = (string) Str::uuid();
        $reportKey = ['X-Report-Key' => str_repeat('a', 72)];
        $report = ['id' => $id, 'category' => 'Kolong', 'danger' => 3, 'description' => '',
            'latitude' => -2.1, 'longitude' => 106.1, 'accuracy' => 10,
            'anonymous' => true, 'updated_at' => now()->toIso8601String()];
        $this->postJson('/api/sync/push', $report, $reportKey)->assertOk();
        $decision = ['decision_id' => (string) Str::uuid(), 'status' => 'terverifikasi', 'note' => 'Sudah diperiksa'];
        $url = '/api/admin/reports/'.$id.'/verify';
        $this->postJson($url, $decision)->assertUnauthorized();
        $this->postJson($url, $decision, $headers)->assertOk();
        $this->postJson($url, $decision, $headers)->assertOk();
        $this->postJson($url, [...$decision, 'decision_id' => (string) Str::uuid(), 'status' => 'ditolak'], $headers)->assertConflict();
        $this->postJson('/api/sync/push', $report, $reportKey)->assertOk()->assertJsonPath('status', 'terverifikasi');
        $this->assertDatabaseHas('reports', ['id' => $id, 'verification_note' => 'Sudah diperiksa']);
        $admin->is_admin = false;
        $admin->save();
        $this->getJson('/api/admin/reports', $headers)->assertForbidden();
        $admin->is_admin = true;
        $admin->save();
        $this->postJson('/api/admin/logout', [], $headers)->assertOk();
        $this->getJson('/api/admin/reports', $headers)->assertUnauthorized();
        $this->assertDatabaseCount('admin_sessions', 0);
        $this->assertDatabaseMissing('admin_sessions', ['token_hash' => $token]);
    }

    public function test_expired_session_is_rejected(): void
    {
        $user = User::factory()->create();
        DB::table('admin_sessions')->insert(['token_hash' => hash('sha256', str_repeat('b', 64)),
            'user_id' => $user->id, 'expires_at' => now()->subMinute()]);
        $this->getJson('/api/admin/reports', ['Authorization' => 'Bearer '.str_repeat('b', 64)])->assertUnauthorized();
    }

    public function test_sync_traffic_does_not_use_up_admin_login_attempts(): void
    {
        $admin = User::factory()->create(['password' => 'test-password-123']);
        $admin->is_admin = true;
        $admin->save();
        foreach (range(1, 10) as $attempt) {
            $this->getJson('/api/sync/pull')->assertOk();
        }

        $this->postJson('/api/admin/login', ['email' => $admin->email, 'password' => 'test-password-123'])
            ->assertOk();
    }

    public function test_admin_can_reject_and_cannot_choose_arbitrary_status(): void
    {
        $user = User::factory()->create();
        $user->is_admin = true;
        $user->save();
        $token = str_repeat('c', 64);
        DB::table('admin_sessions')->insert(['token_hash' => hash('sha256', $token),
            'user_id' => $user->id, 'expires_at' => now()->addDay()]);
        $headers = ['Authorization' => 'Bearer '.$token];
        $id = (string) Str::uuid();
        $this->postJson('/api/sync/push', ['id' => $id, 'category' => 'Longsor', 'danger' => 2,
            'description' => '', 'latitude' => -2, 'longitude' => 106, 'accuracy' => 10,
            'anonymous' => true, 'updated_at' => now()->toIso8601String()],
            ['X-Report-Key' => str_repeat('d', 72)])->assertOk();
        $url = '/api/admin/reports/'.$id.'/verify';
        $this->postJson($url, ['decision_id' => (string) Str::uuid(), 'status' => 'dipulihkan'], $headers)->assertUnprocessable();
        $this->postJson($url, ['decision_id' => (string) Str::uuid(), 'status' => 'ditolak', 'note' => 'Lokasi keliru'], $headers)->assertOk();
        $this->assertDatabaseHas('reports', ['id' => $id, 'status' => 'ditolak', 'verification_note' => 'Lokasi keliru']);
    }

    public function test_admin_report_list_is_paginated(): void
    {
        $user = User::factory()->create();
        $user->is_admin = true;
        $user->save();
        $token = str_repeat('e', 64);
        DB::table('admin_sessions')->insert(['token_hash' => hash('sha256', $token),
            'user_id' => $user->id, 'expires_at' => now()->addDay()]);
        $headers = ['Authorization' => 'Bearer '.$token];
        foreach (range(1, 3) as $index) {
            $this->postJson('/api/sync/push', [
                'id' => (string) Str::uuid(), 'category' => 'Longsor', 'danger' => 2,
                'description' => '', 'latitude' => -2, 'longitude' => 106,
                'accuracy' => 10, 'anonymous' => true,
                'updated_at' => now()->toIso8601String(),
            ], ['X-Report-Key' => str_repeat((string) $index, 72)])->assertOk();
        }

        $first = $this->getJson('/api/admin/reports?per_page=2', $headers)->assertOk()
            ->assertJsonCount(2, 'reports')->assertJsonPath('has_more', true);
        $second = $this->getJson('/api/admin/reports?per_page=2&page=2', $headers)->assertOk()
            ->assertJsonCount(1, 'reports')->assertJsonPath('has_more', false);
        $this->assertNotContains(
            $second->json('reports.0.id'),
            $first->json('reports.*.id'),
        );
        $this->getJson('/api/admin/reports?per_page=0', $headers)->assertUnprocessable();
    }
}
