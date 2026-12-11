-- Laporan untuk panel Rasentra. CUD satu tabel memakai view sederhana dari 06_web.sql.
-- View panel hanya membaca saldo yang telah dicatat trigger, tanpa menghitung mutasi.
USE `rasentra-uas-pbd`;

-- Ringkasan memakai saldo produk aktif dan total margin dari nota yang tersimpan.
-- COALESCE menampilkan nol saat belum ada data untuk dijumlahkan.
CREATE OR REPLACE VIEW vw_ringkasan_panel AS
SELECT COUNT(*) AS produk, COALESCE(SUM(stok), 0) AS stok,
       (SELECT COUNT(*) FROM penjualan) AS penjualan,
       (SELECT COALESCE(SUM(nilai_margin), 0) FROM penjualan) AS margin
FROM vw_katalog_barang WHERE idtoko=1;

CREATE OR REPLACE VIEW vw_satuan_aktif AS
SELECT idsatuan, nama_satuan FROM satuan WHERE status=1;

-- Master barang membedakan tiga angka. Stok adalah saldo terakhir di kartu stok,
-- siap adalah jumlah akses yang belum terjual, dan siap_jual mengikuti etalase.
-- Contoh saldo 2 dan kode tersedia 1 membuat hanya 1 unit bisa dibeli.
-- LEFT JOIN menjaga produk nonaktif tetap muncul di master dengan siap_jual 0.
CREATE OR REPLACE VIEW vw_master_barang AS
SELECT b.*, s.nama_satuan,
       COALESCE((SELECT k.stock FROM kartu_stok k WHERE k.idbarang=b.idbarang
                 ORDER BY k.idkartu_stok DESC LIMIT 1), 0) AS stok,
       (SELECT COUNT(*) FROM stok_digital d WHERE d.idbarang=b.idbarang
        AND d.iddetail_penjualan IS NULL) AS siap,
       COALESCE(e.stok,0) AS siap_jual
FROM barang b JOIN satuan s ON s.idsatuan=b.idsatuan
LEFT JOIN vw_etalase e ON e.idbarang=b.idbarang WHERE b.idtoko=1;

CREATE OR REPLACE VIEW vw_vendor_aktif AS
SELECT idvendor, nama_vendor FROM vendor WHERE status='A';

-- Satu baris mewakili satu pengadaan. LEFT JOIN tetap menampilkan pengadaan
-- yang belum diterima. Dalam kondisi itu, idpenerimaan bernilai NULL.
CREATE OR REPLACE VIEW vw_pengadaan AS
SELECT p.idpengadaan, p.timestamp AS waktu, p.status, p.subtotal_nilai, p.ppn, p.total_nilai,
       v.nama_vendor, r.idpenerimaan
FROM pengadaan p JOIN vendor v ON v.idvendor=p.vendor_idvendor
LEFT JOIN penerimaan r ON r.idpengadaan=p.idpengadaan;

-- Gunakan idpengadaan untuk melihat semua barang dalam satu dokumen.
-- Saat membuat draf penerimaan penuh, aplikasi juga membaca jumlah dan harga di sini.
CREATE OR REPLACE VIEW vw_detail_pengadaan AS
SELECT d.iddetail_pengadaan, d.idpengadaan, d.idbarang, b.nama, d.jumlah, d.harga_satuan,
       d.sub_total AS subtotal
FROM detail_pengadaan d JOIN barang b ON b.idbarang=d.idbarang WHERE b.idtoko=1;

-- Pemasok ditelusuri melalui pengadaan asal. Status D menandakan draf,
-- sedangkan S berarti penerimaan sudah disahkan dan mutasi masuk sudah tercatat.
CREATE OR REPLACE VIEW vw_penerimaan AS
SELECT r.idpenerimaan, r.idpengadaan, r.created_at AS waktu, r.status, v.nama_vendor
FROM penerimaan r JOIN pengadaan p ON p.idpengadaan=r.idpengadaan
JOIN vendor v ON v.idvendor=p.vendor_idvendor;

CREATE OR REPLACE VIEW vw_detail_penerimaan AS
SELECT d.iddetail_penerimaan, d.idpenerimaan, b.nama, d.jumlah_terima AS jumlah,
       d.harga_satuan_terima AS harga_satuan, d.sub_total_terima AS subtotal
