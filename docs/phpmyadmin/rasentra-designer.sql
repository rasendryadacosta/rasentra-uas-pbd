-- Tata letak Designer untuk Rasentra. Diuji pada MySQL 8.0.30 dan phpMyAdmin 5.2.
-- Jalankan hanya jika kedua tabel penyimpanan Designer sudah tersedia.
-- Mengembalikan posisi objek pada lima halaman bernama sama, termasuk posisi yang dipindah manual.
-- Tidak mengubah tabel aplikasi, data transaksi, atau pengaturan harga.

USE phpmyadmin;
START TRANSACTION;
SET @rasentra_db = 'rasentra-uas-pbd';

SET @judul = 'rasentra-uas-pbd';
INSERT INTO pma__pdf_pages (db_name, page_descr)
SELECT @rasentra_db, @judul FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
SET @halaman = (SELECT MIN(page_nr) FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
INSERT INTO pma__table_coords (db_name, table_name, pdf_page_number, x, y) VALUES
    (@rasentra_db, 'role', @halaman, 770, 45),
    (@rasentra_db, 'user', @halaman, 770, 245),
    (@rasentra_db, 'vendor', @halaman, 440, 510),
    (@rasentra_db, 'margin_penjualan', @halaman, 1100, 45),
    (@rasentra_db, 'retur', @halaman, 80, 70),
    (@rasentra_db, 'penerimaan', @halaman, 405, 265),
    (@rasentra_db, 'pengadaan', @halaman, 770, 505),
    (@rasentra_db, 'penjualan', @halaman, 1460, 110),
    (@rasentra_db, 'pesanan', @halaman, 1100, 340),
    (@rasentra_db, 'detail_retur', @halaman, 80, 585),
    (@rasentra_db, 'detail_penerimaan', @halaman, 405, 750),
    (@rasentra_db, 'detail_pengadaan', @halaman, 750, 875),
    (@rasentra_db, 'detail_penjualan', @halaman, 1460, 1085),
    (@rasentra_db, 'item_pesanan', @halaman, 1460, 740),
    (@rasentra_db, 'barang', @halaman, 730, 1250),
    (@rasentra_db, 'satuan', @halaman, 435, 1340),
    (@rasentra_db, 'kartu_stok', @halaman, 80, 965),
    (@rasentra_db, 'stok_digital', @halaman, 1460, 1465),
    (@rasentra_db, 'toko', @halaman, 1095, 855),
    (@rasentra_db, 'vw_katalog_barang', @halaman, 1830, 45),
    (@rasentra_db, 'vw_etalase', @halaman, 1830, 600)
AS pos_baru ON DUPLICATE KEY UPDATE x=pos_baru.x, y=pos_baru.y;

SET @judul = '01 - Margin dan transaksi';
INSERT INTO pma__pdf_pages (db_name, page_descr)
SELECT @rasentra_db, @judul FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
SET @halaman = (SELECT MIN(page_nr) FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
INSERT INTO pma__table_coords (db_name, table_name, pdf_page_number, x, y) VALUES
    (@rasentra_db, 'user', @halaman, 75, 355),
    (@rasentra_db, 'margin_penjualan', @halaman, 65, 65),
    (@rasentra_db, 'penjualan', @halaman, 425, 60),
    (@rasentra_db, 'pesanan', @halaman, 425, 495),
    (@rasentra_db, 'detail_penjualan', @halaman, 755, 60),
    (@rasentra_db, 'item_pesanan', @halaman, 755, 495),
    (@rasentra_db, 'barang', @halaman, 1130, 300)
AS pos_baru ON DUPLICATE KEY UPDATE x=pos_baru.x, y=pos_baru.y;

SET @judul = '02 - Pengadaan, penerimaan dan retur';
INSERT INTO pma__pdf_pages (db_name, page_descr)
SELECT @rasentra_db, @judul FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
SET @halaman = (SELECT MIN(page_nr) FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
INSERT INTO pma__table_coords (db_name, table_name, pdf_page_number, x, y) VALUES
    (@rasentra_db, 'vendor', @halaman, 70, 65),
    (@rasentra_db, 'pengadaan', @halaman, 70, 310),
    (@rasentra_db, 'penerimaan', @halaman, 430, 310),
    (@rasentra_db, 'retur', @halaman, 805, 310),
    (@rasentra_db, 'user', @halaman, 440, 65),
    (@rasentra_db, 'detail_pengadaan', @halaman, 70, 680),
    (@rasentra_db, 'detail_penerimaan', @halaman, 430, 680),
    (@rasentra_db, 'detail_retur', @halaman, 805, 680),
    (@rasentra_db, 'barang', @halaman, 430, 1010),
    (@rasentra_db, 'kartu_stok', @halaman, 860, 1010)
AS pos_baru ON DUPLICATE KEY UPDATE x=pos_baru.x, y=pos_baru.y;

SET @judul = '03 - Toko dan pengiriman digital';
INSERT INTO pma__pdf_pages (db_name, page_descr)
SELECT @rasentra_db, @judul FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
SET @halaman = (SELECT MIN(page_nr) FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
INSERT INTO pma__table_coords (db_name, table_name, pdf_page_number, x, y) VALUES
    (@rasentra_db, 'role', @halaman, 65, 50),
    (@rasentra_db, 'user', @halaman, 65, 275),
    (@rasentra_db, 'toko', @halaman, 455, 70),
    (@rasentra_db, 'satuan', @halaman, 800, 70),
    (@rasentra_db, 'barang', @halaman, 800, 280),
    (@rasentra_db, 'stok_digital', @halaman, 1215, 290),
    (@rasentra_db, 'item_pesanan', @halaman, 455, 430),
    (@rasentra_db, 'detail_penjualan', @halaman, 830, 755),
    (@rasentra_db, 'pesanan', @halaman, 65, 575),
    (@rasentra_db, 'penjualan', @halaman, 455, 880)
AS pos_baru ON DUPLICATE KEY UPDATE x=pos_baru.x, y=pos_baru.y;

SET @judul = '04 - Katalog dan stok';
INSERT INTO pma__pdf_pages (db_name, page_descr)
SELECT @rasentra_db, @judul FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
SET @halaman = (SELECT MIN(page_nr) FROM pma__pdf_pages WHERE db_name=@rasentra_db AND page_descr=@judul);
INSERT INTO pma__table_coords (db_name, table_name, pdf_page_number, x, y) VALUES
    (@rasentra_db, 'satuan', @halaman, 65, 55),
    (@rasentra_db, 'toko', @halaman, 65, 275),
    (@rasentra_db, 'barang', @halaman, 395, 60),
    (@rasentra_db, 'kartu_stok', @halaman, 825, 60),
    (@rasentra_db, 'stok_digital', @halaman, 825, 395),
    (@rasentra_db, 'vw_katalog_barang', @halaman, 65, 520),
    (@rasentra_db, 'vw_etalase', @halaman, 455, 520),
    (@rasentra_db, 'margin_penjualan', @halaman, 840, 695)
AS pos_baru ON DUPLICATE KEY UPDATE x=pos_baru.x, y=pos_baru.y;

COMMIT;
SELECT p.page_nr, p.page_descr, COUNT(*) AS objek
FROM pma__pdf_pages p JOIN pma__table_coords t ON t.pdf_page_number=p.page_nr AND t.db_name=p.db_name
WHERE p.db_name=@rasentra_db GROUP BY p.page_nr, p.page_descr ORDER BY p.page_nr;
