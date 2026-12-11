<?php

namespace Tests\Feature;

use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class StorefrontHttpTest extends TestCase
{
    public function test_satu_toko_rasentra_dikelola_oleh_petugas_dan_tanpa_peran_penjual(): void
    {
        $shops = DB::select('SELECT t.idtoko, t.nama, u.iduser, u.username, u.idrole
            FROM toko t JOIN user u ON t.iduser=u.iduser');
        $this->assertCount(1, $shops);
        $this->assertSame([1, 'Rasentra', 1, 'petugas', 1], array_values((array) $shops[0]));
        $this->assertSame([1, 3], array_column(DB::select('SELECT idrole FROM role ORDER BY idrole'), 'idrole'));
        $this->assertNull(DB::selectOne('SELECT iduser FROM user WHERE idrole=2 LIMIT 1'));
        $this->assertSame(1, DB::selectOne('SELECT COUNT(*) AS n FROM user WHERE idrole=1')->n);
        $this->assertNull(DB::selectOne('SELECT idbarang FROM barang WHERE idtoko<>1 OR idtoko IS NULL LIMIT 1'));
    }

    public function test_mysql_menolak_pengelola_kedua_toko_kedua_dan_peran_lama(): void
    {
        $cases = [
            ["INSERT INTO user (username,password,idrole) VALUES ('uji-owner-2','!',1)", 1062],
            ["INSERT INTO toko (idtoko,nama,iduser) VALUES (2,'Toko uji',1)", 3819],
            ["INSERT INTO user (username,password,idrole) VALUES ('uji-role-2','!',2)", 3819],
        ];
        foreach ($cases as [$query, $error]) {
            try {
                DB::insert($query);
                $this->fail('MySQL mengizinkan data di luar aturan toko tunggal.');
            } catch (QueryException $e) {
                $this->assertSame($error, $e->errorInfo[1]);
            }
        }
    }

    public function test_login_pengelola_hanya_untuk_pemilik_dan_membersihkan_sesi_penjual_lama(): void
    {
        $password = 'RasentraDemo2026!';
        foreach (['studio', 'ruang'] as $formerSeller) {
            $this->post('/login', ['username' => $formerSeller, 'password' => $password])
                ->assertSessionHasErrors('username')->assertSessionMissing('staff');
        }
        $this->withSession(['seller' => ['iduser' => 2, 'idtoko' => 1]]);
        $this->get('/login')->assertOk();
        $this->post('/login', ['username' => 'petugas', 'password' => $password])
            ->assertRedirect(route('staff.dashboard'))->assertSessionHas('staff.iduser', 1)
            ->assertSessionMissing('seller');
        $this->get('/petugas')->assertOk();
    }

    public function test_akun_pembeli_masuk_di_halaman_pembeli_dan_tidak_memiliki_akses_pengelola(): void
    {
        $username = 'uji-'.bin2hex(random_bytes(6));
        $email = $username.'@example.com';
        $password = bin2hex(random_bytes(12));
        DB::insert('INSERT INTO user (username, email, password, idrole) VALUES (?, ?, ?, 3)',
            [$username, $email, password_hash($password, PASSWORD_BCRYPT, ['cost' => 4])]);
        $buyer = (int) DB::getPdo()->lastInsertId();

        $this->post('/login', compact('username', 'password'))
            ->assertSessionHasErrors('username')->assertSessionMissing('staff');
        $this->post('/masuk', ['username' => $email, 'password' => $password])
            ->assertRedirect(route('buyer.history'))->assertSessionHas('buyer.iduser', $buyer);
        $this->get('/riwayat')->assertOk();
        $this->get('/petugas/pesanan')->assertRedirect(route('login'));
        $this->patch('/petugas/toko', ['whatsapp' => '6281234567890'])->assertRedirect(route('login'));
        $this->post('/petugas/margin', ['margin_aktif' => 0, 'margin_persen' => '0'])
            ->assertRedirect(route('login'));
    }

    public function test_rute_penjual_telah_dihapus_dan_sesi_lama_tidak_memberi_akses(): void
    {
        $this->withSession(['seller' => ['iduser' => 2, 'idtoko' => 1]]);
        $this->get('/penjual')->assertNotFound();
        $this->post('/penjual/profil')->assertNotFound();
        $this->post('/penjual/produk')->assertNotFound();
        $this->patch('/penjual/produk/2')->assertNotFound();
        $this->post('/penjual/akses')->assertNotFound();
        $this->get('/petugas')->assertRedirect(route('login'));
        $this->patch('/petugas/toko', ['whatsapp' => '6281234567890'])->assertRedirect(route('login'));

        $this->withSession(['staff' => ['iduser' => 2, 'username' => 'studio']]);
        $this->get('/petugas/barang')->assertForbidden();
    }

    public function test_katalog_tidak_memiliki_filter_toko_dan_mengabaikan_parameter_toko_lama(): void
    {
        $catalog = $this->get('/')->assertOk()->assertSee('Rasentra')
            ->assertDontSee('name="toko"', false)->assertDontSee('Filter toko')
            ->assertDontSee('Semua toko')->assertDontSee('/penjual', false);
        $products = array_column($catalog->viewData('products'), 'idbarang');
        $this->assertNotEmpty($products);
        $legacy = $this->get('/?toko=2')->assertOk();
        $this->assertSame($products, array_column($legacy->viewData('products'), 'idbarang'));
    }

    public function test_pembeli_tidak_bisa_mengatur_margin_atau_total_dari_checkout(): void
    {
        $this->post('/checkout', [
            'beli' => 1, 'email' => 'pengguna@example.com', 'quote' => str_repeat('a', 64),
            'margin_persen' => 0, 'margin_aktif' => 0, 'total' => 1,
        ])->assertSessionHasErrors(['margin_persen', 'margin_aktif', 'total']);
        $this->get('/riwayat')->assertRedirect(route('buyer.login'));
    }

    public function test_pengelola_mengubah_dan_mengosongkan_nomor_whatsapp_untuk_konsultasi(): void
    {
        $this->asOwner();
        $this->patch('/petugas/toko', ['whatsapp' => '6281234567890'])
            ->assertRedirect()->assertSessionHasNoErrors();
        $this->assertSame('6281234567890', DB::selectOne('SELECT whatsapp FROM toko WHERE idtoko=1')->whatsapp);
        $this->get('/produk/3')->assertOk()->assertSee('wa.me/6281234567890')->assertDontSee('beli=3');
        $this->patch('/petugas/toko', ['whatsapp' => 'bukan-nomor'])->assertSessionHasErrors('whatsapp');
        $this->assertSame('6281234567890', DB::selectOne('SELECT whatsapp FROM toko WHERE idtoko=1')->whatsapp);
        $this->patch('/petugas/toko', ['whatsapp' => null])->assertRedirect()->assertSessionHasNoErrors();
        $this->assertNull(DB::selectOne('SELECT whatsapp FROM toko WHERE idtoko=1')->whatsapp);
        $this->post('/keranjang/3')->assertSessionHasErrors('pesanan');
        $this->get('/pesanan/'.str_repeat('0', 64))->assertNotFound();
    }

    public function test_pengelola_menambah_mengubah_dan_menghapus_produk_tanpa_memilih_toko(): void
    {
        $this->asOwner();
        $this->get('/petugas/barang')->assertOk()->assertDontSee('name="idtoko"', false);
        $data = $this->newProduct();
        $this->post('/petugas/barang', $data)->assertSessionHasNoErrors()->assertRedirect(route('staff.products'));
        $product = DB::selectOne('SELECT idbarang, idtoko FROM barang WHERE nama=?', [$data['nama']]);
        $this->assertSame(1, $product->idtoko);
        $id = $product->idbarang;
        $data['harga'] = 97500;
        $this->put('/petugas/barang/'.$id, $data)->assertSessionHasNoErrors();
        $this->assertSame(97500, DB::selectOne('SELECT harga FROM barang WHERE idbarang=?', [$id])->harga);
        $this->delete('/petugas/barang/'.$id)->assertSessionHasNoErrors();
        $this->assertNull(DB::selectOne('SELECT idbarang FROM barang WHERE idbarang=?', [$id]));
    }

    public function test_id_toko_dari_klien_ditolak_saat_membuat_dan_memperbarui_produk(): void
    {
        $this->asOwner();
        $data = $this->newProduct();
        foreach ([1, 2, null] as $id) {
            $this->post('/petugas/barang', $data + ['idtoko' => $id])->assertSessionHasErrors('idtoko');
        }
        $this->assertNull(DB::selectOne('SELECT idbarang FROM barang WHERE nama=?', [$data['nama']]));

        $this->post('/petugas/barang', $data)->assertSessionHasNoErrors();
        $product = DB::selectOne('SELECT idbarang, harga FROM barang WHERE nama=?', [$data['nama']]);
        $data['harga'] = 5;
        $this->put('/petugas/barang/'.$product->idbarang, $data + ['idtoko' => 2])
            ->assertSessionHasErrors('idtoko');
        $row = DB::selectOne('SELECT harga, idtoko FROM barang WHERE idbarang=?', [$product->idbarang]);
        $this->assertSame([$product->harga, 1], [$row->harga, $row->idtoko]);
    }

    private function asOwner(): void
    {
        $this->withSession(['staff' => ['iduser' => 1, 'username' => 'petugas']]);
    }

    private function newProduct(): array
    {
        return [
            'nama' => 'Produk uji '.bin2hex(random_bytes(4)), 'jenis' => 'P',
            'idsatuan' => 1, 'harga' => 80000, 'status' => 1,
            'pengiriman' => 'kode', 'deskripsi' => 'Produk sementara.',
        ];
    }
}
