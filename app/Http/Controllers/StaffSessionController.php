<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class StaffSessionController
{
    public function create(Request $request)
    {
        $id = $request->session()->get('staff.iduser');
        if ($id) {
            $account = DB::selectOne('SELECT iduser, username, idrole FROM vw_akun_panel WHERE iduser = ?', [$id]);
            if ($account) {
                return $this->enter($request, $account);
            }
            $request->session()->forget('staff');
        }

        return view('auth.login');
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'username' => 'required|string|max:45',
            'password' => 'required|string|max:100',
            'idtoko' => 'missing',
            'idrole' => 'missing',
        ]);
        $account = DB::selectOne('SELECT iduser, username, password, idrole FROM vw_akun_panel
            WHERE username = ?', [$data['username']]);
        if (! $account || ! password_verify($data['password'], $account->password)) {
            return back()->withErrors(['username' => 'Nama pengguna atau kata sandi belum cocok.'])
                ->withInput($request->only('username'));
        }

        // Hanya pertahankan sesi belanja saat beralih ke panel.
        $shopping = $request->session()->only(['cart', 'buyer']);
        $request->session()->invalidate();
        $request->session()->regenerateToken();
        $request->session()->put($shopping);

        return $this->enter($request, $account);
    }

    private function enter(Request $request, object $account)
    {
        $role = (int) $account->idrole;
        $request->session()->put('staff', [
            'iduser' => (int) $account->iduser,
            'username' => $account->username,
            'idrole' => $role,
        ]);

        return to_route($role === 4 ? 'staff.sales' : 'staff.dashboard');
    }

    public function destroy(Request $request)
    {
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return to_route('catalog');
    }
}
