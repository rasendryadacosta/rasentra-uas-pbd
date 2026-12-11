<?php

namespace App\Http\Controllers;

use App\Services\DigitalStock;
use App\Services\TradeService;
use Illuminate\Database\QueryException;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;

class StaffController
{
    private const CATEGORIES = ['A' => 'AI', 'D' => 'Desain', 'P' => 'Produktivitas', 'E' => 'Edukasi', 'R' => 'Rapat'];

    private const DELIVERY = ['akun' => 'ID dan kata sandi', 'tautan' => 'Tautan aktivasi', 'kode' => 'Kode lisensi', 'konsultasi' => 'Konsultasi WhatsApp'];

    public function __construct(private readonly TradeService $trade) {}

    public function dashboard(): View
    {
        $summary = (array) DB::selectOne('SELECT * FROM vw_ringkasan_panel');
        $recent = $this->saleRows();
        $shop = DB::selectOne('SELECT whatsapp FROM vw_data_toko WHERE idtoko = 1');

        return view('staff.dashboard', compact('summary', 'recent', 'shop'));
    }

    public function products(): View
    {
        $products = DB::select('SELECT * FROM vw_master_barang ORDER BY idbarang DESC');
        $units = DB::select('SELECT * FROM vw_satuan_aktif ORDER BY nama_satuan');
        foreach ($products as $product) {
            $product->revisi = $this->productRevision($product);
        }

        return view('staff.products', [
            'categories' => self::CATEGORIES, 'delivery' => self::DELIVERY,
        ] + compact('products', 'units'));
    }

