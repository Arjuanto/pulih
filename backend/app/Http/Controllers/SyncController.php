<?php

namespace App\Http\Controllers;

use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\StreamedResponse;

class SyncController extends Controller
{
    private function key(Request $request): string
    {
        $key = $request->header('X-Report-Key', '');
        abort_unless(is_string($key) && preg_match('/^[a-zA-Z0-9-]{64,128}$/D', $key), 403);

        return hash('sha256', $key);
    }

    public function push(Request $request): JsonResponse
    {
        $key = $this->key($request);
        $data = $request->validate([
            'id' => ['required', 'uuid'],
            'category' => ['required', Rule::in(['Kolong', 'Lahan gundul', 'Longsor'])],
            'danger' => ['required', 'integer', 'between:1,3'],
            'description' => ['present', 'nullable', 'string', 'max:2000'],
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
            'accuracy' => ['required', 'numeric', 'min:0'],
            'anonymous' => ['required', 'boolean'],
            'contact' => ['nullable', 'string', 'max:200'],
            'updated_at' => ['required', 'date'],
            'status' => ['prohibited'],
            'user_id' => ['prohibited'],
        ]);
        $data['description'] ??= '';
        $clientUpdatedAt = CarbonImmutable::parse($data['updated_at'])->utc()->min(now());
        unset($data['updated_at']);

        return DB::transaction(function () use ($data, $key, $clientUpdatedAt): JsonResponse {
            $now = now();
            DB::table('reports')->insertOrIgnore([
                ...$data, 'upload_key_hash' => $key,
                'client_updated_at' => $clientUpdatedAt,
                'created_at' => $now, 'updated_at' => $now,
            ]);
            $report = DB::table('reports')->where('id', $data['id'])->lockForUpdate()->first();
            abort_unless($report && hash_equals($report->upload_key_hash, $key), 403);
            if ($report->deleted_at === null && $report->status === 'menunggu' && $clientUpdatedAt->greaterThan(CarbonImmutable::parse($report->client_updated_at))) {
                DB::table('reports')->where('id', $data['id'])->update([
                    ...$data, 'client_updated_at' => $clientUpdatedAt, 'updated_at' => $now,
                ]);
            }

            return response()->json(['id' => $report->id, 'status' => $report->status,
                'verification_note' => $report->verification_note,
                'deleted_at' => $report->deleted_at]);
        });
    }

    public function delete(Request $request, string $id): JsonResponse
    {
        $key = $this->key($request);
        $report = DB::table('reports')->where('id', $id)->first();
        abort_unless($report, 404);
        abort_unless(hash_equals($report->upload_key_hash, $key), 403);
        abort_if($report->status !== 'menunggu', 409, 'Laporan yang sudah diverifikasi tidak dapat dihapus.');
        DB::table('reports')->where('id', $id)->update([
            'deleted_at' => now(), 'updated_at' => now(),
        ]);

        return response()->json(['ok' => true]);
    }

    public function photo(Request $request, string $id): JsonResponse
    {
        $key = $this->key($request);
        $data = $request->validate([
            'id' => ['required', 'uuid'],
            'photo' => ['required', 'file', 'image', 'mimes:jpg,jpeg,png,webp', 'max:10240'],
        ]);

        return DB::transaction(function () use ($request, $id, $key, $data): JsonResponse {
            $report = DB::table('reports')->where('id', $id)->lockForUpdate()->first();
            abort_unless($report && hash_equals($report->upload_key_hash, $key), 403);
            abort_if($report->deleted_at !== null, 410);
            $existing = DB::table('report_photos')->where('id', $data['id'])->first();
            if ($existing) {
                abort_unless($existing->report_id === $id, 409);

                return response()->json(['id' => $existing->id, 'path' => $existing->path]);
            }
            abort_if(DB::table('report_photos')->where('report_id', $id)->count() >= 3, 422, 'Maksimal tiga foto.');
            $file = $request->file('photo');
            $path = 'reports/'.$id.'/'.$data['id'].'.'.$file->extension();
            abort_unless(Storage::disk('local')->putFileAs(dirname($path), $file, basename($path)), 500);
            DB::table('report_photos')->insert([
                'id' => $data['id'], 'report_id' => $id, 'path' => $path,
                'created_at' => now(), 'updated_at' => now(),
            ]);
            DB::table('reports')->where('id', $id)->update(['updated_at' => now()]);

            return response()->json(['id' => $data['id'], 'path' => $path]);
        });
    }

