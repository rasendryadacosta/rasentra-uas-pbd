<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class EnsureStaff
{
    public function handle(Request $request, Closure $next, string $role = 'staff'): Response
    {
        if (! session("$role.iduser")) {
            return redirect()->guest(route('login'));
        }
        $allowed = $role === 'seller'
            ? DB::selectOne('SELECT u.iduser FROM user u JOIN toko t ON t.iduser=u.iduser
                WHERE u.iduser=? AND u.idrole=2 AND t.idtoko=?', [session('seller.iduser'), session('seller.idtoko')])
            : DB::selectOne('SELECT iduser FROM user WHERE iduser=? AND idrole=1', [session('staff.iduser')]);
        abort_unless($allowed, 403);

        return $next($request);
    }
}
