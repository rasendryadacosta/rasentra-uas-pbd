<?php

namespace App\Services;

use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class DigitalStock
{
    public function add(int $productId, string $value): void
    {
        $value = trim($value);
        DB::insert('INSERT INTO stok_digital (idbarang, isi, sidik) VALUES (?, ?, ?)', [
            $productId, Crypt::encryptString($value), hash_hmac('sha256', $value, config('app.key')),
        ]);
    }

    // Dipanggil di dalam transaksi yang sama dengan penyimpanan nota.
    public function allocate(int $sale): void
    {
        $lines = DB::select('SELECT iddetail_penjualan, idbarang, jumlah, nama_produk
            FROM detail_penjualan WHERE penjualan_idpenjualan = ? ORDER BY idbarang', [$sale]);
        foreach ($lines as $line) {
            $units = DB::select('SELECT idakses FROM stok_digital WHERE idbarang = ?
                AND iddetail_penjualan IS NULL ORDER BY idakses LIMIT ? FOR UPDATE',
                [$line->idbarang, (int) $line->jumlah]);
            if (count($units) !== (int) $line->jumlah) {
                throw ValidationException::withMessages(['stok' => "Akses {$line->nama_produk} belum mencukupi. Nota dibatalkan."]);
            }
            foreach ($units as $unit) {
                DB::update('UPDATE stok_digital SET iddetail_penjualan = ? WHERE idakses = ?',
                    [$line->iddetail_penjualan, $unit->idakses]);
            }
        }
    }

    public function forSale(int $sale): array
    {
        $rows = DB::select('SELECT d.idbarang, s.isi FROM stok_digital s
            JOIN detail_penjualan d ON s.iddetail_penjualan = d.iddetail_penjualan
            WHERE d.penjualan_idpenjualan = ? ORDER BY s.idakses', [$sale]);
        $result = [];
        foreach ($rows as $row) {
            $result[$row->idbarang][] = Crypt::decryptString($row->isi);
        }

        return $result;
    }
}
