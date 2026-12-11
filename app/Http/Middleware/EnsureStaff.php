<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class EnsureStaff
{
    public function handle(Request $request, Closure $next): Response
    {
        $id = $request->session()->get('staff.iduser');
        if (! $id) {
            return redirect()->guest(route('login'));
        }

        // Hak pengelola harus tetap valid meskipun kepemilikan berubah selama sesi.
        $owner = DB::selectOne('SELECT u.iduser FROM user u JOIN toko t ON t.iduser = u.iduser
            WHERE u.iduser = ? AND u.idrole = 1 AND t.idtoko = 1', [$id]);
        if (! $owner) {
            $request->session()->forget('staff');
            abort(403);
        }

        // ID toko ditentukan di server. Jangan salin input akses digital ke sesi validasi.
        if ($request->has('idtoko')) {
            return back()->withErrors(['idtoko' => 'ID toko tidak boleh dikirim lewat formulir.']);
        }

        return $next($request);
    }
}
