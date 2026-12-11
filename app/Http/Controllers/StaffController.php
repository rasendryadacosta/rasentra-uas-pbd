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
        $summary = (array) DB::selectOne(
            'SELECT COUNT(*) AS produk, COALESCE(SUM(stok), 0) AS stok,
             (SELECT COUNT(*) FROM penjualan) AS penjualan,
             (SELECT COALESCE(SUM(nilai_margin), 0) FROM penjualan) AS margin
             FROM vw_katalog_barang',
        );
        $recent = $this->saleRows();

        return view('staff.dashboard', compact('summary', 'recent'));
    }

    public function products(): View
    {
        // Barang nonaktif masih terlihat di panel. Saldo kita ambil dari catatan stok terakhir.
        $products = DB::select(
            'SELECT b.*, t.nama AS nama_toko, s.nama_satuan, COALESCE((SELECT k.stock FROM kartu_stok k
             WHERE k.idbarang = b.idbarang ORDER BY k.idkartu_stok DESC LIMIT 1), 0) AS stok
             FROM barang b JOIN toko t ON t.idtoko = b.idtoko JOIN satuan s ON s.idsatuan = b.idsatuan ORDER BY b.idbarang DESC',
        );
        $units = DB::select('SELECT idsatuan, nama_satuan FROM satuan WHERE status = 1 ORDER BY nama_satuan');

        $shops = DB::select('SELECT idtoko, nama FROM toko ORDER BY nama');

        return view('staff.products', [
            'categories' => self::CATEGORIES, 'delivery' => self::DELIVERY,
        ] + compact('products', 'units', 'shops'));
    }

    public function storeProduct(Request $request): RedirectResponse
    {
        $data = $this->productData($request);

        return $this->write($request, function () use ($data) {
            DB::insert('INSERT INTO barang (nama, jenis, idsatuan, harga, status, idtoko, pengiriman, deskripsi) VALUES (?, ?, ?, ?, ?, ?, ?, ?)', $data);

            return redirect()->route('staff.products')->with('success', 'Barang baru sudah ditambahkan.');
        });
    }

    public function updateProduct(Request $request, int $id): RedirectResponse
    {
        $data = $this->productData($request);

        return $this->write($request, function () use ($data, $id) {
            DB::transaction(function () use ($data, $id) {
                $original = DB::selectOne('SELECT idtoko, pengiriman FROM barang WHERE idbarang = ? FOR UPDATE', [$id]);
                abort_if(! $original, 404);

                // Akses digital dan pesanan harus tetap menjadi milik toko yang sama.
                if ((int) $original->idtoko !== (int) $data[5] || $original->pengiriman !== $data[6]) {
                    if (DB::selectOne('SELECT 1 FROM stok_digital WHERE idbarang = ? LIMIT 1 FOR UPDATE', [$id])
                        || DB::selectOne('SELECT 1 FROM item_pesanan WHERE idbarang = ? LIMIT 1 FOR UPDATE', [$id])) {
                        throw ValidationException::withMessages([
                            'idtoko' => 'Toko dan cara pengiriman terkunci karena produk sudah punya stok digital atau pesanan. Buat produk baru untuk mengubah keduanya.',
                        ]);
                    }
                }
                DB::update('UPDATE barang SET nama = ?, jenis = ?, idsatuan = ?, harga = ?, status = ?,
                            idtoko = ?, pengiriman = ?, deskripsi = ? WHERE idbarang = ?', [...$data, $id]);
            });

            return redirect()->route('staff.products')->with('success', 'Perubahan barang sudah disimpan.');
        });
    }

    public function destroyProduct(Request $request, int $id): RedirectResponse
    {
        return $this->write($request, function () use ($id) {
            // Pas barang sudah dipakai, foreign key menahan DELETE supaya catatan transaksinya tetap ada.
            abort_if(DB::delete('DELETE FROM barang WHERE idbarang = ?', [$id]) === 0, 404);

            return redirect()->route('staff.products')->with('success', 'Barang sudah dihapus.');
        });
    }

    public function procurement(): View
    {
        $orders = DB::select(
            'SELECT p.idpengadaan, p.timestamp AS waktu, p.status, p.total_nilai, v.nama_vendor
             FROM pengadaan p JOIN vendor v ON v.idvendor = p.vendor_idvendor
             ORDER BY p.idpengadaan DESC LIMIT 100',
        );
        $vendors = DB::select("SELECT idvendor, nama_vendor FROM vendor WHERE status = 'A' ORDER BY nama_vendor");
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
        $order = DB::selectOne(
            'SELECT p.idpengadaan, p.timestamp AS waktu, p.status, p.subtotal_nilai, p.ppn, p.total_nilai, v.nama_vendor
             FROM pengadaan p JOIN vendor v ON v.idvendor = p.vendor_idvendor WHERE p.idpengadaan = ?',
            [$id],
        );
        abort_if($order === null, 404);
        $items = DB::select(
            'SELECT b.nama, toko.nama AS nama_toko, d.jumlah, d.harga_satuan, d.sub_total AS subtotal
             FROM detail_pengadaan d JOIN barang b ON b.idbarang = d.idbarang
             JOIN toko ON toko.idtoko = b.idtoko WHERE d.idpengadaan = ? ORDER BY d.iddetail_pengadaan',
            [$id],
        );

        return view('staff.order', compact('order', 'items'));
    }

    public function receipts(): View
    {
        $receipts = DB::select(
            'SELECT r.idpenerimaan, r.idpengadaan, r.created_at AS waktu, r.status, v.nama_vendor
             FROM penerimaan r JOIN pengadaan p ON p.idpengadaan = r.idpengadaan
             JOIN vendor v ON v.idvendor = p.vendor_idvendor ORDER BY r.idpenerimaan DESC LIMIT 100',
        );
        $orders = DB::select(
            "SELECT p.idpengadaan, p.status, v.nama_vendor FROM pengadaan p
             JOIN vendor v ON v.idvendor = p.vendor_idvendor
             WHERE p.status = 'P' AND NOT EXISTS (SELECT 1 FROM penerimaan r WHERE r.idpengadaan = p.idpengadaan)
             ORDER BY p.idpengadaan DESC",
        );

        return view('staff.receipts', compact('receipts', 'orders'));
    }

    public function storeReceipt(Request $request): RedirectResponse
    {
        $data = $request->validate(['idpengadaan' => ['required', 'integer', 'min:1']]);

        // Versi UAS menerima pesanan penuh. Kita salin daftar pesanan, lalu prosedur memeriksa ulang jumlahnya.
        $items = DB::select(
            'SELECT idbarang, jumlah, harga_satuan FROM detail_pengadaan WHERE idpengadaan = ? ORDER BY idbarang',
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
        $receipt = DB::selectOne(
            'SELECT r.idpenerimaan, r.idpengadaan, r.created_at AS waktu, r.status, v.nama_vendor
             FROM penerimaan r JOIN pengadaan p ON p.idpengadaan = r.idpengadaan
             JOIN vendor v ON v.idvendor = p.vendor_idvendor WHERE r.idpenerimaan = ?',
            [$id],
        );
        abort_if($receipt === null, 404);
        $items = DB::select(
            'SELECT d.iddetail_penerimaan, b.nama, toko.nama AS nama_toko, d.jumlah_terima AS jumlah, d.harga_satuan_terima AS harga_satuan,
             d.sub_total_terima AS subtotal FROM detail_penerimaan d JOIN barang b ON b.idbarang = d.barang_idbarang
             JOIN toko ON toko.idtoko = b.idtoko WHERE d.idpenerimaan = ? ORDER BY d.iddetail_penerimaan',
            [$id],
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
        $policy = DB::selectOne('SELECT persen, status FROM margin_penjualan ORDER BY idmargin_penjualan DESC LIMIT 1');
        $products = $this->activeProducts();

        return view('staff.sales', ['sales' => $this->saleRows()] + compact('policy', 'products'));
    }

    public function saveMargin(Request $request): RedirectResponse
    {
        $data = $request->validate($this->marginRules());

        return $this->write($request, function () use ($request, $data) {
            // Baris terbaru berlaku untuk transaksi baru. Nota lama menyimpan tarifnya sendiri.
            DB::insert('INSERT INTO margin_penjualan (iduser, persen, status) VALUES (?, ?, ?)', [
                $this->staffId($request), $data['margin_persen'], (int) ($data['margin_aktif'] ?? 0),
            ]);

            return redirect()->route('staff.sales')->with('success', 'Margin bawaan diperbarui untuk transaksi baru.');
        });
    }

    public function storeSale(Request $request): RedirectResponse
    {
        $data = $request->validate([...$this->itemRules(), ...$this->marginRules()]);

        return $this->write($request, function () use ($request, $data) {
            $items = array_map(static fn (array $item): array => [
                'idbarang' => (int) $item['idbarang'], 'jumlah' => (int) $item['jumlah'],
            ], array_values($data['items']));

            $id = $this->trade->manual(
                $this->staffId($request), $items, (bool) ($data['margin_aktif'] ?? false), (string) $data['margin_persen'],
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
        $sale = DB::selectOne(
            'SELECT p.idpenjualan, p.created_at AS waktu, p.subtotal_nilai, p.ppn, p.total_nilai, p.margin_aktif,
                    p.margin_persen, p.nilai_margin, p.total_dasar, u.username
             FROM penjualan p JOIN `user` u ON u.iduser = p.iduser WHERE p.idpenjualan = ?',
            [$id],
        );
        abort_if($sale === null, 404);
        $items = DB::select(
            'SELECT d.idbarang, d.nama_produk AS nama, d.nama_toko, d.jumlah, d.harga_dasar, d.harga_satuan, d.subtotal
             FROM detail_penjualan d
             WHERE d.penjualan_idpenjualan = ? ORDER BY d.iddetail_penjualan',
            [$id],
        );

        // Petugas hanya menyerahkan akses untuk nota manual. Pembeli web mengambilnya lewat struk privat.
        $web = DB::selectOne('SELECT 1 FROM pesanan WHERE idpenjualan = ? LIMIT 1', [$id]);
        $access = $web ? [] : app(DigitalStock::class)->forSale($id);

        return response()->view('staff.note', compact('sale', 'items', 'access'))
            ->header('Cache-Control', 'private, no-store');
    }

    public function returns(): View
    {
        $returns = DB::select(
            'SELECT r.idretur, r.idpenerimaan, v.nama_vendor, r.created_at AS waktu,
             (SELECT COALESCE(SUM(d.jumlah), 0) FROM detail_retur d WHERE d.idretur = r.idretur) AS jumlah
             FROM retur r JOIN penerimaan t ON t.idpenerimaan = r.idpenerimaan
             JOIN pengadaan p ON p.idpengadaan = t.idpengadaan JOIN vendor v ON v.idvendor = p.vendor_idvendor
             ORDER BY r.idretur DESC LIMIT 100',
        );
        // Sisa hak retur dihitung per baris penerimaan. Saldo stok bisa lebih kecil karena sudah dijual.
        $eligible = DB::select(
            "SELECT * FROM (
                SELECT d.iddetail_penerimaan, d.idpenerimaan, b.nama, toko.nama AS nama_toko, v.nama_vendor,
                d.jumlah_terima - COALESCE((SELECT SUM(dr.jumlah) FROM detail_retur dr
                 WHERE dr.iddetail_penerimaan = d.iddetail_penerimaan), 0) AS sisa,
                COALESCE((SELECT k.stock FROM kartu_stok k WHERE k.idbarang = b.idbarang
                 ORDER BY k.idkartu_stok DESC LIMIT 1), 0) AS stok
                FROM detail_penerimaan d JOIN barang b ON b.idbarang = d.barang_idbarang
                JOIN toko ON toko.idtoko = b.idtoko JOIN penerimaan t ON t.idpenerimaan = d.idpenerimaan
                JOIN pengadaan p ON p.idpengadaan = t.idpengadaan JOIN vendor v ON v.idvendor = p.vendor_idvendor
                WHERE t.status = 'S'
             ) kandidat WHERE sisa > 0 AND stok > 0 ORDER BY idpenerimaan DESC, nama",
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
        $products = DB::select('SELECT b.idbarang, b.nama, t.nama AS nama_toko FROM barang b JOIN toko t ON t.idtoko = b.idtoko ORDER BY b.nama, t.nama');
        $movements = DB::select(
            'SELECT k.*, b.nama, t.nama AS nama_toko FROM kartu_stok k JOIN barang b ON b.idbarang = k.idbarang
             JOIN toko t ON t.idtoko = b.idtoko
             WHERE (? = 0 OR k.idbarang = ?) ORDER BY k.idkartu_stok DESC LIMIT 200',
            [$productId, $productId],
        );

        return view('staff.stock', compact('productId', 'products', 'movements'));
    }

    private function productData(Request $request): array
    {
        $data = $request->validate([
            'nama' => ['required', 'string', 'max:45'],
            'jenis' => ['required', Rule::in(array_keys(self::CATEGORIES))],
            'idtoko' => ['required', 'integer', 'min:1', 'max:2147483647'],
            'deskripsi' => ['required', 'string', 'max:500'],
            'pengiriman' => ['required', Rule::in(array_keys(self::DELIVERY))],
            'idsatuan' => ['required', 'integer', 'min:1', 'max:2147483647'],
            'harga' => ['required', 'integer', 'min:0', 'max:2147483647'],
            'status' => ['required', Rule::in([0, 1])],
        ]);

        return [$data['nama'], $data['jenis'], $data['idsatuan'], $data['harga'], $data['status'],
            $data['idtoko'], $data['pengiriman'], $data['deskripsi']];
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
        return DB::select("SELECT * FROM vw_etalase WHERE pengiriman <> 'konsultasi' ORDER BY nama, nama_toko");
    }

    private function saleRows(): array
    {
        return DB::select(
            'SELECT p.idpenjualan, p.created_at AS waktu, p.total_nilai, p.margin_aktif,
                    p.margin_persen, p.nilai_margin, p.total_dasar, u.username
             FROM penjualan p JOIN `user` u ON u.iduser = p.iduser ORDER BY p.idpenjualan DESC LIMIT 100',
        );
    }

    private function write(Request $request, callable $operation): RedirectResponse
    {
        try {
            return $operation();
        } catch (QueryException $error) {
            // Pesan dari SIGNAL memang untuk petugas. Detail error internal cukup dicatat di log.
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
