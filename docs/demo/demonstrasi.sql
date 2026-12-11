-- Demonstrasi Rasentra untuk phpMyAdmin atau DBeaver.
-- Jalankan satu blok per langkah. Semua kueri hanya membaca data.
-- Untuk demo singkat, buka blok 8 setelah pengadaan, blok 6 sesudah pengesahan,
-- lalu blok 9 dan 5 sesudah kasir menjual produk. Blok 3 menunjukkan pemicu mutasi.
USE `rasentra-uas-pbd`;

-- 1. Siapa pengelolanya? Periksa satu toko dan seluruh produknya.
-- LEFT JOIN mempertahankan data toko walau belum punya produk.
-- COUNT(b.idbarang) hanya menghitung barang yang benar-benar ada.
SELECT t.nama AS toko, u.username AS pengelola, r.nama_role,
       COUNT(b.idbarang) AS jumlah_produk
FROM toko t
JOIN user u ON u.iduser = t.iduser
JOIN role r ON r.idrole = u.idrole
LEFT JOIN barang b ON b.idtoko = t.idtoko
GROUP BY t.idtoko, t.nama, u.username, r.nama_role;

-- 2. Bandingkan saldo administrasi, akses yang siap dikirim, dan stok etalase.
-- Akses siap berarti iddetail_penjualan masih NULL. Jika saldo 2 dan akses siap 1,
-- stok_etalase seharusnya 1. Layanan konsultasi tidak memakai persediaan otomatis.
SELECT k.idbarang, k.nama, k.stok AS saldo_kartu,
       (SELECT COUNT(*) FROM stok_digital d
        WHERE d.idbarang=k.idbarang AND d.iddetail_penjualan IS NULL) AS akses_siap,
       e.stok AS stok_etalase, e.harga_dasar, e.harga_jual
FROM vw_katalog_barang k JOIN vw_etalase e ON e.idbarang=k.idbarang
WHERE k.pengiriman <> 'konsultasi'
ORDER BY k.idbarang;

-- 3. Tunjukkan trigger yang mencatat mutasi atau memanggil fungsi harga dan subtotal.
-- Kolom penanda bernilai 1 jika teks perintah ditemukan di definisi trigger.
-- Untuk detail_penjualan, cari BEFORE INSERT untuk harga dan AFTER INSERT untuk stok.
SELECT TRIGGER_NAME AS pemicu, EVENT_OBJECT_TABLE AS tabel_asal,
       ACTION_TIMING AS waktu, EVENT_MANIPULATION AS operasi,
       ACTION_STATEMENT LIKE '%INSERT INTO kartu_stok%' AS menulis_stok,
       ACTION_STATEMENT LIKE '%fn_harga_jual%' AS hitung_harga,
       ACTION_STATEMENT LIKE '%fn_subtotal_barang%' AS hitung_subtotal
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA=DATABASE()
  AND (ACTION_STATEMENT LIKE '%INSERT INTO kartu_stok%' OR ACTION_STATEMENT REGEXP 'fn_(harga_jual|subtotal_barang)')
ORDER BY pemicu;

-- 4. Sebelum dan sesudah tombol Perbarui tagihan. Cocokkan kode pesanan.
-- Pesanan menunggu masih tampil karena LEFT JOIN. Setelah pembayaran berhasil,
-- idpenjualan terisi dan total tagihan harus sama dengan total_nilai pada nota.
SELECT p.kode, p.versi, p.status, p.total_dasar, p.margin_aktif, p.margin_persen,
       p.total, p.idpenjualan, j.nilai_margin, j.total_nilai
FROM pesanan p LEFT JOIN penjualan j ON j.idpenjualan=p.idpenjualan
ORDER BY p.idpesanan DESC LIMIT 5;

