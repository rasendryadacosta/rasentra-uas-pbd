<?php

namespace App\Services;

use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class TradeService
{
    // Satu pemanggilan per dokumen. Prosedur ini tidak menjalankan COMMIT sendiri.
    // Bila validasi SQL gagal, Laravel membatalkan header, detail, mutasi dan alokasi.
    private function transaction(callable $work): mixed
    {
        try {
            return DB::transaction($work, 3);
        } catch (QueryException $e) {
            $state = $e->errorInfo[0] ?? '';
            if ($state === '45004') {
                abort(404);
            }
            if (! in_array($state, ['45000', '45001'], true)) {
                throw $e;
            }
            throw ValidationException::withMessages([
                $state === '45001' ? 'stok' : 'pesanan' => $e->errorInfo[2],
            ]);
        }
    }

    public function manual(int $staffId, array $items, ?bool $enabled, ?string $rate): int
    {
        $lines = array_map(static fn ($item) => [
            'idbarang' => (int) $item['idbarang'], 'jumlah' => (int) $item['jumlah'],
        ], array_values($items));

        // NULL menggunakan tarif bawaan, sedangkan 0 mematikan margin untuk nota ini.
        return $this->transaction(static fn () => (int) DB::selectOne(
            'CALL sp_nota_manual(?, ?, ?, ?)',
            [$staffId, json_encode($lines, JSON_THROW_ON_ERROR), $enabled === null ? null : (int) $enabled, $rate],
        )->idpenjualan);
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
        return $this->transaction(function () use ($cart, $quote, $email, $buyer) {
            $items = $this->basket($cart);
            if (! $items || ! hash_equals($this->quote($items), $quote)) {
                $this->reject('Harga atau isi pesanan berubah. Muat ulang checkout dan periksa total baru.');
            }
            $lines = array_map(static fn ($p) => [
                'idbarang' => $p->idbarang, 'jumlah' => $p->jumlah, 'dasar' => $p->harga_dasar,
                'harga' => $p->harga_jual, 'nama' => $p->nama, 'cara' => $p->pengiriman,
            ], $items);
            $token = bin2hex(random_bytes(32));
            DB::statement('CALL sp_buat_pesanan_web(?, ?, ?, ?, ?, ?, ?)', [
                'RSN-'.strtoupper(bin2hex(random_bytes(6))), $token, $buyer, $email,
                json_encode($lines, JSON_THROW_ON_ERROR), $items[0]->margin_aktif, $items[0]->margin_persen,
            ]);

            return $token;
        });
    }

    public function reprice(int $orderId, int $version, int $staffId, bool $enabled, string $rate): void
    {
        $this->transaction(static fn () => DB::statement(
            'CALL sp_ubah_margin_pesanan(?, ?, ?, ?, ?)', [$orderId, $version, $staffId, (int) $enabled, $rate],
        ));
    }

    public function pay(string $token, int $version, ?int $buyer): void
    {
        $this->transaction(static fn () => DB::statement(
            'CALL sp_bayar_pesanan(?, ?, ?)', [$token, $version, $buyer],
        ));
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
