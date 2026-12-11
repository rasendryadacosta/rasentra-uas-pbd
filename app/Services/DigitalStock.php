<?php

namespace App\Services;

use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;

class DigitalStock
{
    public function add(int $productId, string $value): void
    {
        $value = trim($value);
        DB::insert('INSERT INTO vw_data_stok_digital (idbarang, isi, sidik) VALUES (?, ?, ?)', [
            $productId, Crypt::encryptString($value), hash_hmac('sha256', $value, config('app.key')),
        ]);
    }

    public function forSale(int $sale): array
    {
        $rows = DB::select('SELECT idbarang, isi FROM vw_akses_nota WHERE idpenjualan=? ORDER BY idakses', [$sale]);
        $result = [];
        foreach ($rows as $row) {
            $result[$row->idbarang][] = Crypt::decryptString($row->isi);
        }

        return $result;
    }
}
