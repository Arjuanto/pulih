<?php

namespace Tests\Feature;

use Carbon\CarbonImmutable;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

class SyncTest extends TestCase
{
    use RefreshDatabase;

    public function test_sync_is_idempotent_and_enforces_report_ownership_and_server_status(): void
    {
        Storage::fake('local');
        $key = str_repeat('a', 72);
        $headers = ['X-Report-Key' => $key];
        $report = ['id' => (string) Str::uuid(), 'category' => 'Kolong', 'danger' => 3,
            'description' => '', 'latitude' => -2.1, 'longitude' => 106.1,
            'accuracy' => 80, 'anonymous' => true, 'updated_at' => now()->toIso8601String()];
        $this->postJson('/api/sync/push', $report, $headers)->assertOk()->assertJsonPath('status', 'menunggu');
        $this->postJson('/api/sync/push', $report, $headers)->assertOk();
        $this->assertDatabaseCount('reports', 1);
        $this->postJson('/api/sync/push', [...$report, 'status' => 'terverifikasi'], $headers)->assertUnprocessable();
        $this->postJson('/api/sync/push', $report, ['X-Report-Key' => str_repeat('b', 72)])->assertForbidden();
        $this->getJson('/api/sync/pull')->assertOk()->assertJsonMissing(['category' => 'Kolong']);

        $photoId = (string) Str::uuid();
        $photo = fn () => ['id' => $photoId, 'photo' => UploadedFile::fake()->image('test.jpg')];
        $this->post('/api/reports/'.$report['id'].'/photos', $photo(), $headers)->assertOk();
        $this->post('/api/reports/'.$report['id'].'/photos', $photo(), $headers)->assertOk();
        $this->assertDatabaseCount('report_photos', 1);
        $this->assertCount(1, Storage::disk('local')->allFiles());
        $this->get('/api/photos/'.$photoId)->assertNotFound();
        $this->postJson('/api/sync/push', [...$report,
            'description' => 'Versi baru', 'updated_at' => now()->addMinute()->toIso8601String()], $headers)->assertOk();
        $this->assertDatabaseHas('reports', ['id' => $report['id'], 'description' => 'Versi baru', 'status' => 'menunggu']);

        DB::table('reports')->where('id', $report['id'])->update(['status' => 'terverifikasi']);
        $this->get('/api/photos/'.$photoId)->assertOk();
        $this->postJson('/api/sync/push', $report, $headers)->assertOk()->assertJsonPath('status', 'terverifikasi');
        $response = $this->getJson('/api/sync/pull')->assertOk()->assertJsonPath('reports.0.category', 'Kolong');
        $this->assertNotNull($response->json('reports.0.created_at'));
        $this->assertArrayNotHasKey('upload_key_hash', $response->json('reports.0'));
        $response->assertJsonPath('reports.0.photos.0', $photoId);
        $this->assertArrayNotHasKey('user_id', (array) DB::table('reports')->first());
        $this->postJson('/api/sync/push', [...$report,
            'description' => 'Versi lama', 'updated_at' => now()->subDay()->toIso8601String()], $headers)->assertOk();
        $this->assertDatabaseHas('reports', ['id' => $report['id'], 'description' => 'Versi baru']);
        $this->postJson('/api/sync/push', [...$report,
            'description' => 'Setelah verifikasi', 'updated_at' => now()->addMinutes(2)->toIso8601String()], $headers)->assertOk();
        $this->assertDatabaseHas('reports', ['id' => $report['id'], 'description' => 'Versi baru', 'status' => 'terverifikasi']);
        $this->postJson('/api/sync/push', [...$report, 'latitude' => 91], $headers)->assertUnprocessable();
        $this->post('/api/reports/'.$report['id'].'/photos',
            ['id' => (string) Str::uuid(), 'photo' => UploadedFile::fake()->create('bad.txt')],
            [...$headers, 'Accept' => 'application/json'])->assertUnprocessable();
        DB::table('reports')->where('id', $report['id'])->update(['deleted_at' => now(), 'updated_at' => now()]);
        $this->get('/api/photos/'.$photoId)->assertNotFound();
        $this->getJson('/api/sync/pull')->assertOk()->assertJsonMissing(['category' => 'Kolong']);
    }

    public function test_status_refresh_requires_the_report_key_and_returns_server_status(): void
    {
        $key = str_repeat('c', 72);
        $headers = ['X-Report-Key' => $key];
        $id = (string) Str::uuid();
        $this->postJson('/api/sync/push', [
            'id' => $id, 'category' => 'Longsor', 'danger' => 2, 'description' => '',
            'latitude' => -2.1, 'longitude' => 106.1, 'accuracy' => 10,
            'anonymous' => true, 'updated_at' => now()->toIso8601String(),
        ], $headers)->assertOk();
        DB::table('reports')->where('id', $id)->update([
            'status' => 'terverifikasi', 'verification_note' => 'Sesuai lokasi',
        ]);

        $this->postJson('/api/sync/status', ['reports' => [
            ['id' => $id, 'key' => $key],
        ]])->assertOk()->assertJsonPath('reports.0.status', 'terverifikasi')
            ->assertJsonPath('reports.0.verification_note', 'Sesuai lokasi');

        $this->postJson('/api/sync/status', ['reports' => [
            ['id' => $id, 'key' => str_repeat('d', 72)],
        ]])->assertOk()->assertJsonCount(0, 'reports');
    }

