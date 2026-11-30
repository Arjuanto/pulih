<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class FullFlowTest extends TestCase
{
    use RefreshDatabase;

    public function test_full_api_flow_three_times_without_duplicate_reports_or_activities(): void
    {
        Storage::fake('local');
        $admin = User::factory()->create(['password' => 'test-password-123']);
        $admin->is_admin = true;
        $admin->save();
        $token = $this->postJson('/api/admin/login', ['email' => $admin->email,
            'password' => 'test-password-123'])->assertOk()->json('token');
        $headers = ['Authorization' => 'Bearer '.$token, 'Accept' => 'application/json'];

        for ($round = 1; $round <= 3; $round++) {
            $id = (string) Str::uuid();
            $owner = ['X-Report-Key' => Str::random(72), 'Accept' => 'application/json'];
            $report = ['id' => $id, 'category' => 'Kolong', 'danger' => 3,
                'description' => 'Uji alur '.$round, 'latitude' => -2.1, 'longitude' => 106.1,
                'accuracy' => 80, 'anonymous' => true, 'updated_at' => now()->toIso8601String()];
            $this->postJson('/api/sync/push', $report, $owner)->assertOk()->assertJsonPath('status', 'menunggu');
            $this->postJson('/api/sync/push', $report, $owner)->assertOk();
            $photoId = (string) Str::uuid();
            $photo = fn (): array => ['id' => $photoId, 'photo' => UploadedFile::fake()->image('location.jpg')];
            $this->post('/api/reports/'.$id.'/photos', $photo(), $owner)->assertOk();
            $this->post('/api/reports/'.$id.'/photos', $photo(), $owner)->assertOk();
            $this->get('/api/photos/'.$photoId)->assertNotFound();
            $this->getJson('/api/admin/reports', $headers)->assertOk()->assertJsonFragment(['id' => $id]);
            $decision = ['decision_id' => (string) Str::uuid(), 'status' => 'terverifikasi', 'note' => 'Diperiksa'];
            $this->postJson('/api/admin/reports/'.$id.'/verify', $decision)->assertUnauthorized();
            $this->postJson('/api/admin/reports/'.$id.'/verify', $decision, $headers)->assertOk();
            $this->postJson('/api/admin/reports/'.$id.'/verify', $decision, $headers)->assertOk();
            $this->postJson('/api/sync/push', $report, $owner)->assertOk()->assertJsonPath('status', 'terverifikasi');
            $this->get('/api/photos/'.$photoId)->assertOk();

            $activityId = (string) Str::uuid();
            $activity = fn (): array => ['id' => $activityId, 'type' => 'penanaman', 'quantity' => 200,
                'date' => '2026-01-01', 'note' => 'Bibit lokal',
                'before' => UploadedFile::fake()->image('before.jpg'),
                'after' => UploadedFile::fake()->image('after.jpg')];
            $this->post('/api/admin/reports/'.$id.'/activities', $activity(), $headers)->assertOk();
            $this->post('/api/admin/reports/'.$id.'/activities', $activity(), $headers)->assertOk();
            $this->postJson('/api/admin/reports/'.$id.'/recovered', [], $headers)->assertOk();
            $this->postJson('/api/admin/reports/'.$id.'/recovered', [], $headers)->assertOk();
            $this->get('/api/recovery/'.$activityId.'/before')->assertOk();
            $this->get('/api/recovery/'.$activityId.'/after')->assertOk();
            $reports = collect($this->getJson('/api/sync/pull')->assertOk()->json('reports'));
            $this->assertCount($round, $reports);
            $this->assertSame($round, $reports->where('recovery_status', 'dipulihkan')->count());
            $this->assertSame(200 * $round, $reports->sum(fn (array $row): int => collect($row['activities'])->where('type', 'penanaman')->sum('quantity')));
            $this->assertDatabaseCount('reports', $round);
            $this->assertDatabaseCount('report_photos', $round);
            $this->assertDatabaseCount('recovery_activities', $round);
            $this->assertSame(0, DB::table('reports')->whereNotNull('deleted_at')->count());
        }
        $this->postJson('/api/admin/logout', [], $headers)->assertOk();
        $this->getJson('/api/admin/reports', $headers)->assertUnauthorized();
    }
}
