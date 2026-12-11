-- Demonstrasi Rasentra untuk phpMyAdmin atau DBeaver.
-- Jalankan satu blok per langkah. Semua kueri hanya membaca data.
USE `rasentra-uas-pbd`;

-- 1. Siapa pengelolanya? Periksa satu toko dan seluruh produknya.
SELECT t.nama AS toko, u.username AS pengelola, r.nama_role,
       COUNT(b.idbarang) AS jumlah_produk
FROM toko t
JOIN user u ON u.iduser = t.iduser
JOIN role r ON r.idrole = u.idrole
LEFT JOIN barang b ON b.idtoko = t.idtoko
GROUP BY t.idtoko, t.nama, u.username, r.nama_role;

-- 2. Bandingkan saldo administrasi, akses yang siap dikirim, dan stok etalase.
SELECT k.idbarang, k.nama, k.stok AS saldo_kartu,
       (SELECT COUNT(*) FROM stok_digital d
        WHERE d.idbarang=k.idbarang AND d.iddetail_penjualan IS NULL) AS akses_siap,
       e.stok AS stok_etalase, e.harga_dasar, e.harga_jual
FROM vw_katalog_barang k JOIN vw_etalase e ON e.idbarang=k.idbarang
WHERE k.pengiriman <> 'konsultasi'
ORDER BY k.idbarang;

-- 3. Bandingkan hasil fungsi tanpa mengganti tarif toko.
SELECT fn_harga_jual(90000,1,10) AS aktif,
       fn_harga_jual(90000,0,10) AS nonaktif,
       fn_harga_jual(90000,1,12.50) AS desimal;

-- 4. Sebelum dan sesudah tombol Perbarui tagihan. Cocokkan kode pesanan.
SELECT p.kode, p.versi, p.status, p.total_dasar, p.margin_aktif, p.margin_persen,
       p.total, p.idpenjualan, j.nilai_margin, j.total_nilai
FROM pesanan p LEFT JOIN penjualan j ON j.idpenjualan=p.idpenjualan
ORDER BY p.idpesanan DESC LIMIT 5;

-- 5. Satu baris per produk pada nota terakhir. Jumlah akses harus sama dengan jumlah terjual.
SELECT d.penjualan_idpenjualan AS nota, d.nama_produk, d.harga_dasar, d.harga_satuan,
       d.jumlah, d.subtotal, COUNT(s.idakses) AS unit_dikirim
FROM detail_penjualan d
LEFT JOIN stok_digital s ON s.iddetail_penjualan=d.iddetail_penjualan
WHERE d.penjualan_idpenjualan=(SELECT MAX(idpenjualan) FROM penjualan)
GROUP BY d.iddetail_penjualan, d.penjualan_idpenjualan, d.nama_produk,
         d.harga_dasar, d.harga_satuan, d.jumlah, d.subtotal
ORDER BY d.iddetail_penjualan;

-- 6. Telusuri perubahan saldo. M = masuk, J = jual, R = retur ke pemasok.
SELECT k.idkartu_stok, b.nama, k.jenis_transaksi, k.idtransaksi,
       k.masuk, k.keluar, k.stock AS saldo_akhir
FROM kartu_stok k JOIN barang b ON b.idbarang=k.idbarang
ORDER BY k.idkartu_stok DESC LIMIT 12;

-- 7. Buktikan objek SQL yang ada pada skema aktif.
SELECT 'VIEW' AS jenis, TABLE_NAME AS nama
FROM information_schema.VIEWS WHERE TABLE_SCHEMA=DATABASE()
UNION ALL
SELECT 'TRIGGER', TRIGGER_NAME FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA=DATABASE()
UNION ALL
SELECT ROUTINE_TYPE, ROUTINE_NAME FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA=DATABASE()
ORDER BY jenis, nama;