    public function test_public_pull_never_exposes_reporter_contact(): void
    {
        $id = (string) Str::uuid();
        $this->postJson('/api/sync/push', [
            'id' => $id, 'category' => 'Kolong', 'danger' => 3, 'description' => '',
            'latitude' => -2.1, 'longitude' => 106.1, 'accuracy' => 10,
            'anonymous' => false, 'contact' => '0812-3456-7890',
            'updated_at' => now()->toIso8601String(),
        ], ['X-Report-Key' => str_repeat('e', 72)])->assertOk();
        DB::table('reports')->where('id', $id)->update(['status' => 'terverifikasi']);

        $this->getJson('/api/sync/pull')->assertOk()
            ->assertJsonPath('reports.0.id', $id)
            ->assertJsonMissingPath('reports.0.contact');
    }

    public function test_phone_clock_running_ahead_is_clamped_instead_of_blocking_the_queue(): void
    {
        $headers = ['X-Report-Key' => str_repeat('f', 72)];
        $report = ['id' => (string) Str::uuid(), 'category' => 'Longsor', 'danger' => 2,
            'description' => '', 'latitude' => -2.1, 'longitude' => 106.1, 'accuracy' => 10,
            'anonymous' => true, 'updated_at' => now()->addHours(7)->toIso8601String()];

        $this->postJson('/api/sync/push', $report, $headers)->assertOk();
        $stored = CarbonImmutable::parse(DB::table('reports')->value('client_updated_at'));
        $this->assertTrue($stored->lessThanOrEqualTo(now()));

        $this->postJson('/api/sync/push', [...$report, 'description' => 'Koreksi',
            'updated_at' => now()->addHours(7)->addMinute()->toIso8601String()], $headers)->assertOk();
        $this->assertDatabaseHas('reports', ['id' => $report['id'], 'description' => 'Koreksi']);
    }

    public function test_delete_needs_the_report_key_and_reports_unknown_ids_as_not_found(): void
    {
        $key = str_repeat('g', 72);
        $id = (string) Str::uuid();
        $this->postJson('/api/sync/push', [
            'id' => $id, 'category' => 'Kolong', 'danger' => 1, 'description' => '',
            'latitude' => -2.1, 'longitude' => 106.1, 'accuracy' => 10,
            'anonymous' => true, 'updated_at' => now()->toIso8601String(),
        ], ['X-Report-Key' => $key])->assertOk();

        $this->deleteJson('/api/reports/'.$id, [], ['X-Report-Key' => str_repeat('h', 72)])->assertForbidden();
        $this->deleteJson('/api/reports/'.Str::uuid(), [], ['X-Report-Key' => $key])->assertNotFound();
        $this->deleteJson('/api/reports/'.$id, [], ['X-Report-Key' => $key])->assertOk();
        $this->assertNotNull(DB::table('reports')->where('id', $id)->value('deleted_at'));
    }

    public function test_pull_paginates_with_a_stable_cursor(): void
    {
        foreach ([3, 2, 1] as $minutes) {
            DB::table('reports')->insert([
                'id' => (string) Str::uuid(),
                'upload_key_hash' => hash('sha256', (string) $minutes),
                'category' => 'Kolong',
                'danger' => 2,
                'description' => '',
                'latitude' => -2.1,
                'longitude' => 106.1,
                'accuracy' => 10,
                'anonymous' => true,
                'status' => 'terverifikasi',
                'client_updated_at' => now()->subMinutes($minutes),
                'created_at' => now()->subMinutes($minutes),
                'updated_at' => now()->subMinutes($minutes),
            ]);
        }

        $first = $this->getJson('/api/sync/pull?limit=2')->assertOk()
            ->assertJsonCount(2, 'reports');
        $next = $first->json('next');
        $this->assertIsString($next);

        $second = $this->getJson('/api/sync/pull?limit=2&after='.urlencode($next))
            ->assertOk()->assertJsonCount(1, 'reports')->assertJsonPath('next', null);
        $ids = [...$first->json('reports.*.id'), ...$second->json('reports.*.id')];
        $this->assertCount(3, array_unique($ids));

        $this->getJson('/api/sync/pull?limit=0')->assertUnprocessable();
        $this->getJson('/api/sync/pull?after=bukan-cursor')->assertUnprocessable();
    }
}
