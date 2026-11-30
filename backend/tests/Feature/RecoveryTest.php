<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class RecoveryTest extends TestCase
{
    use RefreshDatabase;

    public function test_recovery_requires_admin_and_verified_report_and_is_idempotent(): void
    {
        Storage::fake('local');
        $user = User::factory()->create();
        $user->is_admin = true;
        $user->save();
        $token = str_repeat('e', 64);
        DB::table('admin_sessions')->insert(['token_hash' => hash('sha256', $token),
            'user_id' => $user->id, 'expires_at' => now()->addDay()]);
        $headers = ['Authorization' => 'Bearer '.$token, 'Accept' => 'application/json'];
        $id = (string) Str::uuid();
        $this->postJson('/api/sync/push', ['id' => $id, 'category' => 'Kolong', 'danger' => 3,
            'description' => '', 'latitude' => -2, 'longitude' => 106, 'accuracy' => 20,
            'anonymous' => true, 'updated_at' => now()->toIso8601String()],
            ['X-Report-Key' => str_repeat('f', 72)])->assertOk();
        $activity = (string) Str::uuid();
        $data = fn (string $date): array => ['id' => $activity, 'type' => 'penanaman',
            'quantity' => 200, 'note' => 'Bibit lokal', 'date' => $date,
            'before' => UploadedFile::fake()->image('before.jpg'),
            'after' => UploadedFile::fake()->image('after.jpg')];
        $url = '/api/admin/reports/'.$id.'/activities';
        $this->post($url, $data('2026-01-01'), ['Accept' => 'application/json'])->assertUnauthorized();
        $this->post($url, $data('2026-01-01'), $headers)->assertConflict();
        DB::table('reports')->where('id', $id)->update(['status' => 'terverifikasi']);
        $this->post($url, $data('2999-01-01'), $headers)->assertUnprocessable();
        $this->post($url, $data('2026-01-01'), $headers)->assertOk();
        $this->post($url, $data('2026-01-01'), $headers)->assertOk();
        $this->assertDatabaseCount('recovery_activities', 1);
        $this->assertCount(2, Storage::disk('local')->allFiles());
        $this->get('/api/recovery/'.$activity.'/before')->assertOk();
        $this->get('/api/recovery/'.$activity.'/after')->assertOk();
        $this->postJson('/api/admin/reports/'.$id.'/recovered')->assertUnauthorized();
        $this->postJson('/api/admin/reports/'.$id.'/recovered', [], $headers)->assertOk();
        $this->postJson('/api/admin/reports/'.$id.'/recovered', [], $headers)->assertOk();
        $this->getJson('/api/sync/pull')->assertOk()->assertJsonPath('reports.0.recovery_status', 'dipulihkan')
            ->assertJsonPath('reports.0.activities.0.quantity', 200);
        DB::table('reports')->where('id', $id)->update(['deleted_at' => now()]);
        $this->get('/api/recovery/'.$activity.'/before')->assertNotFound();
        $this->get('/api/admin/recovery/'.$activity.'/after', $headers)->assertNotFound();
    }

    public function test_recovery_date_follows_wib_when_the_server_is_still_on_yesterday_utc(): void
    {
        Storage::fake('local');
        $this->travelTo('2026-11-20 23:30:00');

        $user = User::factory()->create();
        $user->is_admin = true;
        $user->save();
        $token = str_repeat('g', 64);
        DB::table('admin_sessions')->insert(['token_hash' => hash('sha256', $token),
            'user_id' => $user->id, 'expires_at' => now()->addDay()]);
        $headers = ['Authorization' => 'Bearer '.$token, 'Accept' => 'application/json'];
        $id = (string) Str::uuid();
        $this->postJson('/api/sync/push', ['id' => $id, 'category' => 'Kolong', 'danger' => 3,
            'description' => '', 'latitude' => -2, 'longitude' => 106, 'accuracy' => 20,
            'anonymous' => true, 'updated_at' => now()->toIso8601String()],
            ['X-Report-Key' => str_repeat('h', 72)])->assertOk();
        DB::table('reports')->where('id', $id)->update(['status' => 'terverifikasi']);

        $activity = (string) Str::uuid();
        $data = fn (string $date): array => ['id' => $activity, 'type' => 'penanaman',
            'quantity' => 50, 'note' => '', 'date' => $date,
            'before' => UploadedFile::fake()->image('before.jpg'),
            'after' => UploadedFile::fake()->image('after.jpg')];
        $url = '/api/admin/reports/'.$id.'/activities';

        $this->post($url, $data('2026-11-22'), $headers)->assertUnprocessable();
        $this->post($url, $data('2026-11-21'), $headers)->assertOk();
    }
}