    public function statuses(Request $request): JsonResponse
    {
        $data = $request->validate([
            'reports' => ['present', 'array', 'max:100'],
            'reports.*.id' => ['required', 'uuid'],
            'reports.*.key' => ['required', 'string', 'regex:/^[a-zA-Z0-9-]{64,128}$/D'],
        ]);

        $statuses = [];
        foreach ($data['reports'] as $entry) {
            $report = DB::table('reports')->where('id', $entry['id'])
                ->first(['id', 'status', 'verification_note', 'deleted_at', 'upload_key_hash']);
            if ($report === null || ! hash_equals($report->upload_key_hash, hash('sha256', $entry['key']))) {
                continue;
            }
            $statuses[] = [
                'id' => $report->id,
                'status' => $report->status,
                'verification_note' => $report->verification_note,
                'deleted_at' => $report->deleted_at,
            ];
        }

        return response()->json(['reports' => $statuses]);
    }

    public function pull(Request $request): JsonResponse
    {
        $data = $request->validate([
            'since' => ['nullable', 'date', 'before_or_equal:now'],
            'after' => ['nullable', 'string', 'max:512'],
            'limit' => ['nullable', 'integer', 'between:1,200'],
        ]);
        $limit = $data['limit'] ?? 100;
        $cursor = now()->utc();

        $query = DB::table('reports')->where('updated_at', '<=', $cursor);
        if (isset($data['after'])) {
            [$updatedAt, $id] = $this->decodeCursor($data['after']);
            $query->where(function ($query) use ($updatedAt, $id): void {
                $query->where('updated_at', '>', $updatedAt)
                    ->orWhere(function ($query) use ($updatedAt, $id): void {
                        $query->where('updated_at', $updatedAt)->where('id', '>', $id);
                    });
            });
        } elseif (isset($data['since'])) {
            $query->where('updated_at', '>=', CarbonImmutable::parse($data['since'])->utc());
        }

        $rows = $query->orderBy('updated_at')->orderBy('id')->limit($limit + 1)
            ->get(['id', 'category', 'danger', 'description', 'latitude', 'longitude',
                'status', 'created_at', 'updated_at', 'deleted_at', 'recovered']);
        $page = $rows->take($limit);
        $last = $page->last();
        $next = $rows->count() > $limit && $last !== null ? $this->encodeCursor($last) : null;
        $reports = $page->map(function (object $report): array {
            if ($report->deleted_at !== null || $report->status !== 'terverifikasi') {
                return ['id' => $report->id, 'deleted_at' => $report->deleted_at ?? $report->updated_at,
                    'visibility_only' => $report->deleted_at === null];
            }

            return [...(array) $report,
                'created_at' => CarbonImmutable::parse($report->created_at)->toIso8601String(),
                'updated_at' => CarbonImmutable::parse($report->updated_at)->toIso8601String(),
                'photos' => DB::table('report_photos')->where('report_id', $report->id)->pluck('id'),
                'recovery_status' => $report->recovered ? 'dipulihkan' : 'Belum ditandai dipulihkan',
                'activities' => RecoveryController::timeline($report->id),
            ];
        });

        return response()->json([
            'reports' => $reports,
            'cursor' => $cursor->toIso8601String(),
            'next' => $next,
        ]);
    }

    private function encodeCursor(object $report): string
    {
        return rtrim(strtr(base64_encode($report->updated_at.'|'.$report->id), '+/', '-_'), '=');
    }

    /**
     * @return array{0: CarbonImmutable, 1: string}
     */
    private function decodeCursor(string $cursor): array
    {
        $decoded = base64_decode(strtr($cursor, '-_', '+/'), true);
        abort_unless(is_string($decoded) && substr_count($decoded, '|') === 1, 422, 'Cursor tidak valid.');
        [$updatedAt, $id] = explode('|', $decoded, 2);
        abort_unless(Str::isUuid($id), 422, 'Cursor tidak valid.');

        return [CarbonImmutable::parse($updatedAt)->utc(), $id];
    }

    public function showPhoto(string $id): StreamedResponse
    {
        $photo = DB::table('report_photos')
            ->join('reports', 'reports.id', '=', 'report_photos.report_id')
            ->where('report_photos.id', $id)
            ->where('reports.status', 'terverifikasi')
            ->whereNull('reports.deleted_at')
            ->first(['report_photos.path']);
        abort_unless($photo && Storage::disk('local')->exists($photo->path), 404);

        return Storage::disk('local')->response($photo->path, null, [
            'Cache-Control' => 'private, no-store', 'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    public function showAdminPhoto(string $id): StreamedResponse
    {
        $photo = DB::table('report_photos')->join('reports', 'reports.id', '=', 'report_photos.report_id')
            ->where('report_photos.id', $id)->whereNull('reports.deleted_at')->first(['report_photos.path']);
        abort_unless($photo && Storage::disk('local')->exists($photo->path), 404);

        return Storage::disk('local')->response($photo->path, null, [
            'Cache-Control' => 'private, no-store', 'X-Content-Type-Options' => 'nosniff',
        ]);
    }
}
