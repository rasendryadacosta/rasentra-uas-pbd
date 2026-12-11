<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class StaffSessionController
{
    public function create()
    {
        if (session('staff.iduser')) {
            return to_route('staff.dashboard');
        }
        if (session('seller.idtoko')) {
            return to_route('seller.dashboard');
        }

        return view('auth.login');
    }

    public function store(Request $request)
    {
        $data = $request->validate(['username' => 'required|string|max:45', 'password' => 'required|string|max:100']);
        $account = DB::selectOne('SELECT u.iduser, u.username, u.password, u.idrole, r.nama_role, t.idtoko
            FROM user u JOIN role r ON r.idrole=u.idrole LEFT JOIN toko t ON t.iduser=u.iduser
            WHERE u.username=? AND u.idrole IN (1,2)', [$data['username']]);
        if (! $account || ! password_verify($data['password'], $account->password)
            || ($account->idrole == 2 && ! $account->idtoko)) {
            return back()->withErrors(['username' => 'Nama pengguna atau kata sandi belum cocok.'])
                ->withInput($request->only('username'));
        }
        $role = $account->idrole == 1 ? 'staff' : 'seller';
        unset($account->password);
        $request->session()->forget(['staff', 'seller', 'url.intended']);
        $request->session()->regenerate();
        $request->session()->put($role, (array) $account);

        return to_route($role.'.dashboard');
    }

    public function destroy(Request $request)
    {
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return to_route('catalog');
    }
}
