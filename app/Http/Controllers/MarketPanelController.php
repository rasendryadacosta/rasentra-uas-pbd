<?php

namespace App\Http\Controllers;

use App\Services\DigitalStock;
use App\Services\TradeService;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class MarketPanelController
{
    public function orders()
    {
        $orders = DB::select("SELECT p.*, (SELECT GROUP_CONCAT(CONCAT(i.nama_produk, ' × ', i.jumlah)
            ORDER BY i.idbarang SEPARATOR ', ') FROM item_pesanan i WHERE i.idpesanan=p.idpesanan) AS produk
            FROM pesanan p ORDER BY p.idpesanan DESC LIMIT 100");

        return view('staff.orders', compact('orders'));
    }

    public function reprice(Request $request, int $id, TradeService $trade)
    {
        $data = $request->validate([
            'versi' => 'required|integer|min:1', 'margin_aktif' => 'required|boolean',
            'margin_persen' => 'required|numeric|decimal:0,2|between:0,100',
        ]);
        $trade->reprice($id, $request->integer('versi'), session('staff.iduser'),
            $request->boolean('margin_aktif'), (string) $data['margin_persen']);

        return to_route('staff.orders')->with('success', 'Total diperbarui. Pembeli perlu menyetujui harga terbaru.');
    }

    private function inventory(?int $shop = null): array
    {
        return DB::select('SELECT b.*, t.nama AS nama_toko, COALESCE((SELECT stock FROM kartu_stok k
            WHERE k.idbarang=b.idbarang ORDER BY idkartu_stok DESC LIMIT 1),0) AS stok,
            (SELECT COUNT(*) FROM stok_digital d WHERE d.idbarang=b.idbarang AND d.iddetail_penjualan IS NULL) AS siap
            FROM barang b JOIN toko t ON b.idtoko=t.idtoko WHERE (? IS NULL OR b.idtoko=?) ORDER BY t.nama, b.nama',
            [$shop, $shop]);
    }

    public function access()
    {
        return view('staff.access', ['products' => $this->inventory()]);
    }

    public function addAccess(Request $request, DigitalStock $stock)
    {
        // Jangan teruskan nilai akses ke "old input", log, atau halaman daftar stok.
        $id = $request->integer('idbarang');
        $value = $request->input('akses');
        $shop = $request->routeIs('seller.*') ? session('seller.idtoko') : null;
        if (! is_string($value) || trim($value) === '' || mb_strlen($value) > 2000) {
            return back()->withErrors(['akses' => 'Masukkan satu akses, maksimal 2.000 karakter.']);
        }
        try {
            $failure = DB::transaction(function () use ($id, $shop, $stock, $value) {
                $product = DB::selectOne('SELECT * FROM barang WHERE idbarang=? AND (? IS NULL OR idtoko=?) FOR UPDATE',
                    [$id, $shop, $shop]);
                abort_unless($product, 404);
                if ($product->pengiriman === 'konsultasi') {
                    return 'Produk konsultasi tidak memerlukan kode akses.';
                }
                if ($product->pengiriman === 'tautan' &&
                    (! filter_var(trim($value), FILTER_VALIDATE_URL) || ! str_starts_with(trim($value), 'https://'))) {
                    return 'Gunakan tautan undangan atau aktivasi HTTPS yang valid.';
                }
                $stock->add($id, $value);

                return null;
            });
        } catch (QueryException $e) {
            if (($e->errorInfo[1] ?? 0) != 1062) {
                throw $e;
            }
            $failure = 'Akses ini sudah pernah disimpan.';
        }

        return $failure ? back()->withErrors(['akses' => $failure]) : back()->with('success', 'Satu akses digital telah disimpan.');
    }

    public function seller()
    {
        $id = session('seller.idtoko');
        $shop = DB::selectOne('SELECT * FROM toko WHERE idtoko=?', [$id]);
        $products = $this->inventory($id);
        $sales = DB::select('SELECT d.nama_produk,d.harga_dasar,d.jumlah,p.idpenjualan,p.created_at
            FROM detail_penjualan d JOIN penjualan p ON d.penjualan_idpenjualan=p.idpenjualan
            WHERE d.idtoko=? ORDER BY p.idpenjualan DESC LIMIT 100', [$id]);

        return view('seller.dashboard', compact('shop', 'products', 'sales'));
    }

    public function profile(Request $request)
    {
        $data = $request->validate(['whatsapp' => ['nullable', 'regex:/^[1-9][0-9]{7,14}$/D']]);
        DB::update('UPDATE toko SET whatsapp=? WHERE idtoko=? AND iduser=?',
            [$data['whatsapp'] ?? null, session('seller.idtoko'), session('seller.iduser')]);

        return back()->with('success', 'Kontak toko diperbarui.');
    }

    public function offer(Request $request)
    {
        $data = $request->validate([
            'nama' => 'required|string|max:45', 'harga' => 'required|integer|between:1,1000000000',
            'jenis' => ['required', Rule::in(array_keys(config('marketplace.categories')))],
            'pengiriman' => 'required|in:akun,tautan,kode,konsultasi', 'deskripsi' => 'required|string|max:500',
        ]);
        $unit = match ($data['pengiriman']) {
            'konsultasi' => 3, 'kode' => 2, default => 1,
        };
        try {
            DB::insert('INSERT INTO barang (nama, harga, jenis, idtoko, pengiriman, deskripsi, idsatuan)
                VALUES (?,?,?,?,?,?,?)', [$data['nama'], $data['harga'], $data['jenis'], session('seller.idtoko'),
                $data['pengiriman'], $data['deskripsi'], $unit]);
        } catch (QueryException $e) {
            if (($e->errorInfo[1] ?? 0) != 1062) {
                throw $e;
            }
            throw ValidationException::withMessages(['nama' => 'Produk dengan nama ini sudah ada di tokomu.']);
        }

        return back()->with('success', 'Produk ditambahkan. Untuk penjualan instan, siapkan akses dan minta petugas mencatat penerimaan.');
    }

    public function edit(Request $request, int $id)
    {
        $data = $request->validate(['harga' => 'required|integer|between:1,1000000000', 'status' => 'required|boolean']);
        $shop = session('seller.idtoko');
        abort_unless(DB::selectOne('SELECT idbarang FROM barang WHERE idbarang=? AND idtoko=?', [$id, $shop]), 404);
        DB::update('UPDATE barang SET harga=?,status=? WHERE idbarang=? AND idtoko=?',
            [$data['harga'], (int) $data['status'], $id, $shop]);

        return back()->with('success', 'Produk diperbarui.');
    }
}
