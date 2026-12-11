<?php

namespace App\Http\Controllers;

use App\Services\DigitalStock;
use App\Services\TradeService;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class StorePanelController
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

    private function inventory(): array
    {
        return DB::select('SELECT b.*, COALESCE((SELECT stock FROM kartu_stok k
            WHERE k.idbarang=b.idbarang ORDER BY idkartu_stok DESC LIMIT 1),0) AS stok,
            (SELECT COUNT(*) FROM stok_digital d WHERE d.idbarang=b.idbarang AND d.iddetail_penjualan IS NULL) AS siap
            FROM barang b WHERE b.idtoko = 1 ORDER BY b.nama');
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
        if (! is_string($value) || trim($value) === '' || mb_strlen($value) > 2000) {
            return back()->withErrors(['akses' => 'Masukkan satu akses, maksimal 2.000 karakter.']);
        }
        try {
            $failure = DB::transaction(function () use ($id, $stock, $value) {
                $product = DB::selectOne('SELECT * FROM barang WHERE idbarang=? AND idtoko=1 FOR UPDATE', [$id]);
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

    public function profile(Request $request)
    {
        $data = $request->validate([
            'whatsapp' => ['present', 'nullable', 'string', 'regex:/^[1-9][0-9]{7,14}$/D'],
        ], [
            'whatsapp.regex' => 'Gunakan 8–15 angka dengan kode negara, tanpa tanda + atau spasi.',
        ]);
        DB::update('UPDATE toko SET whatsapp=? WHERE idtoko=1 AND iduser=?',
            [$data['whatsapp'], $request->session()->get('staff.iduser')]);

        return to_route('staff.dashboard')->with('success', 'Nomor WhatsApp toko diperbarui.');
    }
}
