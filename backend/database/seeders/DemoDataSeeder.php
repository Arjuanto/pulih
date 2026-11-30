<?php

namespace Database\Seeders;

use Carbon\CarbonImmutable;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Ramsey\Uuid\Uuid;

class DemoDataSeeder extends Seeder
{
    /**
     * Demo reports around Desa Namang, Kabupaten Bangka Tengah.
     *
     * Foto berasal dari database/seeders/demo-photos (Wikimedia Commons,
     * lisensi bebas). Lihat ATRIBUSI.md di folder tersebut sebelum demo publik.
     *
     * @var list<array{
     *     key: string,
     *     category: string,
     *     danger: int,
     *     description: string,
     *     latitude: float,
     *     longitude: float,
     *     accuracy: float,
     *     anonymous: bool,
     *     status: string,
     *     note: string|null,
     *     days_ago: int,
     *     photos: list<string>,
     *     recovered: bool,
     *     activities: list<array{key: string, type: string, quantity: int, note: string, days_ago: int, before: string, after: string}>
     * }>
     */
    private const REPORTS = [
        [
            'key' => 'kolong-belakang-kebun',
            'category' => 'Kolong',
            'danger' => 3,
            'description' => 'Kolong bekas tambang timah di belakang kebun warga. Tebing setinggi kurang lebih 8 meter tanpa pagar, anak-anak sering bermain di tepinya.',
            'latitude' => -2.28741,
            'longitude' => 106.18132,
            'accuracy' => 8.5,
            'anonymous' => false,
            'status' => 'terverifikasi',
            'note' => 'Sudah dicek bersama perangkat desa. Papan peringatan dipasang minggu depan.',
            'days_ago' => 34,
            'photos' => ['kolong-1.jpg', 'kolong-2.jpg', 'kolong-3.jpg'],
            'recovered' => true,
            'activities' => [
                ['key' => 'pagar-kolong-belakang-kebun', 'type' => 'pagar pengaman', 'quantity' => 120, 'note' => 'Pagar kawat 120 meter mengelilingi tepi kolong bersama warga RT 03.', 'days_ago' => 21, 'before' => 'kolong-1.jpg', 'after' => 'longsor-3.jpg'],
                ['key' => 'tanam-kolong-belakang-kebun', 'type' => 'penanaman', 'quantity' => 350, 'note' => 'Penanaman 350 bibit trembesi dan mahoni di bibir kolong.', 'days_ago' => 18, 'before' => 'kolong-2.jpg', 'after' => 'tanam-2.jpg'],
            ],
        ],
        [
            'key' => 'kolong-tepi-jalan',
            'category' => 'Kolong',
            'danger' => 3,
            'description' => 'Kolong tepat di sisi jalan desa, tidak berpagar dan airnya dalam. Sudah dua kali motor warga terperosok saat malam.',
            'latitude' => -2.29105,
            'longitude' => 106.18874,
            'accuracy' => 6.2,
            'anonymous' => false,
            'status' => 'terverifikasi',
            'note' => 'Prioritas tinggi karena berbatasan langsung dengan jalan desa.',
            'days_ago' => 27,
            'photos' => ['kolong-2.jpg', 'kolong-1.jpg'],
            'recovered' => true,
            'activities' => [
                ['key' => 'kolam-kolong-tepi-jalan', 'type' => 'kolam ikan', 'quantity' => 2, 'note' => 'Dua kolam ikan nila dikelola BUMDes memanfaatkan bekas kolong.', 'days_ago' => 14, 'before' => 'kolong-3.jpg', 'after' => 'kolong-1.jpg'],
                ['key' => 'tanam-kolong-tepi-jalan', 'type' => 'penanaman', 'quantity' => 500, 'note' => 'Penanaman 500 bibit di area tanggul dan sekeliling kolam.', 'days_ago' => 12, 'before' => 'kolong-3.jpg', 'after' => 'tanam-1.jpg'],
            ],
        ],
        [
            'key' => 'lahan-gundul-bukit',
            'category' => 'Lahan gundul',
            'danger' => 2,
            'description' => 'Lahan gundul bekas penambangan di bukit kecil. Saat hujan tanahnya terbawa ke saluran air warga.',
            'latitude' => -2.28312,
            'longitude' => 106.17985,
            'accuracy' => 11.4,
            'anonymous' => true,
            'status' => 'terverifikasi',
            'note' => 'Diverifikasi dari foto dan kunjungan lapangan.',
            'days_ago' => 41,
            'photos' => ['gundul-1.jpg', 'gundul-2.jpg'],
            'recovered' => true,
            'activities' => [
                ['key' => 'tanam-lahan-gundul-bukit', 'type' => 'penanaman', 'quantity' => 250, 'note' => 'Penanaman 250 bibit akasia dan rumput vetiver penahan erosi.', 'days_ago' => 9, 'before' => 'gundul-1.jpg', 'after' => 'tanam-2.jpg'],
            ],
        ],
        [
            'key' => 'longsor-lereng-utara',
            'category' => 'Longsor',
            'danger' => 3,
            'description' => 'Lereng utara longsor setelah hujan deras. Retakan masih melebar dan mengancam dua rumah di bawahnya.',
            'latitude' => -2.29488,
            'longitude' => 106.19112,
            'accuracy' => 5.8,
            'anonymous' => false,
            'status' => 'terverifikasi',
            'note' => 'Warga di bawah lereng sudah diimbau mengungsi sementara.',
            'days_ago' => 19,
            'photos' => ['longsor-1.jpg', 'longsor-2.jpg', 'longsor-3.jpg'],
            'recovered' => false,
            'activities' => [
                ['key' => 'pagar-longsor-lereng-utara', 'type' => 'pagar pengaman', 'quantity' => 80, 'note' => 'Pemasangan pagar pengaman dan terpal penutup retakan.', 'days_ago' => 7, 'before' => 'longsor-1.jpg', 'after' => 'longsor-3.jpg'],
                ['key' => 'tanam-longsor-lereng-utara', 'type' => 'penanaman', 'quantity' => 150, 'note' => 'Penanaman 150 bibit bambu dan vetiver di atas lereng.', 'days_ago' => 5, 'before' => 'longsor-2.jpg', 'after' => 'tanam-3.jpg'],
            ],
        ],
        [
            'key' => 'lahan-gundul-kebun-karet',
            'category' => 'Lahan gundul',
            'danger' => 2,
            'description' => 'Bekas lubang tambang yang diratakan, tanahnya tandus dan tidak ditanami sejak dua tahun lalu.',
            'latitude' => -2.28567,
            'longitude' => 106.19401,
            'accuracy' => 9.1,
            'anonymous' => false,
            'status' => 'terverifikasi',
            'note' => 'Lokasi masuk daftar prioritas pemulihan semester ini.',
            'days_ago' => 15,
            'photos' => ['gundul-2.jpg', 'gundul-3.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
        [
            'key' => 'kolong-sawah',
            'category' => 'Kolong',
            'danger' => 2,
            'description' => 'Kolong kecil di pinggir sawah, airnya keruh dan dipakai warga untuk mencuci. Perlu pengecekan kualitas air.',
            'latitude' => -2.27964,
            'longitude' => 106.18523,
            'accuracy' => 14.7,
            'anonymous' => true,
            'status' => 'terverifikasi',
            'note' => 'Perlu uji kualitas air bersama puskesmas.',
            'days_ago' => 11,
            'photos' => ['kolong-3.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
        [
            'key' => 'longsor-jalan-desa',
            'category' => 'Longsor',
            'danger' => 3,
            'description' => 'Material longsor menutup separuh badan jalan desa penghubung dua dusun. Kendaraan roda dua masih bisa lewat bergantian.',
            'latitude' => -2.29671,
            'longitude' => 106.18309,
            'accuracy' => 7.3,
            'anonymous' => false,
            'status' => 'terverifikasi',
            'note' => 'Sudah dilaporkan ke dinas PU untuk pembersihan alat berat.',
            'days_ago' => 6,
            'photos' => ['longsor-1.jpg', 'longsor-3.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
        [
            'key' => 'lahan-gundul-dekat-sekolah',
            'category' => 'Lahan gundul',
            'danger' => 1,
            'description' => 'Tanah gundul di seberang SD Negeri 2, berdebu saat kemarau dan becek saat hujan.',
            'latitude' => -2.28855,
            'longitude' => 106.18712,
            'accuracy' => 10.2,
            'anonymous' => false,
            'status' => 'terverifikasi',
            'note' => 'Aman, cukup ditanami pohon peneduh.',
            'days_ago' => 4,
            'photos' => ['gundul-3.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
        [
            'key' => 'kolong-baru',
            'category' => 'Kolong',
            'danger' => 3,
            'description' => 'Kolong baru dibuka tanpa izin. Masih ada aktivitas alat berat saat laporan dibuat.',
            'latitude' => -2.29245,
            'longitude' => 106.17655,
            'accuracy' => 6.9,
            'anonymous' => true,
            'status' => 'menunggu',
            'note' => null,
            'days_ago' => 2,
            'photos' => ['kolong-2.jpg', 'kolong-3.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
        [
            'key' => 'longsor-belakang-rumah',
            'category' => 'Longsor',
            'danger' => 2,
            'description' => 'Tanah di belakang rumah warga ambles sekitar satu meter setelah hujan semalam.',
            'latitude' => -2.28439,
            'longitude' => 106.19028,
            'accuracy' => 4.4,
            'anonymous' => false,
            'status' => 'menunggu',
            'note' => null,
            'days_ago' => 1,
            'photos' => ['longsor-2.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
        [
            'key' => 'lahan-gundul-pinggir-sungai',
            'category' => 'Lahan gundul',
            'danger' => 2,
            'description' => 'Lahan gundul di pinggir sungai, tidak ada vegetasi penahan sehingga tanah terus terkikis.',
            'latitude' => -2.28112,
            'longitude' => 106.19337,
            'accuracy' => 12.8,
            'anonymous' => true,
            'status' => 'menunggu',
            'note' => null,
            'days_ago' => 0,
            'photos' => ['gundul-1.jpg', 'gundul-3.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
        [
            'key' => 'kolong-hoaks',
            'category' => 'Kolong',
            'danger' => 1,
            'description' => 'Laporan menyebut kolong besar, tetapi setelah dicek lokasinya hanya genangan air hujan di lahan kosong.',
            'latitude' => -2.28693,
            'longitude' => 106.17844,
            'accuracy' => 22.5,
            'anonymous' => true,
            'status' => 'ditolak',
            'note' => 'Bukan kolong tambang. Titik sudah diperiksa petugas desa.',
            'days_ago' => 8,
            'photos' => ['kolong-1.jpg'],
            'recovered' => false,
            'activities' => [],
        ],
    ];

    public function run(): void
    {
        $now = CarbonImmutable::now();

        $this->removePreviousDemo();

        foreach (self::REPORTS as $report) {
            $this->seedReport($report, $now);
        }

        $this->createDemoAdmin();

        $verified = count(array_filter(self::REPORTS, fn (array $report): bool => $report['status'] === 'terverifikasi'));
        $this->command?->info('Data demo siap: '.count(self::REPORTS).' laporan ('.$verified.' terverifikasi), '
            .'7 aktivitas pemulihan, 22 foto di sekitar Desa Namang.');
    }

    /**
     * @param  array{key: string, category: string, danger: int, description: string, latitude: float, longitude: float, accuracy: float, anonymous: bool, status: string, note: string|null, days_ago: int, photos: list<string>, recovered: bool, activities: list<array{key: string, type: string, quantity: int, note: string, days_ago: int, before: string, after: string}>}  $report
     */
    private function seedReport(array $report, CarbonImmutable $now): void
    {
        $id = $this->demoUuid('report.'.$report['key']);
        $createdAt = $now->subDays($report['days_ago'])->subMinutes(mt_rand(0, 600));

        DB::table('reports')->insert([
            'id' => $id,
            'upload_key_hash' => hash('sha256', $this->uploadKey($report['key'])),
            'category' => $report['category'],
            'danger' => $report['danger'],
            'description' => $report['description'],
            'latitude' => $report['latitude'],
            'longitude' => $report['longitude'],
            'accuracy' => $report['accuracy'],
            'anonymous' => $report['anonymous'],
            'status' => $report['status'],
            'verification_note' => $report['note'],
            'verification_id' => $report['status'] === 'menunggu' ? null : $this->demoUuid('verification.'.$report['key']),
            'client_updated_at' => $createdAt,
            'created_at' => $createdAt,
            // Tanggal cerita tetap historis, tetapi updated_at harus "sekarang":
            // /api/sync/pull hanya mengirim baris dengan updated_at >= cursor perangkat.
            'updated_at' => $now,
        ]);

        foreach ($report['photos'] as $index => $photo) {
            $photoId = $this->demoUuid('photo.'.$report['key'].'.'.($index + 1));
            $path = 'reports/'.$id.'/'.$photoId.'.jpg';
            Storage::disk('local')->put($path, $this->photo($photo));
            DB::table('report_photos')->insert([
                'id' => $photoId,
                'report_id' => $id,
                'path' => $path,
                'created_at' => $createdAt,
                'updated_at' => $createdAt,
            ]);
        }

        foreach ($report['activities'] as $activity) {
            $activityId = $this->demoUuid('activity.'.$activity['key']);
            $activityAt = $now->subDays($activity['days_ago'])->subMinutes(mt_rand(0, 300));
            $beforePath = 'recovery/'.$activityId.'/before.jpg';
            $afterPath = 'recovery/'.$activityId.'/after.jpg';
            Storage::disk('local')->put($beforePath, $this->photo($activity['before']));
            Storage::disk('local')->put($afterPath, $this->photo($activity['after']));
            DB::table('recovery_activities')->insert([
                'id' => $activityId,
                'report_id' => $id,
                'type' => $activity['type'],
                'quantity' => $activity['quantity'],
                'note' => $activity['note'],
                'date' => $activityAt->toDateString(),
                'before_path' => $beforePath,
                'after_path' => $afterPath,
                'created_at' => $activityAt,
                'updated_at' => $activityAt,
            ]);
        }

        DB::table('reports')->where('id', $id)->update([
            'recovered' => $report['recovered'],
        ]);
    }

    private function photo(string $name): string
    {
        $path = database_path('seeders/demo-photos/'.$name);
        abort_unless(is_file($path), 500, 'Foto demo tidak ditemukan: '.$name);

        return (string) file_get_contents($path);
    }

    private function removePreviousDemo(): void
    {
        $reportIds = [];

        foreach (self::REPORTS as $report) {
            $id = $this->demoUuid('report.'.$report['key']);
            $reportIds[] = $id;
            Storage::disk('local')->deleteDirectory('reports/'.$id);

            foreach ($report['activities'] as $activity) {
                Storage::disk('local')->deleteDirectory('recovery/'.$this->demoUuid('activity.'.$activity['key']));
            }
        }

        DB::table('recovery_activities')->whereIn('report_id', $reportIds)->delete();
        DB::table('report_photos')->whereIn('report_id', $reportIds)->delete();
        DB::table('reports')->whereIn('id', $reportIds)->delete();
    }

    /**
     * Opsional: isi PULIH_DEMO_ADMIN_PASSWORD di .env untuk membuat akun admin demo.
     * Jalankan tanpa config cache (php artisan config:clear) agar env() terbaca.
     */
    private function createDemoAdmin(): void
    {
        $email = (string) env('PULIH_DEMO_ADMIN_EMAIL', 'admin@desa.id');
        $password = env('PULIH_DEMO_ADMIN_PASSWORD');

        if (! is_string($password) || strlen($password) < 12) {
            $this->command?->line('Akun admin tidak diubah. Buat manual dengan: php artisan pulih:create-admin <email>');

            return;
        }

        $exists = DB::table('users')->where('email', $email)->exists();
        $values = ['name' => 'Admin Desa Namang', 'email' => $email, 'is_admin' => true, 'password' => Hash::make($password)];

        if ($exists) {
            DB::table('users')->where('email', $email)->update($values);
        } else {
            DB::table('users')->insert([...$values, 'created_at' => now(), 'updated_at' => now()]);
        }

        $this->command?->info('Akun admin demo: '.$email);
    }

    private function demoUuid(string $name): string
    {
        return Uuid::uuid5(Uuid::NAMESPACE_URL, 'pulih.demo.'.$name)->toString();
    }

    /**
     * Kunci unggah 72 karakter agar perangkat demo dapat mengirim ulang
     * laporan yang sama tanpa membuat duplikat (lihat lib/demo_history.dart).
     */
    private function uploadKey(string $key): string
    {
        return $this->demoUuid('upload.'.$key.'.a').$this->demoUuid('upload.'.$key.'.b');
    }
}
