USE `rasentra-uas-pbd`;

-- Opsional, jalankan setelah 01 sampai 03 pada database UAS yang baru.
-- Kita mulai dengan stok nol, lalu isi lewat prosedur dan trigger yang
-- dipakai aplikasi supaya saldo pembuka punya bukti pengadaan dan penerimaan.
DELIMITER $$

DROP PROCEDURE IF EXISTS sp_demo_stok_sekali$$
CREATE PROCEDURE sp_demo_stok_sekali()
BEGIN
    DECLARE demo_items JSON;
    DECLARE demo_pengadaan BIGINT;
    DECLARE demo_penerimaan BIGINT;

    -- Hindari penambahan stok tanpa sengaja pada database yang sudah dipakai.
    IF EXISTS (SELECT 1 FROM pengadaan) OR EXISTS (SELECT 1 FROM penerimaan)
        OR EXISTS (SELECT 1 FROM penjualan) OR EXISTS (SELECT 1 FROM retur)
        OR EXISTS (SELECT 1 FROM kartu_stok) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stok demo hanya boleh dibuat pada skema UAS tanpa transaksi.';
    END IF;

    -- Delapan produk masing-masing berjumlah lima unit. Produk ID 3 (Room Zoom)
    -- perlu konsultasi sehingga tidak ikut dalam pengadaan 40 unit ini.
    SET demo_items = '[
        {"idbarang":1,"jumlah":5,"harga_satuan":90000},
        {"idbarang":2,"jumlah":5,"harga_satuan":44545},
        {"idbarang":4,"jumlah":5,"harga_satuan":180000},
        {"idbarang":5,"jumlah":5,"harga_satuan":30000},
        {"idbarang":6,"jumlah":5,"harga_satuan":75000},
        {"idbarang":7,"jumlah":5,"harga_satuan":20000},
        {"idbarang":8,"jumlah":5,"harga_satuan":80000},
        {"idbarang":9,"jumlah":5,"harga_satuan":50000}
    ]';

    -- Dua angka 1 mewakili ID pengelola dan ID vendor. Satu panggilan ini
    -- menyimpan satu pengadaan beserta delapan baris detail dari daftar JSON.
    CALL sp_simpan_pengadaan(1, 1, demo_items);
    -- Sebelum demo belum ada transaksi, jadi hanya ada satu pengadaan.
    -- ID-nya menghubungkan draf penerimaan dengan dokumen yang baru dibuat.
    SELECT idpengadaan INTO demo_pengadaan FROM pengadaan ORDER BY idpengadaan DESC LIMIT 1;
    CALL sp_simpan_penerimaan(1, demo_pengadaan, demo_items);
    SELECT idpenerimaan INTO demo_penerimaan FROM penerimaan WHERE idpengadaan = demo_pengadaan;
    -- Pengesahan mengubah status D ke S. Trigger menulis delapan mutasi M,
    -- masing-masing bersaldo lima. Isi akses digital fiktif disiapkan terpisah
    -- lewat php artisan rasentra:demo setelah seluruh skrip 01–07 terpasang.
    CALL sp_sahkan_penerimaan(1, demo_penerimaan);
END$$

DELIMITER ;

CALL sp_demo_stok_sekali();
-- Hapus prosedur bantu setelah dipakai. Dokumen dan kartu stok tetap tersimpan.
DROP PROCEDURE sp_demo_stok_sekali;
