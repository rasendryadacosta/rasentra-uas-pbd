<?php

namespace App\Http\Controllers;

use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class AccountController
{
    public function login(Request $request)
    {
        $token = $request->validate(['token' => 'nullable|string|regex:/^[a-f0-9]{64}$/D'])['token'] ?? null;

        return response()->view('shop.login', compact('token'))->header('Referrer-Policy', 'no-referrer');
    }

    public function authenticate(Request $request)
    {
        $data = $request->validate([
            'username' => 'required|email|max:190', 'password' => 'required|string|max:100',
            'token' => 'nullable|string|regex:/^[a-f0-9]{64}$/D',
        ]);
        $user = DB::selectOne('SELECT * FROM user WHERE email=? AND idrole=3', [$data['username']]);
        if (! $user || ! password_verify($data['password'], $user->password)) {
            throw ValidationException::withMessages(['username' => 'Email atau kata sandi belum cocok.']);
        }

        return $this->signedIn($request, $user);
    }

    public function register(Request $request)
    {
        $data = $request->validate([
            'username' => 'required|string|min:2|max:45', 'email' => 'required|email|max:190',
            'password' => 'required|string|confirmed|min:8|max:72', 'token' => 'nullable|string|regex:/^[a-f0-9]{64}$/D',
        ]);
        try {
            DB::insert('INSERT INTO user (username,email,password,idrole) VALUES (?,?,?,3)',
                [$data['username'], mb_strtolower($data['email']), password_hash($data['password'], PASSWORD_BCRYPT)]);
        } catch (QueryException $e) {
            if (($e->errorInfo[1] ?? 0) != 1062) {
                throw $e;
            }
            throw ValidationException::withMessages(['email' => 'Nama pengguna atau email telah terdaftar.']);
        }

        return $this->signedIn($request, DB::selectOne('SELECT * FROM user WHERE iduser=?', [DB::getPdo()->lastInsertId()]));
    }

    private function signedIn(Request $request, object $user)
    {
        $request->session()->regenerate();
        $request->session()->put('buyer', ['iduser' => (int) $user->iduser, 'username' => $user->username, 'email' => $user->email]);

        return $request->filled('token') ? $this->claim($request, $request->input('token')) : to_route('buyer.history');
    }

    public function claim(Request $request, string $token)
    {
        if (! session('buyer.iduser')) {
            return to_route('buyer.login', ['token' => $token]);
        }
        // Tautkan tepat satu pesanan. Login dengan email saja tidak boleh mengambil semua struk tamu.
        $changed = DB::update("UPDATE pesanan SET idpembeli=? WHERE token=? AND email=? AND status='lunas'
            AND idpembeli IS NULL", [session('buyer.iduser'), $token, session('buyer.email')]);
        if (! $changed) {
            return to_route('buyer.history')->withErrors(['token' => 'Struk belum dapat ditautkan. Gunakan akun dengan email yang sama dengan pesanan lunas.']);
        }

        return to_route('order', $token)->with('success', 'Struk tersimpan di riwayat pembelian.');
    }

    public function history()
    {
        if (! session('buyer.iduser')) {
            return to_route('buyer.login');
        }
        $orders = DB::select("SELECT p.*, (SELECT GROUP_CONCAT(nama_produk ORDER BY idbarang SEPARATOR ', ')
            FROM item_pesanan WHERE idpesanan=p.idpesanan) AS produk FROM pesanan p
            WHERE idpembeli=? ORDER BY idpesanan DESC", [session('buyer.iduser')]);

        return response()->view('shop.history', compact('orders'))->header('Cache-Control', 'private, no-store');
    }

    public function logout(Request $request)
    {
        $request->session()->forget('buyer');
        $request->session()->regenerate(true);
        $request->session()->regenerateToken();

        return to_route('catalog');
    }
}
