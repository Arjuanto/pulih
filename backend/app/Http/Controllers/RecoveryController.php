<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\StreamedResponse;

class RecoveryController extends Controller
{
    /**
     * The pilot runs on WIB while the server stores timestamps in UTC.
     */
    private const LOCAL_TIMEZONE = 'Asia/Jakarta';

    public function store(Request $request, string $id): JsonResponse
    {
        $data = $request->validate([
            'id' => ['required', 'uuid'],
            'type' => ['required', Rule::in(['penanaman', 'pagar pengaman', 'kolam ikan', 'lainnya'])],
            'quantity' => ['required', 'integer', 'min:0', 'max:100000000'],
            'note' => ['nullable', 'string', 'max:2000'],
            'date' => ['required', 'date_format:Y-m-d', 'before_or_equal:'.now(self::LOCAL_TIMEZONE)->toDateString()],
            'before' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:10240'],
            'after' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:10240'],
        ]);

        return DB::transaction(function () use ($request, $id, $data): JsonResponse {
            $report = DB::table('reports')->where('id', $id)->whereNull('deleted_at')->lockForUpdate()->first();
            abort_unless($report && $report->status === 'terverifikasi', 409, 'Lokasi harus terverifikasi.');
            $existing = DB::table('recovery_activities')->where('id', $data['id'])->first();
            if ($existing) {
                abort_unless($existing->report_id === $id, 409);

                return response()->json(['id' => $existing->id]);
            }
            $paths = [];
            foreach (['before', 'after'] as $phase) {
                $file = $request->file($phase);
                $path = 'recovery/'.$data['id'].'/'.$phase.'.'.$file->extension();
                abort_unless(Storage::disk('local')->putFileAs(dirname($path), $file, basename($path)), 500);
                $paths[$phase.'_path'] = $path;
            }
            DB::table('recovery_activities')->insert([
                'id' => $data['id'], 'report_id' => $id, 'type' => $data['type'],
                'quantity' => $data['quantity'], 'note' => $data['note'] ?? '', 'date' => $data['date'],
                ...$paths, 'created_at' => now(), 'updated_at' => now(),
            ]);
            DB::table('reports')->where('id', $id)->update(['updated_at' => now()]);

            return response()->json(['id' => $data['id']]);
        });
    }

    public function recovered(string $id): JsonResponse
    {
        return DB::transaction(function () use ($id): JsonResponse {
            $report = DB::table('reports')->where('id', $id)->whereNull('deleted_at')->lockForUpdate()->first();
            abort_unless($report && $report->status === 'terverifikasi', 409, 'Lokasi harus terverifikasi.');
            if (! $report->recovered) {
                DB::table('reports')->where('id', $id)->update(['recovered' => true, 'updated_at' => now()]);
            }

            return response()->json(['recovered' => true]);
        });
    }

    public static function timeline(string $id): array
    {
        return DB::table('recovery_activities')->where('report_id', $id)->orderBy('date')->orderBy('id')
            ->get(['id', 'type', 'quantity', 'note', 'date'])->map(fn (object $activity): array => (array) $activity)->all();
    }

    public function photo(Request $request, string $id, string $phase): StreamedResponse
    {
        abort_unless(in_array($phase, ['before', 'after'], true), 404);
        $query = DB::table('recovery_activities')->join('reports', 'reports.id', '=', 'recovery_activities.report_id')
            ->where('recovery_activities.id', $id)->whereNull('reports.deleted_at');
        if (! $request->is('api/admin/*')) {
            $query->where('reports.status', 'terverifikasi');
        }
        $activity = $query->first(['recovery_activities.'.$phase.'_path as path']);
        abort_unless($activity && Storage::disk('local')->exists($activity->path), 404);

        return Storage::disk('local')->response($activity->path, null, [
            'Cache-Control' => 'private, no-store', 'X-Content-Type-Options' => 'nosniff',
        ]);
    }
}
