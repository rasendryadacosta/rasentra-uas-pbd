<?php

namespace Tests\Feature;

use App\Services\DigitalStock;
use App\Services\TradeService;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;
use Tests\TestCase;

class TradeServiceTest extends TestCase
{
    private TradeService $trade;

    private DigitalStock $stock;

    private int $ai;

    private int $editing;

    protected function setUp(): void
    {
        parent::setUp();
        $this->trade = app(TradeService::class);
        $this->stock = app(DigitalStock::class);

        // Dua produk sementara menjaga uji tetap bisa diulang meski stok demo sudah terjual.
        $this->policy(true, '10.00');
        $this->ai = $this->product('A', 90000);
        $this->editing = $this->product('D', 44545);
        $this->receiveProducts();
    }

    public function test_keranjang_berbagai_produk_rasentra_dan_pembulatan_per_unit(): void
    {
        $cart = [$this->ai => 1, $this->editing => 2];
        $products = $this->trade->basket($cart);
        $this->assertSame([99000, 49000], array_column($products, 'harga_jual'));
        $this->assertSame([99000, 98000], array_column($products, 'subtotal'));
        $this->assertSame([1, 1], array_column($products, 'idtoko'));

        $token = $this->checkout($cart);
        $this->trade->pay($token, 1, null);
        $sale = $this->sale($this->order($token)->idpenjualan);
        $this->assertSame(179090, $sale->total_dasar);
        $this->assertSame(17910, $sale->nilai_margin);
        $this->assertSame(197000, $sale->total_nilai);
        $access = $this->stock->forSale($sale->idpenjualan);
        $this->assertCount(1, $access[$this->ai]);
        $this->assertCount(2, array_unique($access[$this->editing]));
    }

    public function test_checkout_keranjang_web_memuat_dua_produk_dan_beli_sekarang_tetap_terpisah(): void
    {
        $this->post('/keranjang/'.$this->ai)->assertRedirect(route('cart'));
        $this->post('/keranjang/'.$this->editing)->assertRedirect(route('cart'));
        $this->get('/keranjang')->assertOk()->assertViewHas('total', 148000);

        $direct = $this->get('/checkout?beli='.$this->editing)->assertOk()->assertViewHas('total', 49000);
        $this->post('/checkout', [
            'beli' => $this->editing, 'email' => 'langsung@example.com', 'quote' => $direct->viewData('quote'),
        ])->assertSessionHasNoErrors()->assertRedirect()
            ->assertSessionHas('cart', [$this->ai => 1, $this->editing => 1]);

        $cart = $this->get('/checkout')->assertOk()->assertViewHas('total', 148000);
        $response = $this->post('/checkout', [
            'email' => 'keranjang@example.com', 'quote' => $cart->viewData('quote'),
        ])->assertSessionHasNoErrors()->assertRedirect()->assertSessionMissing('cart');
        $token = basename($response->headers->get('Location'));
        $order = $this->order($token);
        $this->assertNull($order->idpembeli);
        $this->assertSame(148000, $order->total);
        $rows = DB::select('SELECT idbarang, idtoko, subtotal FROM item_pesanan WHERE idpesanan=? ORDER BY idbarang',
            [$order->idpesanan]);
        $this->assertSame([$this->ai, $this->editing], array_column($rows, 'idbarang'));
        $this->assertSame([1, 1], array_column($rows, 'idtoko'));
        $this->assertSame([99000, 49000], array_column($rows, 'subtotal'));
    }

    public function test_petugas_bisa_memilih_margin_desimal_atau_mematikannya_per_nota(): void
    {
        $items = [['idbarang' => $this->ai, 'jumlah' => 1]];
        $first = $this->trade->manual(1, $items, true, '12.50');
        $second = $this->trade->manual(1, $items, false, '12.50');
        $on = $this->sale($first);
        $off = $this->sale($second);

        $this->assertSame([1, '12.50', 11250, 101250],
            [$on->margin_aktif, $on->margin_persen, $on->nilai_margin, $on->total_nilai]);
        $this->assertSame([0, '12.50', 0, 90000],
            [$off->margin_aktif, $off->margin_persen, $off->nilai_margin, $off->total_nilai]);
        $product = DB::selectOne('SELECT harga_jual, stok FROM vw_etalase WHERE idbarang=?', [$this->ai]);
        $this->assertSame(99000, $product->harga_jual);
        $this->assertSame(0, $product->stok);
    }

