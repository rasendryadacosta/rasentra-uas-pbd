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

        // Hak akses selalu berasal dari database, termasuk untuk sesi lama.
        $account = DB::selectOne('SELECT idrole, username FROM vw_akun_panel WHERE iduser = ?', [$id]);
        if (! $account || ! in_array((int) $account->idrole, [1, 4], true)) {
            $request->session()->forget('staff');
            abort(403);
        }

        $role = (int) $account->idrole;
        $request->session()->put('staff.idrole', $role);
        $request->session()->put('staff.username', $account->username);

        if ($role === 4) {
            // Rute baru hanya dapat dipakai pengelola kecuali disertakan secara eksplisit.
            abort_unless($request->routeIs('staff.sales', 'staff.sales.store', 'staff.sales.show'), 403);
        }

        // ID toko ditentukan di server. Jangan salin input akses digital ke sesi validasi.
        if ($request->has('idtoko')) {
            return back()->withErrors(['idtoko' => 'ID toko tidak boleh dikirim lewat formulir.']);
        }

        return $next($request);
    }
}
