<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class MarketplaceHttpTest extends TestCase
{
    public function test_penjual_hanya_bisa_mengelola_toko_sendiri(): void
    {
        $this->withSession(['seller' => ['iduser' => 2, 'idtoko' => 1]]);
        $this->get('/penjual')->assertOk()->assertSee('Studio Digital')->assertDontSee('Ruang Kreatif');
        $this->get('/petugas/pesanan')->assertRedirect(route('login'));
        $this->patch('/penjual/produk/2', ['harga' => 1, 'status' => 0])->assertNotFound();
        $this->post('/penjual/akses', ['idbarang' => 2, 'akses' => 'https://aktivasi.example/tes'])->assertNotFound();
        $this->post('/petugas/margin', ['margin_aktif' => 0, 'margin_persen' => '0'])->assertRedirect(route('login'));
    }

    public function test_pembeli_tidak_bisa_mengatur_margin_atau_total_dari_checkout(): void
    {
        $this->post('/checkout', [
            'beli' => 1, 'email' => 'pengguna@example.com', 'quote' => str_repeat('a', 64),
            'margin_persen' => 0, 'margin_aktif' => 0, 'total' => 1,
        ])->assertSessionHasErrors(['margin_persen', 'margin_aktif', 'total']);
        $this->get('/riwayat')->assertRedirect(route('buyer.login'));
    }

    public function test_produk_konsultasi_hanya_membuka_draf_pesan(): void
    {
        $this->get('/produk/3')->assertOk()->assertSee('wa.me/')->assertDontSee('beli=3');
        $this->post('/keranjang/3')->assertSessionHasErrors('pesanan');
        $this->get('/pesanan/'.str_repeat('0', 64))->assertNotFound();
    }

    public function test_petugas_bisa_menambah_mengubah_dan_menghapus_produk_baru(): void
    {
        $this->withSession(['staff' => ['iduser' => 1]]);
        $data = [
            'nama' => 'Produk uji '.bin2hex(random_bytes(4)), 'jenis' => 'P',
            'idsatuan' => 1, 'harga' => 80000, 'status' => 1, 'idtoko' => 1,
            'pengiriman' => 'kode', 'deskripsi' => 'Produk sementara.',
        ];
        $this->post('/petugas/barang', $data)->assertSessionHasNoErrors()->assertRedirect(route('staff.products'));
        $id = DB::selectOne('SELECT idbarang FROM barang WHERE nama=?', [$data['nama']])->idbarang;
        $data['harga'] = 97500;
        $this->put('/petugas/barang/'.$id, $data)->assertSessionHasNoErrors();
        $this->assertSame(97500, DB::selectOne('SELECT harga FROM barang WHERE idbarang=?', [$id])->harga);
        $this->delete('/petugas/barang/'.$id)->assertSessionHasNoErrors();
        $this->assertNull(DB::selectOne('SELECT idbarang FROM barang WHERE idbarang=?', [$id]));
    }
}