    public function test_kebijakan_terakhir_berlaku_untuk_checkout_baru_dan_nota_lama_tetap(): void
    {
        $cart = [$this->ai => 1];
        $before = $this->checkout($cart);
        $oldQuote = $this->trade->quote($this->trade->basket($cart));

        $this->policy(false, '20.50');
        $this->invalid(fn () => $this->trade->create($cart, $oldQuote, 'test@example.com', null));
        $after = $this->checkout($cart);
        $this->assertSame(90000, $this->order($after)->total);
        $this->assertSame(0, $this->order($after)->margin_aktif);

        $this->trade->pay($before, 1, null);
        $this->assertSame(99000, $this->sale($this->order($before)->idpenjualan)->total_nilai);
        $this->policy(true, '20.50');
        $this->assertSame(108450, $this->trade->basket($cart)[0]->harga_jual);
        $this->assertSame(90000, $this->order($after)->total);
    }

    public function test_perubahan_margin_memerlukan_persetujuan_total_terbaru(): void
    {
        $token = $this->checkout([$this->ai => 1, $this->editing => 1]);
        $order = $this->order($token);
        $this->assertSame(148000, $order->total);
        $this->trade->reprice($order->idpesanan, 1, 1, false, '10.00');
        $new = $this->order($token);
        $this->assertSame([2, 134545, 0, 1], [$new->versi, $new->total, $new->margin_aktif, $new->diubah_oleh]);
        $this->invalid(fn () => $this->trade->reprice($order->idpesanan, 1, 1, true, '5.00'));
        $this->invalid(fn () => $this->trade->pay($token, 1, null));
        $this->assertSame('menunggu', $this->order($token)->status);
        $this->assertNull($this->order($token)->idpenjualan);

        $this->trade->pay($token, 2, null);
        $sale = $this->sale($this->order($token)->idpenjualan);
        $this->assertSame(134545, $sale->total_nilai);
        $this->assertSame(0, $sale->nilai_margin);
    }

    public function test_pembayaran_ulang_tidak_membuat_nota_mutasi_atau_akses_kedua(): void
    {
        $token = $this->checkout([$this->ai => 1]);
        $this->trade->pay($token, 1, null);
        $order = $this->order($token);
        $this->assertSame('lunas', $order->status);
        $first = $this->snapshot();
        $this->trade->pay($token, 1, null);
        $this->assertSame($order->idpenjualan, $this->order($token)->idpenjualan);
        $this->assertSame($first, $this->snapshot());
        $this->invalid(fn () => $this->trade->reprice($order->idpesanan, 1, 1, false, '0.00'));

        try {
            DB::update('UPDATE pesanan SET total=total+1 WHERE idpesanan=?', [$order->idpesanan]);
            $this->fail('Trigger harus menolak perubahan total pesanan lunas.');
        } catch (QueryException $e) {
            $this->assertSame('45000', $e->errorInfo[0]);
        }
        $this->assertSame(99000, $this->order($token)->total);
    }

    public function test_tamu_dapat_membayar_dan_akses_dibatasi_setelah_pesanan_dikaitkan(): void
    {
        $token = $this->checkout([$this->ai => 1]);
        $this->assertNull($this->order($token)->idpembeli);
        $this->trade->pay($token, 1, null);
        $this->trade->authorize($this->order($token), null);

        DB::insert('INSERT INTO user (username, password, idrole, email) VALUES (?, ?, 3, ?)',
            ['uji-'.bin2hex(random_bytes(8)), '!', 'uji-'.bin2hex(random_bytes(8)).'@example.com']);
        $buyer = (int) DB::getPdo()->lastInsertId();
        DB::update('UPDATE pesanan SET idpembeli=? WHERE token=?', [$buyer, $token]);
        $order = $this->order($token);
        $this->trade->authorize($order, $buyer);
        $this->assertSame($buyer, $order->idpembeli);
        foreach ([null, $buyer + 1] as $other) {
            try {
                $this->trade->pay($token, 1, $other);
                $this->fail('Akun lain atau tamu tidak boleh membuka pesanan yang sudah dikaitkan.');
            } catch (NotFoundHttpException $e) {
                $this->assertSame(404, $e->getStatusCode());
            }
        }
        $this->expectException(NotFoundHttpException::class);
        $this->trade->pay(bin2hex(random_bytes(32)), 1, null);
    }