FROM detail_penerimaan d JOIN barang b ON b.idbarang=d.barang_idbarang WHERE b.idtoko=1;

-- GROUP_CONCAT merangkum beberapa produk dalam satu baris per pesanan.
-- Panel cukup menampilkan kode, jumlah, status dan harga tanpa token privat.
-- Nomor versi dipakai saat pengelola mengubah margin pesanan.
CREATE OR REPLACE VIEW vw_pesanan_panel AS
SELECT p.idpesanan, p.kode, p.created_at, p.status, p.idpenjualan, p.versi,
       p.margin_aktif, p.margin_persen, p.total_dasar, p.total,
       (SELECT GROUP_CONCAT(CONCAT(i.nama_produk, ' × ', i.jumlah) ORDER BY i.idbarang SEPARATOR ', ')
        FROM item_pesanan i WHERE i.idpesanan=p.idpesanan) AS produk
FROM pesanan p;

-- Nota manual memiliki idpesanan NULL. Nota web terhubung ke pesanan pembeli.
-- View ini memuat semua nota. Untuk kasir, saleRows() dan showSale() di
-- StaffController membatasi hasil ke iduser dari sesi dan idpesanan IS NULL.
CREATE OR REPLACE VIEW vw_nota_penjualan AS
SELECT p.idpenjualan, p.created_at AS waktu, p.subtotal_nilai, p.ppn, p.total_nilai,
       p.margin_aktif, p.margin_persen, p.nilai_margin, p.total_dasar, p.iduser, u.username, w.idpesanan
FROM penjualan p JOIN `user` u ON u.iduser=p.iduser
LEFT JOIN pesanan w ON w.idpenjualan=p.idpenjualan;

-- Nama dan harga diambil dari detail saat transaksi. Mengganti harga produk
-- di master tidak mengubah isi nota yang sudah dibuat.
CREATE OR REPLACE VIEW vw_baris_nota AS
SELECT d.iddetail_penjualan, d.penjualan_idpenjualan AS idpenjualan,
       d.idbarang, d.nama_produk AS nama, d.jumlah, d.harga_dasar, d.harga_satuan, d.subtotal
FROM detail_penjualan d;

CREATE OR REPLACE VIEW vw_retur AS
SELECT r.idretur, r.idpenerimaan, v.nama_vendor, r.created_at AS waktu,
       (SELECT COALESCE(SUM(d.jumlah), 0) FROM detail_retur d WHERE d.idretur=r.idretur) AS jumlah
FROM retur r JOIN penerimaan t ON t.idpenerimaan=r.idpenerimaan
JOIN pengadaan p ON p.idpengadaan=t.idpengadaan JOIN vendor v ON v.idvendor=p.vendor_idvendor;

-- Retur hanya tersedia untuk penerimaan sah. LEAST membatasi jumlah retur
-- pada nilai yang lebih kecil antara saldo sekarang dan sisa penerimaan.
-- Contoh 5 unit diterima, 1 sudah diretur dan saldo tinggal 2. Maksimal retur 2 unit.
CREATE OR REPLACE VIEW vw_kandidat_retur AS
SELECT d.iddetail_penerimaan, d.idpenerimaan, b.nama, t.nama_vendor, b.stok,
       LEAST(b.stok, d.jumlah_terima - COALESCE((SELECT SUM(dr.jumlah) FROM detail_retur dr
                                 WHERE dr.iddetail_penerimaan=d.iddetail_penerimaan),0)) AS sisa
FROM detail_penerimaan d JOIN vw_master_barang b ON b.idbarang=d.barang_idbarang
JOIN vw_penerimaan t ON t.idpenerimaan=d.idpenerimaan WHERE t.status='S';

-- Untuk melacak dokumen asal, baca jenis_transaksi bersama idtransaksi.
-- M merujuk ke penerimaan, J ke penjualan, dan R ke retur pemasok.
CREATE OR REPLACE VIEW vw_kartu_stok AS
SELECT k.*, b.nama FROM kartu_stok k JOIN barang b ON b.idbarang=k.idbarang WHERE b.idtoko=1;
