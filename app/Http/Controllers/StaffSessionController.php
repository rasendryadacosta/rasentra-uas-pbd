<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class StaffSessionController
{
    public function create(Request $request)
    {
        $id = $request->session()->get('staff.iduser');
        if ($id && DB::selectOne('SELECT u.iduser FROM user u JOIN toko t ON t.iduser = u.iduser
            WHERE u.iduser = ? AND u.idrole = 1 AND t.idtoko = 1', [$id])) {
            return to_route('staff.dashboard');
        }
        $request->session()->forget('staff');

        return view('auth.login');
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'username' => 'required|string|max:45',
            'password' => 'required|string|max:100',
            'idtoko' => 'missing',
        ]);
        $account = DB::selectOne('SELECT u.iduser, u.username, u.password
            FROM user u JOIN toko t ON t.iduser = u.iduser
            WHERE u.username = ? AND u.idrole = 1 AND t.idtoko = 1', [$data['username']]);
        if (! $account || ! password_verify($data['password'], $account->password)) {
            return back()->withErrors(['username' => 'Nama pengguna atau kata sandi belum cocok.'])
                ->withInput($request->only('username'));
        }

        // Hanya pertahankan sesi belanja saat beralih ke panel pengelola.
        $shopping = $request->session()->only(['cart', 'buyer']);
        $request->session()->invalidate();
        $request->session()->regenerateToken();
        $request->session()->put($shopping);
        $request->session()->put('staff', [
            'iduser' => (int) $account->iduser,
            'username' => $account->username,
        ]);

        return to_route('staff.dashboard');
    }

    public function destroy(Request $request)
    {
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return to_route('catalog');
    }
}
