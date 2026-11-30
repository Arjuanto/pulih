<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class RequireAdmin
{
    /**
     * Handle an incoming request.
     *
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $token = $request->bearerToken();
        abort_unless(is_string($token) && strlen($token) === 64, 401);
        $session = DB::table('admin_sessions')->join('users', 'users.id', '=', 'admin_sessions.user_id')
            ->where('token_hash', hash('sha256', $token))
            ->where('expires_at', '>', now())->first(['users.id', 'users.is_admin']);
        abort_unless($session, 401);
        abort_unless($session->is_admin, 403);

        return $next($request);
    }
}
