<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class AdminController extends Controller
{
    public function login(Request $request): JsonResponse
    {
        $data = $request->validate(['email' => ['required', 'email'], 'password' => ['required', 'string', 'max:200']]);
        $user = DB::table('users')->where('email', $data['email'])->first();
        $valid = Hash::check($data['password'], $user?->password ?? '$2y$12$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2uheWG/igi.');
        if (! $valid || ! $user?->is_admin) {
            throw ValidationException::withMessages(['email' => 'Email atau kata sandi admin tidak valid.']);
        }
        $token = bin2hex(random_bytes(32));
        DB::table('admin_sessions')->where('expires_at', '<=', now())->delete();
        DB::table('admin_sessions')->insert(['token_hash' => hash('sha256', $token),
            'user_id' => $user->id, 'expires_at' => now()->addDays(7)]);

        return response()->json(['token' => $token, 'name' => $user->name]);
    }

    public function logout(Request $request): JsonResponse
    {
        DB::table('admin_sessions')->where('token_hash', hash('sha256', $request->bearerToken()))->delete();

        return response()->json(['ok' => true]);
    }

    public function reports(Request $request): JsonResponse
    {
        $data = $request->validate([
            'page' => ['nullable', 'integer', 'min:1'],
            'per_page' => ['nullable', 'integer', 'between:1,200'],
        ]);
        $perPage = $data['per_page'] ?? 50;
        $page = $data['page'] ?? 1;
        $rows = DB::table('reports')->whereNull('deleted_at')
            ->orderByDesc('created_at')->orderByDesc('id')
            ->offset(($page - 1) * $perPage)
            ->limit($perPage + 1)
            ->get(['id', 'category', 'danger', 'description', 'latitude', 'longitude', 'accuracy',
                'status', 'updated_at', 'verification_note', 'recovered', 'contact']);
        $hasMore = $rows->count() > $perPage;
        $reports = $rows->take($perPage)->map(fn (object $report): array => [...(array) $report,
            'photos' => DB::table('report_photos')->where('report_id', $report->id)->pluck('id'),
            'activities' => RecoveryController::timeline($report->id)]);

        return response()->json(['reports' => $reports, 'has_more' => $hasMore]);
    }

    public function verify(Request $request, string $id): JsonResponse
    {
        $data = $request->validate([
            'decision_id' => ['required', 'uuid'],
            'status' => ['required', Rule::in(['terverifikasi', 'ditolak'])],
            'note' => ['nullable', 'string', 'max:2000'],
        ]);

        return DB::transaction(function () use ($id, $data): JsonResponse {
            $report = DB::table('reports')->where('id', $id)->whereNull('deleted_at')->lockForUpdate()->first();
            abort_unless($report, 404);
            if ($report->verification_id === $data['decision_id']) {
                return response()->json(['status' => $report->status]);
            }
            abort_unless($report->status === 'menunggu', 409, 'Laporan sudah diputuskan admin lain.');
            DB::table('reports')->where('id', $id)->update([
                'status' => $data['status'], 'verification_note' => $data['note'] ?? null,
                'verification_id' => $data['decision_id'], 'updated_at' => now(),
            ]);

            return response()->json(['status' => $data['status']]);
        });
    }
}