    public function test_akses_produk_kedua_habis_membatalkan_seluruh_nota_dan_alokasi(): void
    {
        // Kartu stok masing-masing mencatat tiga unit, tetapi akses digital hanya dua.
        $this->assertSame(2, $this->trade->basket([$this->editing => 1])[0]->stok);
        $before = $this->snapshot();
        $this->invalid(fn () => $this->trade->manual(1, [
            ['idbarang' => $this->ai, 'jumlah' => 1],
            ['idbarang' => $this->editing, 'jumlah' => 3],
        ], true, '10.00'), 'stok');
        $this->assertSame($before, $this->snapshot());
    }

    public function test_perubahan_dua_harga_yang_saling_menutupi_tetap_ditolak(): void
    {
        $this->policy(false, '10.00');
        $token = $this->checkout([$this->ai => 1, $this->editing => 1]);
        DB::update('UPDATE barang SET harga=harga+500 WHERE idbarang=?', [$this->ai]);
        DB::update('UPDATE barang SET harga=harga-500 WHERE idbarang=?', [$this->editing]);
        $before = $this->snapshot();
        $this->invalid(fn () => $this->trade->pay($token, 1, null));
        $this->assertSame('menunggu', $this->order($token)->status);
        $this->assertSame($before, $this->snapshot());
    }

    private function policy(bool $enabled, string $rate): void
    {
        DB::insert('INSERT INTO margin_penjualan (persen, status, iduser) VALUES (?, ?, 1)',
            [$rate, (int) $enabled]);
    }

    private function product(string $category, int $price): int
    {
        $name = 'Uji-'.bin2hex(random_bytes(8));
        DB::insert('INSERT INTO barang (nama, jenis, idsatuan, harga, idtoko) VALUES (?, ?, 1, ?, 1)',
            [$name, $category, $price]);
        $id = (int) DB::getPdo()->lastInsertId();
        foreach ([1, 2] as $unit) {
            $this->stock->add($id, $name.'-'.$unit);
        }

        return $id;
    }

    private function receiveProducts(): void
    {
        // Pengesahan memicu trigger stok masuk tanpa COMMIT mandiri.
        DB::insert("INSERT INTO pengadaan (user_iduser, status, vendor_idvendor, subtotal_nilai, total_nilai)
            VALUES (1, 'P', 1, 403635, 403635)");
        $purchase = (int) DB::getPdo()->lastInsertId();
        DB::insert('INSERT INTO penerimaan (idpengadaan, iduser) VALUES (?, 1)', [$purchase]);
        $receipt = (int) DB::getPdo()->lastInsertId();
        foreach ([$this->ai => 90000, $this->editing => 44545] as $product => $price) {
            DB::insert('INSERT INTO detail_pengadaan (idpengadaan, idbarang, jumlah, harga_satuan, sub_total)
                VALUES (?, ?, 3, ?, ?)', [$purchase, $product, $price, $price * 3]);
            DB::insert('INSERT INTO detail_penerimaan
                (idpenerimaan, barang_idbarang, jumlah_terima, harga_satuan_terima, sub_total_terima)
                VALUES (?, ?, 3, ?, ?)', [$receipt, $product, $price, $price * 3]);
        }
        DB::update("UPDATE penerimaan SET status='S' WHERE idpenerimaan=?", [$receipt]);
    }

    private function checkout(array $cart): string
    {
        $quote = $this->trade->quote($this->trade->basket($cart));

        return $this->trade->create($cart, $quote, 'tamu@example.com', null);
    }

    private function order(string $token): object
    {
        return DB::selectOne('SELECT * FROM pesanan WHERE token=?', [$token]);
    }

    private function sale(int $id): object
    {
        return DB::selectOne('SELECT * FROM penjualan WHERE idpenjualan=?', [$id]);
    }

    private function snapshot(): array
    {
        return (array) DB::selectOne('SELECT
            (SELECT COUNT(*) FROM penjualan) AS nota,
            (SELECT COUNT(*) FROM detail_penjualan) AS detail,
            (SELECT COUNT(*) FROM kartu_stok) AS mutasi,
            (SELECT COUNT(*) FROM stok_digital WHERE iddetail_penjualan IS NOT NULL) AS alokasi');
    }

    private function invalid(callable $action, string $field = 'pesanan'): void
    {
        try {
            $action();
            $this->fail('Operasi seharusnya ditolak.');
        } catch (ValidationException $e) {
            $this->assertArrayHasKey($field, $e->errors());
        }
    }
}
