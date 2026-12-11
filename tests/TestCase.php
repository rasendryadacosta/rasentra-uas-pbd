<?php

namespace Tests;

use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Illuminate\Support\Facades\DB;

abstract class TestCase extends BaseTestCase
{
    // Laravel membuka transaksi luar lalu melakukan rollback setelah setiap uji.
    // Jangan panggil prosedur yang menjalankan COMMIT mandiri dari suite ini.
    use DatabaseTransactions;

    protected function setUp(): void
    {
        parent::setUp();

        $connection = DB::connection();
        if (! app()->environment('testing')
            || $connection->getDriverName() !== 'mysql'
            || ! in_array($connection->getConfig('host'), ['127.0.0.1', 'localhost', '::1'], true)
            || DB::selectOne('SELECT DATABASE() AS db')->db !== 'rasentra-uas-pbd') {
            throw new \RuntimeException('Gunakan skema MySQL lokal rasentra-uas-pbd untuk uji integrasi.');
        }
    }
}
