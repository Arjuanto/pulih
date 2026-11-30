<?php

namespace Tests\Feature;

use Database\Seeders\DemoDataSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class DemoDataSeederTest extends TestCase
{
    use RefreshDatabase;

    public function test_demo_seeder_creates_pullable_reports_with_photos_and_recovery(): void
    {
        Storage::fake('local');
        $this->seed(DemoDataSeeder::class);

        $this->assertDatabaseCount('reports', 12);
        $this->assertSame(8, DB::table('reports')->where('status', 'terverifikasi')->count());
        $this->assertSame(3, DB::table('reports')->where('status', 'menunggu')->count());
        $this->assertSame(1, DB::table('reports')->where('status', 'ditolak')->count());
        $this->assertDatabaseCount('recovery_activities', 7);

        $pull = $this->getJson('/api/sync/pull')->assertOk();
        $reports = collect($pull->json('reports'));
        $this->assertCount(8, $reports->where('status', 'terverifikasi'));
        $this->assertCount(4, $reports->where('deleted_at', '!=', null));

        $recovered = $reports->firstWhere('recovered', true);
        $this->assertSame('dipulihkan', $recovered['recovery_status']);
        $this->assertNotEmpty($recovered['photos']);

        $seedlings = $reports->flatMap(fn (array $report): array => $report['activities'] ?? [])
            ->where('type', 'penanaman')->sum('quantity');
        $this->assertSame(1250, $seedlings);

        $verifiedPhotoIds = DB::table('report_photos')
            ->join('reports', 'reports.id', '=', 'report_photos.report_id')
            ->where('reports.status', 'terverifikasi')
            ->pluck('report_photos.id');
        $this->assertCount(16, $verifiedPhotoIds);
        foreach ($verifiedPhotoIds as $photo) {
            $this->get('/api/photos/'.$photo)->assertOk();
        }
        foreach (DB::table('recovery_activities')->get() as $activity) {
            $this->get('/api/recovery/'.$activity->id.'/before')->assertOk();
            $this->get('/api/recovery/'.$activity->id.'/after')->assertOk();
        }
    }

    public function test_default_seeder_does_not_load_demo_data(): void
    {
        $this->seed();

        $this->assertDatabaseCount('reports', 0);
        $this->assertDatabaseCount('recovery_activities', 0);
    }

    public function test_demo_seeder_is_idempotent(): void
    {
        Storage::fake('local');
        $this->seed(DemoDataSeeder::class);
        $this->seed(DemoDataSeeder::class);

        $this->assertDatabaseCount('reports', 12);
        $this->assertDatabaseCount('report_photos', 22);
        $this->assertDatabaseCount('recovery_activities', 7);
        $this->assertCount(22, Storage::disk('local')->files('reports', true));
    }

    public function test_demo_reports_are_delivered_to_devices_that_already_synced_before(): void
    {
        Storage::fake('local');
        $this->seed(DemoDataSeeder::class);

        // Perangkat yang cursor-nya sudah maju tetap harus menerima seluruh data demo.
        $pull = $this->getJson('/api/sync/pull?since='.urlencode(now()->subMinute()->toIso8601String()))
            ->assertOk();
        $reports = collect($pull->json('reports'));

        $this->assertCount(8, $reports->where('status', 'terverifikasi'));
        $this->assertSame(0, DB::table('reports')->where('updated_at', '<', now()->subMinute())->count());

        // Tanggal cerita di riwayat tetap historis, bukan semua "hari ini".
        $this->assertSame(8, DB::table('reports')->where('created_at', '<', now()->subDays(5))->count());
    }
}