-- 5. Satu baris per produk pada nota terakhir. Jumlah akses harus sama dengan jumlah terjual.
-- COUNT(s.idakses) bernilai 0 bila detail belum memperoleh akses. Dengan LEFT JOIN,
-- baris yang bermasalah tetap terlihat. Isi akun dan kode rahasia tidak ditampilkan.
SELECT d.penjualan_idpenjualan AS nota, d.nama_produk, d.harga_dasar, d.harga_satuan,
       d.jumlah, d.subtotal, COUNT(s.idakses) AS unit_dikirim
FROM detail_penjualan d
LEFT JOIN stok_digital s ON s.iddetail_penjualan=d.iddetail_penjualan
WHERE d.penjualan_idpenjualan=(SELECT MAX(idpenjualan) FROM penjualan)
GROUP BY d.iddetail_penjualan, d.penjualan_idpenjualan, d.nama_produk,
         d.harga_dasar, d.harga_satuan, d.jumlah, d.subtotal
ORDER BY d.iddetail_penjualan;

-- 6. Telusuri perubahan saldo. M = masuk, J = jual, R = retur ke pemasok.
-- Hasil diurutkan dari mutasi terbaru. Baca dari bawah ke atas untuk satu barang.
-- Saldo pada tiap baris = saldo sebelumnya + masuk - keluar.
SELECT k.idkartu_stok, b.nama, k.jenis_transaksi, k.idtransaksi,
       k.masuk, k.keluar, k.stock AS saldo_akhir
FROM kartu_stok k JOIN barang b ON b.idbarang=k.idbarang
ORDER BY k.idkartu_stok DESC LIMIT 12;

-- 7. Buktikan objek SQL yang ada pada skema aktif.
-- DATABASE() membatasi laporan ke skema yang dipilih. UNION ALL menggabungkan
-- daftar view, trigger, procedure, dan function tanpa menghilangkan baris.
SELECT 'VIEW' AS jenis, TABLE_NAME AS nama
FROM information_schema.VIEWS WHERE TABLE_SCHEMA=DATABASE()
UNION ALL
SELECT 'TRIGGER', TRIGGER_NAME FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA=DATABASE()
UNION ALL
SELECT ROUTINE_TYPE, ROUTINE_NAME FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA=DATABASE()
ORDER BY jenis, nama;

-- 8. Satu pengadaan memiliki satu induk dan satu atau lebih baris detail.
-- Bandingkan subtotal_nilai pada induk dengan jumlah_detail. Dua unit seharga
-- Rp7.000 pada satu baris menghasilkan baris_detail = 1 dan jumlah_detail = 14000.
SELECT p.idpengadaan, p.status, p.subtotal_nilai, COUNT(d.iddetail_pengadaan) AS baris_detail,
       SUM(d.sub_total) AS jumlah_detail
FROM pengadaan p JOIN detail_pengadaan d ON d.idpengadaan=p.idpengadaan
GROUP BY p.idpengadaan, p.status, p.subtotal_nilai
ORDER BY p.idpengadaan DESC LIMIT 5;

-- 9. Setelah kasir mencatat penjualan, cocokkan nota, detail dan mutasi J.
-- idrole = 4 memilih kasir. Nomor transaksi bisa sama di tabel yang berbeda,
-- jadi cocokkan juga jenis J dan idbarang. Kolom keluar harus sama dengan jumlah.
-- Bila kasir belum berjualan, hasil kueri ini kosong.
SELECT p.idpenjualan, u.username, d.nama_produk, d.jumlah, d.subtotal,
       k.keluar, k.stock AS saldo_setelah_nota
FROM penjualan p JOIN user u ON u.iduser=p.iduser
JOIN detail_penjualan d ON d.penjualan_idpenjualan=p.idpenjualan
LEFT JOIN kartu_stok k ON k.jenis_transaksi='J'
       AND k.idtransaksi=p.idpenjualan AND k.idbarang=d.idbarang
WHERE u.idrole=4 ORDER BY p.idpenjualan DESC, d.iddetail_penjualan LIMIT 10;
