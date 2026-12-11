<?php

use App\Services\DigitalStock;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;

Artisan::command('rasentra:demo', function (DigitalStock $stock) {
    if (! app()->environment('local', 'testing')) {
        $this->error('Data latihan hanya untuk lingkungan lokal atau pengujian.');

        return 1;
    }
    DB::transaction(function () use ($stock) {
        $products = DB::select('SELECT * FROM vw_katalog_barang WHERE pengiriman <> ? ORDER BY idbarang', ['konsultasi']);
        if (DB::selectOne('SELECT COUNT(*) AS n FROM vw_data_stok_digital')->n || DB::selectOne('SELECT COUNT(*) AS n FROM vw_nota_penjualan')->n) {
            throw new RuntimeException('Data sudah pernah diisi. Tidak ada akses yang ditambahkan.');
        }
        if (array_sum(array_column($products, 'stok')) < 1) {
            throw new RuntimeException('Jalankan 04_demo_stok.sql terlebih dahulu.');
        }
        foreach ($products as $p) {
            for ($i = 1; $i <= $p->stok; $i++) {
                $key = 'DEMO-'.$p->idbarang.'-'.$i;
                $stock->add($p->idbarang, match ($p->pengiriman) {
                    'akun' => "ID: $key@rasentra.example | Sandi: latihan-$key",
                    'tautan' => "https://aktivasi.example/undangan/$key",
                    'kode' => "RSN-$key",
                });
            }
        }
    });
    $this->info('Akses fiktif sudah siap. Tidak ada akun atau lisensi asli.');
})->purpose('Isi akses latihan sesuai saldo awal kartu stok');