    public function storeProduct(Request $request): RedirectResponse
    {
        $data = $request->validate($this->productRules() + ['idtoko' => ['missing']]);

        return $this->write($request, function () use ($data) {
            DB::insert('INSERT INTO vw_data_barang (nama, jenis, idsatuan, harga, status, idtoko, pengiriman, deskripsi)
                VALUES (?, ?, ?, ?, ?, 1, ?, ?)', [
                $data['nama'], $data['jenis'], $data['idsatuan'], $data['harga'],
                $data['status'], $data['pengiriman'], $data['deskripsi'],
            ]);

            return redirect()->route('staff.products')->with('success', 'Barang baru sudah ditambahkan.');
        });
    }

    public function updateProduct(Request $request, int $id): RedirectResponse
    {
        // Form ringkas hanya menerima harga. Form edit umum juga dapat mengirim sebagian kolom.
        $fields = $this->productRules();
        $rules = ['idtoko' => ['missing'], 'revisi' => ['sometimes', 'string', 'size:64']];
        foreach ($fields as $column => $checks) {
            $rules[$column] = $request->isMethod('patch')
                ? ($column === 'harga' ? $checks : ['missing'])
                : ['sometimes', ...$checks];
        }
        $data = $request->validate($rules);
        $values = array_intersect_key($data, $fields);
        if (! $values) {
            throw ValidationException::withMessages(['produk' => 'Pilih data produk yang ingin diubah.']);
        }

        return $this->write($request, function () use ($values, $id, $data) {
            $changed = DB::transaction(function () use ($values, $id, $data) {
                $original = DB::selectOne(
                    'SELECT * FROM vw_data_barang WHERE idbarang = ? AND idtoko = 1 FOR UPDATE', [$id],
                );
                abort_unless($original, 404);
                if (isset($data['revisi']) && ! hash_equals($this->productRevision($original), $data['revisi'])) {
                    throw ValidationException::withMessages([
                        'produk' => 'Produk sudah berubah. Muat ulang sebelum mengedit lagi.',
                    ]);
                }

                // Nama kolom hanya berasal dari aturan tetap di server. Nilai selalu diikat dengan ?.
                $changes = [];
                foreach ($values as $column => $value) {
                    if ((string) $original->$column !== (string) $value) {
                        $changes[$column] = $value;
                    }
                }
                if (! $changes) {
                    return false;
                }
                if (isset($changes['pengiriman']) && (
                    DB::selectOne('SELECT idbarang FROM vw_data_stok_digital WHERE idbarang = ? LIMIT 1 FOR UPDATE', [$id])
                    || DB::selectOne('SELECT idbarang FROM vw_data_item_pesanan WHERE idbarang = ? LIMIT 1 FOR UPDATE', [$id])
                )) {
                    throw ValidationException::withMessages([
                        'pengiriman' => 'Cara pengiriman terkunci karena produk sudah punya stok digital atau pesanan.',
                    ]);
                }

                if (array_keys($changes) === ['harga']) {
                    DB::update('UPDATE vw_data_barang SET harga = ? WHERE idbarang = ? AND idtoko = 1',
                        [$changes['harga'], $id]);
                } else {
                    $set = implode(', ', array_map(static fn (string $column) => "$column = ?", array_keys($changes)));
                    DB::update("UPDATE vw_data_barang SET $set WHERE idbarang = ? AND idtoko = 1",
                        [...array_values($changes), $id]);
                }

                return true;
            }, 3);

            return redirect()->route('staff.products')->with('success',
                $changed ? 'Perubahan barang sudah disimpan.' : 'Data produk tetap sama.');
        });
    }

    public function destroyProduct(Request $request, int $id): RedirectResponse
    {
        return $this->write($request, function () use ($id) {
            // Foreign key mencegah penghapusan produk yang sudah memiliki riwayat.
            abort_if(DB::delete('DELETE FROM vw_data_barang WHERE idbarang = ? AND idtoko = 1', [$id]) === 0, 404);

            return redirect()->route('staff.products')->with('success', 'Barang sudah dihapus.');
        });
    }

    public function procurement(): View
    {
        $orders = DB::select('SELECT * FROM vw_pengadaan ORDER BY idpengadaan DESC LIMIT 100');
        $vendors = DB::select('SELECT * FROM vw_vendor_aktif ORDER BY nama_vendor');
        $products = $this->activeProducts();

        return view('staff.procurement', compact('orders', 'vendors', 'products'));
    }

    public function storeOrder(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'idvendor' => ['required', 'integer', 'min:1', 'max:2147483647'],
            ...$this->itemRules(true),
        ]);

        return $this->write($request, function () use ($request, $data) {
            $id = DB::selectOne('CALL sp_simpan_pengadaan(?, ?, ?)', [
                $this->staffId($request), $data['idvendor'], $this->itemJson($data['items']),
            ])->idpengadaan;

            return redirect()->route('staff.procurement.show', $id)->with('success', 'Pengadaan sudah dicatat. Stok masuk setelah penerimaan disahkan.');
        });
    }

    public function showOrder(int $id): View
    {
        $order = DB::selectOne('SELECT * FROM vw_pengadaan WHERE idpengadaan = ?', [$id]);
        abort_if($order === null, 404);
        $items = DB::select(
            'SELECT * FROM vw_detail_pengadaan WHERE idpengadaan = ? ORDER BY iddetail_pengadaan', [$id],
        );

        return view('staff.order', compact('order', 'items'));
    }

    public function receipts(): View
    {
        $receipts = DB::select('SELECT * FROM vw_penerimaan ORDER BY idpenerimaan DESC LIMIT 100');
        $orders = DB::select(
            "SELECT * FROM vw_pengadaan WHERE status = 'P' AND idpenerimaan IS NULL ORDER BY idpengadaan DESC",
        );

        return view('staff.receipts', compact('receipts', 'orders'));
    }

    public function storeReceipt(Request $request): RedirectResponse
    {
        $data = $request->validate(['idpengadaan' => ['required', 'integer', 'min:1']]);

        // Versi UAS menerima pesanan penuh. Kita salin daftar pesanan, lalu prosedur memeriksa ulang jumlahnya.
        $items = DB::select(
            'SELECT idbarang, jumlah, harga_satuan FROM vw_detail_pengadaan WHERE idpengadaan = ? ORDER BY idbarang',
            [$data['idpengadaan']],
        );

        return $this->write($request, function () use ($request, $data, $items) {
            $id = DB::selectOne('CALL sp_simpan_penerimaan(?, ?, ?)', [
                $this->staffId($request), $data['idpengadaan'], $this->itemJson($items),
            ])->idpenerimaan;

            return redirect()->route('staff.receipts.show', $id)->with('success', 'Draft penerimaan sudah dibuat.');
        });
    }

    public function showReceipt(int $id): View
    {
        $receipt = DB::selectOne('SELECT * FROM vw_penerimaan WHERE idpenerimaan = ?', [$id]);
        abort_if($receipt === null, 404);
        $items = DB::select(
            'SELECT * FROM vw_detail_penerimaan WHERE idpenerimaan = ? ORDER BY iddetail_penerimaan', [$id],
        );

        return view('staff.receipt', compact('receipt', 'items'));
    }

    public function postReceipt(Request $request, int $id): RedirectResponse
    {
        return $this->write($request, function () use ($request, $id) {
            // Kita sahkan lewat prosedur. Trigger yang mencatat stok masuk saat status berubah.
            DB::selectOne('CALL sp_sahkan_penerimaan(?, ?)', [$this->staffId($request), $id]);

            return redirect()->route('staff.receipts.show', $id)->with('success', 'Penerimaan sudah sah dan stok masuk tercatat.');
        });
    }

    public function sales(): View
    {
        $policy = DB::selectOne('SELECT persen, status FROM vw_data_margin_penjualan ORDER BY idmargin_penjualan DESC LIMIT 1');
        $products = $this->activeProducts();

        return view('staff.sales', ['sales' => $this->saleRows()] + compact('policy', 'products'));
    }

    public function saveMargin(Request $request): RedirectResponse
    {
        $data = $request->validate($this->marginRules());

        return $this->write($request, function () use ($request, $data) {
            // Baris terbaru berlaku untuk transaksi baru. Nota lama menyimpan tarifnya sendiri.
            DB::insert('INSERT INTO vw_data_margin_penjualan (iduser, persen, status) VALUES (?, ?, ?)', [
                $this->staffId($request), $data['margin_persen'], (int) ($data['margin_aktif'] ?? 0),
            ]);

            return redirect()->route('staff.sales')->with('success', 'Margin bawaan diperbarui untuk transaksi baru.');
        });
    }

    public function storeSale(Request $request): RedirectResponse
    {
        $cashier = session('staff.idrole') === 4;
        $rules = $this->itemRules();
        $rules['items.*'] = ['required', 'array:idbarang,jumlah'];
        $data = $request->validate($rules + ($cashier ? [
            'margin_aktif' => 'missing', 'margin_persen' => 'missing',
            'harga' => 'missing', 'total' => 'missing',
        ] : $this->marginRules()));

        return $this->write($request, function () use ($request, $data, $cashier) {
            $items = array_map(static fn (array $item): array => [
                'idbarang' => (int) $item['idbarang'], 'jumlah' => (int) $item['jumlah'],
            ], array_values($data['items']));

            // NULL meminta prosedur mengambil kebijakan toko saat nota dibuat.
            $id = $this->trade->manual(
                $this->staffId($request), $items,
                $cashier ? null : (bool) ($data['margin_aktif'] ?? false),
                $cashier ? null : (string) $data['margin_persen'],
            );

            return redirect()->route('staff.sales.show', $id)->with('success', 'Nota penjualan dan stok keluar sudah disimpan.');
        });
    }

    private function marginRules(): array
    {
        return [
            'margin_aktif' => ['sometimes', 'boolean'],
            'margin_persen' => ['required', 'numeric', 'decimal:0,2', 'min:0', 'max:100'],
        ];
    }

    public function showSale(int $id): Response
    {
        $cashierId = $this->cashierId();
        $sale = DB::selectOne(
            'SELECT * FROM vw_nota_penjualan WHERE idpenjualan = ?
             AND (? IS NULL OR (iduser = ? AND idpesanan IS NULL))',
            [$id, $cashierId, $cashierId],
        );
        abort_if($sale === null, 404);
        $items = DB::select(
            'SELECT * FROM vw_baris_nota WHERE idpenjualan = ? ORDER BY iddetail_penjualan', [$id],
        );

        // Hanya pembeli membuka akses pesanan web melalui tautan struk pribadinya.
        $access = $sale->idpesanan === null ? app(DigitalStock::class)->forSale($id) : [];

        return response()->view('staff.note', compact('sale', 'items', 'access'))
            ->header('Cache-Control', 'private, no-store');
    }

    public function returns(): View
    {
        $returns = DB::select('SELECT * FROM vw_retur ORDER BY idretur DESC LIMIT 100');
        $eligible = DB::select(
            'SELECT * FROM vw_kandidat_retur WHERE sisa > 0 AND stok > 0 ORDER BY idpenerimaan DESC, nama',
        );

        return view('staff.returns', compact('returns', 'eligible'));
    }

    public function storeReturn(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'idpenerimaan' => ['required', 'integer', 'min:1'],
            'items' => ['required', 'array', 'min:1', 'max:30'],
            'items.*' => ['required', 'array'],
            'items.*.iddetail_penerimaan' => ['required', 'integer', 'min:1', 'distinct'],
            'items.*.jumlah' => ['required', 'integer', 'min:1', 'max:2147483647'],
            'items.*.alasan' => ['required', 'string', 'max:200'],
        ]);

        return $this->write($request, function () use ($request, $data) {
            DB::selectOne('CALL sp_simpan_retur(?, ?, ?)', [
                $this->staffId($request), $data['idpenerimaan'], $this->itemJson($data['items']),
            ]);

            return redirect()->route('staff.returns')->with('success', 'Retur pemasok tercatat dan stok keluar sudah disimpan.');
        });
    }

    public function stock(Request $request): View
    {
        $productId = max(0, $request->integer('idbarang'));
        $products = DB::select('SELECT idbarang, nama FROM vw_data_barang WHERE idtoko = 1 ORDER BY nama');
        $movements = DB::select(
            'SELECT * FROM vw_kartu_stok WHERE (? = 0 OR idbarang = ?) ORDER BY idkartu_stok DESC LIMIT 200',
            [$productId, $productId],
        );

        return view('staff.stock', compact('productId', 'products', 'movements'));
    }

    private function productRules(): array
    {
        return [
            'nama' => ['required', 'string', 'max:45'],
            'jenis' => ['required', Rule::in(array_keys(self::CATEGORIES))],
            'deskripsi' => ['required', 'string', 'max:500'],
            'pengiriman' => ['required', Rule::in(array_keys(self::DELIVERY))],
            'idsatuan' => ['required', 'integer', 'min:1', 'max:2147483647'],
            'harga' => ['required', 'integer', 'min:0', 'max:2147483647'],
            'status' => ['required', Rule::in([0, 1])],
        ];
    }

    private function productRevision(object $product): string
    {
        $values = array_intersect_key((array) $product, $this->productRules());
        ksort($values);

        return hash('sha256', json_encode($values, JSON_THROW_ON_ERROR));
    }

    private function itemRules(bool $withPrice = false): array
    {
        $rules = [
            'items' => ['required', 'array', 'min:1', 'max:30'],
            'items.*' => ['required', 'array'],
            'items.*.idbarang' => ['required', 'integer', 'min:1', 'max:2147483647', 'distinct'],
            'items.*.jumlah' => ['required', 'integer', 'min:1', 'max:2147483647'],
        ];
        if ($withPrice) {
            $rules['items.*.harga_satuan'] = ['required', 'integer', 'min:0', 'max:2147483647'];
        }

        return $rules;
    }

    private function itemJson(array $items): string
    {
        // Input HTML biasanya string. Kita ubah bilangan sebelum dikirim supaya validasi JSON di MySQL konsisten.
        $lines = [];
        foreach ($items as $row) {
            $line = (array) $row;
            foreach (['idbarang', 'iddetail_penerimaan', 'jumlah', 'harga_satuan'] as $field) {
                if (array_key_exists($field, $line)) {
                    $line[$field] = (int) $line[$field];
                }
            }
            $lines[] = $line;
        }

        return json_encode($lines, JSON_THROW_ON_ERROR);
    }

    private function staffId(Request $request): int
    {
        return (int) $request->session()->get('staff.iduser');
    }

    private function activeProducts(): array
    {
        return DB::select("SELECT * FROM vw_etalase WHERE idtoko = 1 AND pengiriman <> 'konsultasi' ORDER BY nama");
    }

    private function cashierId(): ?int
    {
        return session('staff.idrole') === 4 ? (int) session('staff.iduser') : null;
    }

    private function saleRows(): array
    {
        $cashierId = $this->cashierId();

        return DB::select(
            'SELECT * FROM vw_nota_penjualan WHERE (? IS NULL OR (iduser = ? AND idpesanan IS NULL))
             ORDER BY idpenjualan DESC LIMIT 100',
            [$cashierId, $cashierId],
        );
    }

    private function write(Request $request, callable $operation): RedirectResponse
    {
        try {
            return $operation();
        } catch (QueryException $error) {
            // Pesan dari SIGNAL memang untuk pengelola. Detail error internal cukup dicatat di log.
            if (($error->errorInfo[0] ?? '') === '45000') {
                $message = $error->errorInfo[2] ?? 'Transaksi ditolak oleh database.';
            } elseif (($error->errorInfo[0] ?? '') === '23000') {
                $message = match ((int) ($error->errorInfo[1] ?? 0)) {
                    1451 => 'Barang masih punya riwayat. Gunakan status nonaktif.',
                    1452 => 'Data yang dirujuk belum ada atau sudah berubah.',
                    1062 => 'Data yang sama sudah ada.',
                    default => 'Data bertentangan dengan aturan relasi.',
                };
            } else {
                report($error);
                $message = 'Data belum tersimpan. Coba lagi setelah memeriksa koneksi database.';
            }

            return back()->withErrors(['transaksi' => $message])->withInput($request->except('_token'));
        }
    }
}
