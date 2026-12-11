<?php

namespace App\Services;

use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class TradeService
{
    public function __construct(private DigitalStock $stock) {}

    public function manual(int $staffId, array $items, bool $enabled, string $rate): int
    {
        return DB::transaction(fn () => $this->record($staffId, $items, $enabled, $rate), 3);
    }

    private function record(int $staffId, array $items, bool $enabled, string $rate): int
    {
        // Prosedur internal tidak melakukan COMMIT sendiri. Kalau kode akses habis,
        // nota, kartu stok, dan alokasi seluruh akses ikut dibatalkan.
        $lines = array_map(fn ($item) => [
            'idbarang' => (int) $item['idbarang'], 'jumlah' => (int) $item['jumlah'],
        ], array_values($items));
        DB::statement('CALL sp_catat_penjualan(?, ?, ?, ?, @nota_baru)', [
            $staffId, json_encode($lines, JSON_THROW_ON_ERROR), (int) $enabled, $rate,
        ]);
        $sale = (int) DB::selectOne('SELECT @nota_baru AS id')->id;
        $this->stock->allocate($sale);

        return $sale;
    }

    public function basket(array $cart, bool $strict = true): array
    {
        if (! $cart) {
            return [];
        }
        ksort($cart);
        $ids = array_keys($cart);
        $products = DB::select('SELECT * FROM vw_etalase WHERE idbarang IN ('.
            implode(',', array_fill(0, count($ids), '?')).') ORDER BY idbarang', $ids);
        if (count($products) !== count($cart) && $strict) {
            $this->reject('Ada produk yang sudah tidak tersedia. Periksa kembali keranjang.');
        }
        foreach ($products as $p) {
            $p->jumlah = $cart[$p->idbarang];
            if ($p->pengiriman === 'konsultasi' || ($strict && $p->stok < $p->jumlah)) {
                $this->reject("Periksa kembali ketersediaan {$p->nama}.");
            }
            $p->subtotal = (int) $p->harga_jual * $p->jumlah;
        }

        return $products;
    }

    public function quote(array $products): string
    {
        $lines = array_map(fn ($p) => [
            $p->idbarang, $p->idtoko, $p->nama, $p->pengiriman, $p->jumlah, $p->harga_dasar,
            $p->harga_jual, $p->margin_aktif, $p->margin_persen,
        ], $products);

        return hash_hmac('sha256', json_encode($lines, JSON_THROW_ON_ERROR), config('app.key'));
    }

    public function create(array $cart, string $quote, string $email, ?int $buyer): string
    {
        return DB::transaction(function () use ($cart, $quote, $email, $buyer) {
            $items = $this->basket($cart);
            if (! $items || ! hash_equals($this->quote($items), $quote)) {
                $this->reject('Harga atau isi pesanan berubah. Muat ulang checkout dan periksa total baru.');
            }
            $total = array_sum(array_column($items, 'subtotal'));
            $base = array_sum(array_map(fn ($item) => $item->harga_dasar * $item->jumlah, $items));
            if ($total > 2147483647) {
                $this->reject('Nilai pesanan melebihi batas satu nota.');
            }
            $token = bin2hex(random_bytes(32));
            DB::insert('INSERT INTO pesanan (kode,token,idpembeli,email,margin_aktif,margin_persen,total_dasar,total)
                VALUES (?,?,?,?,?,?,?,?)', [
                'RSN-'.strtoupper(bin2hex(random_bytes(6))), $token, $buyer, $email,
                $items[0]->margin_aktif, $items[0]->margin_persen, $base, $total,
            ]);
            $id = DB::getPdo()->lastInsertId();
            foreach ($items as $item) {
                DB::insert('INSERT INTO item_pesanan
                    (idpesanan,idbarang,idtoko,nama_produk,nama_toko,harga_dasar,harga_satuan,jumlah)
                    VALUES (?,?,?,?,?,?,?,?)', [
                    $id, $item->idbarang, $item->idtoko, $item->nama, $item->nama_toko,
                    $item->harga_dasar, $item->harga_jual, $item->jumlah,
                ]);
            }

            return $token;
        });
    }

    public function reprice(int $orderId, int $version, int $staffId, bool $enabled, string $rate): void
    {
        DB::transaction(function () use ($orderId, $version, $staffId, $enabled, $rate) {
            $order = DB::selectOne('SELECT * FROM pesanan WHERE idpesanan = ? FOR UPDATE', [$orderId]);
            abort_unless($order, 404);
            if ($order->status !== 'menunggu' || (int) $order->versi !== $version) {
                $this->reject('Pesanan sudah dibayar atau telah diperbarui. Muat ulang daftar.');
            }
            $limits = DB::selectOne('SELECT SUM(fn_harga_jual(harga_dasar, ?, ?) * jumlah) AS total
                FROM item_pesanan WHERE idpesanan = ?', [(int) $enabled, $rate, $orderId]);
            if ($limits->total > 2147483647) {
                $this->reject('Total baru melebihi batas satu nota.');
            }
            DB::update('UPDATE item_pesanan SET harga_satuan = fn_harga_jual(harga_dasar, ?, ?)
                WHERE idpesanan = ?', [(int) $enabled, $rate, $orderId]);
            DB::update('UPDATE pesanan SET margin_aktif=?,margin_persen=?,diubah_oleh=?,total=?,versi=versi+1
                WHERE idpesanan=?', [(int) $enabled, $rate, $staffId, $limits->total, $orderId]);
        }, 3);
    }

    public function pay(string $token, int $version, ?int $buyer): void
    {
        try {
            DB::transaction(function () use ($token, $version, $buyer) {
                $order = DB::selectOne('SELECT * FROM pesanan WHERE token=? FOR UPDATE', [$token]);
                $this->authorize($order, $buyer);
                if ($order->status === 'lunas') {
                    return;
                }
                if ((int) $order->versi !== $version) {
                    $this->reject('Total pesanan telah berubah. Periksa kembali sebelum membayar.');
                }
                $items = DB::select('SELECT * FROM item_pesanan WHERE idpesanan=? ORDER BY idbarang', [$order->idpesanan]);
                $staff = DB::selectOne('SELECT u.iduser FROM user u JOIN toko t ON t.iduser=u.iduser
                    WHERE u.idrole=1 AND t.idtoko=1');
                if (! $staff) {
                    $this->reject('Pengelola toko belum tersedia. Pembayaran belum diproses.');
                }
                $sale = $this->record((int) $staff->iduser, array_map(fn ($p) => (array) $p, $items),
                    (bool) $order->margin_aktif, $order->margin_persen);
                // Harga dasar dan rincian produk dapat berubah sejak checkout.
                // Bandingkan tiap baris supaya dua selisih tidak saling menutupi.
                $different = DB::selectOne('SELECT COUNT(*) AS n FROM detail_penjualan d
                    JOIN item_pesanan i ON i.idbarang=d.idbarang AND i.idpesanan=?
                    WHERE d.penjualan_idpenjualan=? AND (d.harga_dasar<>i.harga_dasar OR d.harga_satuan<>i.harga_satuan
                    OR d.idtoko<>i.idtoko OR d.jumlah<>i.jumlah OR d.nama_produk<>i.nama_produk)', [$order->idpesanan, $sale]);
                if ($different->n || (int) DB::selectOne('SELECT total_nilai FROM penjualan WHERE idpenjualan=?', [$sale])->total_nilai !== (int) $order->total) {
                    $this->reject('Produk berubah sejak checkout. Buat ulang pesanan untuk menyetujui rincian baru.');
                }
                DB::update("UPDATE pesanan SET status='lunas', idpenjualan=?, dibayar_pada=NOW() WHERE idpesanan=?",
                    [$sale, $order->idpesanan]);
            }, 3);
        } catch (QueryException $e) {
            if (($e->errorInfo[0] ?? '') !== '45000') {
                throw $e;
            }
            $this->reject($e->errorInfo[2]);
        }
    }

    public function authorize(?object $order, ?int $buyer): void
    {
        abort_unless($order && ($order->idpembeli === null || (int) $order->idpembeli === $buyer), 404);
    }

    private function reject(string $message): never
    {
        throw ValidationException::withMessages(['pesanan' => $message]);
    }
}
