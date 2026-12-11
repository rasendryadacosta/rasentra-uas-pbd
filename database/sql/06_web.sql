-- Batas akses aplikasi: view untuk membaca dan mengubah satu entitas,
-- prosedur untuk dokumen beserta detail. Transaksi web dibuka oleh TradeService.
USE `rasentra-uas-pbd`;

CREATE OR REPLACE VIEW vw_data_barang AS
SELECT * FROM barang WHERE idtoko=1 WITH CHECK OPTION;
CREATE OR REPLACE VIEW vw_data_toko AS
SELECT idtoko, iduser, nama, whatsapp FROM toko WHERE idtoko=1 WITH CHECK OPTION;
CREATE OR REPLACE VIEW vw_data_margin_penjualan AS
SELECT * FROM margin_penjualan;
CREATE OR REPLACE VIEW vw_data_stok_digital AS
SELECT * FROM stok_digital;
CREATE OR REPLACE VIEW vw_data_pesanan AS
SELECT * FROM pesanan;
CREATE OR REPLACE VIEW vw_data_item_pesanan AS
SELECT * FROM item_pesanan;
CREATE OR REPLACE VIEW vw_pembeli AS
SELECT iduser, username, email, password, idrole FROM user WHERE idrole=3 WITH CHECK OPTION;
CREATE OR REPLACE VIEW vw_akun_panel AS
SELECT u.iduser, u.username, u.password, u.idrole, r.nama_role
FROM user u JOIN role r ON u.idrole=r.idrole
WHERE u.idrole=4 OR (u.idrole=1 AND EXISTS (
    SELECT 1 FROM toko t WHERE t.idtoko=1 AND t.iduser=u.iduser
));

CREATE OR REPLACE VIEW vw_riwayat_pembeli AS
SELECT p.idpesanan, p.idpembeli, p.kode, p.token, p.created_at, p.status, p.total,
       (SELECT GROUP_CONCAT(i.nama_produk ORDER BY i.idbarang SEPARATOR ', ')
          FROM item_pesanan i WHERE i.idpesanan=p.idpesanan) AS produk
FROM pesanan p WHERE p.idpembeli IS NOT NULL;

CREATE OR REPLACE VIEW vw_akses_nota AS
SELECT d.penjualan_idpenjualan AS idpenjualan, d.idbarang, s.idakses, s.isi
FROM stok_digital s JOIN detail_penjualan d ON d.iddetail_penjualan=s.iddetail_penjualan;

DELIMITER $$
DROP TRIGGER IF EXISTS trg_harga_item_baru$$
DROP TRIGGER IF EXISTS trg_harga_item_ubah$$
DROP PROCEDURE IF EXISTS sp_buat_pesanan_web$$
DROP PROCEDURE IF EXISTS sp_ubah_margin_pesanan$$
DROP PROCEDURE IF EXISTS sp_bayar_pesanan$$
DROP PROCEDURE IF EXISTS sp_nota_manual$$
DROP PROCEDURE IF EXISTS sp_alokasi_akses$$

-- Satu tarif tersimpan di header. Rincian menyimpan harga pada saat transaksi.
CREATE TRIGGER trg_harga_item_baru BEFORE INSERT ON item_pesanan FOR EACH ROW
BEGIN
    DECLARE aktif TINYINT;
    DECLARE persen DECIMAL(5,2);
    DECLARE tagihan BIGINT;
    SELECT p.margin_aktif,p.margin_persen INTO aktif,persen FROM pesanan p
        WHERE p.idpesanan=NEW.idpesanan AND p.status='menunggu' FOR SHARE;
    IF aktif IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Tagihan tidak tersedia untuk penambahan produk.';
    END IF;
    SET tagihan=fn_harga_jual(NEW.harga_dasar,aktif,persen);
    IF tagihan > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Harga melebihi kapasitas nota.';
    END IF;
    SET NEW.harga_satuan=tagihan;
END$$

CREATE TRIGGER trg_harga_item_ubah BEFORE UPDATE ON item_pesanan FOR EACH ROW
BEGIN
    DECLARE aktif TINYINT;
    DECLARE persen DECIMAL(5,2);
    DECLARE tagihan BIGINT;
    IF NEW.idpesanan<>OLD.idpesanan OR NEW.idbarang<>OLD.idbarang
        OR NEW.harga_dasar<>OLD.harga_dasar OR NEW.jumlah<>OLD.jumlah THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Produk dan harga dasar pada pesanan tidak dapat diganti.';
    END IF;
    SELECT p.margin_aktif,p.margin_persen INTO aktif,persen FROM pesanan p
        WHERE p.idpesanan=OLD.idpesanan AND p.status='menunggu' FOR SHARE;
    IF aktif IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rincian pesanan lunas tidak dapat diubah.';
    END IF;
    SET tagihan=fn_harga_jual(OLD.harga_dasar,aktif,persen);
    IF tagihan > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Harga melebihi kapasitas nota.';
    END IF;
    SET NEW.harga_satuan=tagihan;
END$$

-- Setiap pesanan berasal dari satu keranjang yang sudah diperiksa tanda tangannya.
CREATE PROCEDURE sp_buat_pesanan_web(
    IN p_kode VARCHAR(24), IN p_token CHAR(64), IN p_pembeli INT, IN p_email VARCHAR(190),
    IN p_items JSON, IN p_aktif TINYINT, IN p_persen DECIMAL(5,2)
)
BEGIN
    DECLARE v_pesanan BIGINT;
    DECLARE v_dasar BIGINT;
    DECLARE v_total BIGINT;
    IF p_items IS NULL OR JSON_TYPE(p_items)<>'ARRAY' OR JSON_LENGTH(p_items) NOT BETWEEN 1 AND 30 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Keranjang perlu memuat 1 sampai 30 produk.';
    END IF;
    IF p_pembeli IS NOT NULL AND NOT EXISTS (SELECT 1 FROM user WHERE iduser=p_pembeli AND idrole=3) THEN
        SIGNAL SQLSTATE '45004' SET MESSAGE_TEXT='Pembeli tidak ditemukan.';
    END IF;
    INSERT INTO pesanan(kode,token,idpembeli,email,margin_aktif,margin_persen,total_dasar,total)
        VALUES(p_kode,p_token,p_pembeli,p_email,p_aktif,p_persen,0,0);
    SET v_pesanan=LAST_INSERT_ID();

    -- Hanya ID, kuantitas, dan harga pembanding dari keranjang. Data disalin dari katalog.
    INSERT INTO item_pesanan(idpesanan,idbarang,idtoko,nama_produk,nama_toko,harga_dasar,harga_satuan,jumlah)
    SELECT v_pesanan,v.idbarang,v.idtoko,v.nama,v.nama_toko,v.harga_dasar,0,j.jumlah
      FROM JSON_TABLE(p_items,'$[*]' COLUMNS (
        idbarang INT PATH '$.idbarang', jumlah INT PATH '$.jumlah', harga BIGINT PATH '$.harga',
        dasar BIGINT PATH '$.dasar', nama VARCHAR(45) PATH '$.nama', cara VARCHAR(20) PATH '$.cara'
      )) j JOIN vw_etalase v ON v.idbarang=j.idbarang
     WHERE v.pengiriman<>'konsultasi' AND j.jumlah BETWEEN 1 AND 99 AND j.jumlah<=v.stok
       AND j.dasar=v.harga_dasar AND j.harga=v.harga_jual AND j.nama=v.nama AND j.cara=v.pengiriman
       AND v.margin_aktif=p_aktif AND v.margin_persen=p_persen
     ORDER BY v.idbarang;
    IF ROW_COUNT()<>JSON_LENGTH(p_items) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Produk, stok atau harga berubah. Buka kembali checkout.';
    END IF;
    SELECT SUM(CAST(harga_dasar AS SIGNED)*jumlah),SUM(subtotal) INTO v_dasar,v_total
      FROM item_pesanan WHERE idpesanan=v_pesanan;
    IF v_total>2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Nilai pesanan melebihi batas satu nota.';
    END IF;
    UPDATE pesanan SET total_dasar=v_dasar,total=v_total WHERE idpesanan=v_pesanan;
END$$

CREATE PROCEDURE sp_ubah_margin_pesanan(
    IN p_id BIGINT, IN p_versi INT, IN p_petugas INT, IN p_aktif TINYINT, IN p_persen DECIMAL(5,2)
)
BEGIN
    DECLARE v_versi INT;
    DECLARE v_status VARCHAR(12);
    DECLARE v_total BIGINT;
    IF NOT EXISTS (SELECT 1 FROM toko t JOIN user u ON u.iduser=t.iduser
                   WHERE t.idtoko=1 AND u.iduser=p_petugas AND u.idrole=1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Hanya pemilik yang dapat mengatur margin.';
    END IF;
    SELECT versi,status INTO v_versi,v_status FROM pesanan WHERE idpesanan=p_id FOR UPDATE;
    IF v_versi IS NULL THEN
        SIGNAL SQLSTATE '45004' SET MESSAGE_TEXT='Pesanan tidak ditemukan.';
    END IF;
    IF v_status<>'menunggu' OR p_versi IS NULL OR v_versi<>p_versi THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Pesanan sudah dibayar atau telah diperbarui. Muat ulang daftar.';
    END IF;

    -- Simpan tarif baru dahulu agar trigger rincian membacanya. Total sementara
    -- hanya terlihat di transaksi ini dan harus memenuhi CHECK saat margin mati.
    UPDATE pesanan SET margin_aktif=p_aktif,margin_persen=p_persen,total=total_dasar,
        diubah_oleh=p_petugas,versi=versi+1 WHERE idpesanan=p_id;
    UPDATE item_pesanan SET harga_satuan=harga_dasar WHERE idpesanan=p_id;
    SELECT SUM(subtotal) INTO v_total FROM item_pesanan WHERE idpesanan=p_id;
    IF v_total IS NULL OR v_total>2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Total baru tidak valid atau melebihi batas satu nota.';
    END IF;
    UPDATE pesanan SET total=v_total WHERE idpesanan=p_id;
END$$

-- Dipanggil di akhir sp_catat_penjualan. Mengaitkan akses ke rincian nota
-- tidak mengubah kartu stok. Mutasi J sudah ditangani trigger detail penjualan.
CREATE PROCEDURE sp_alokasi_akses(IN p_nota INT)
BEGIN
    DECLARE selesai BOOLEAN DEFAULT FALSE;
    DECLARE v_detail BIGINT;
    DECLARE v_barang INT;
    DECLARE v_jumlah INT;
    DECLARE baris CURSOR FOR SELECT iddetail_penjualan,idbarang,jumlah
        FROM detail_penjualan WHERE penjualan_idpenjualan=p_nota ORDER BY idbarang;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET selesai=TRUE;
    OPEN baris;
    baca: LOOP
        FETCH baris INTO v_detail,v_barang,v_jumlah;
        IF selesai THEN LEAVE baca; END IF;
        IF EXISTS (SELECT 1 FROM stok_digital WHERE iddetail_penjualan=v_detail) THEN
            SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='Akses pada nota ini sudah dialokasikan.';
        END IF;
        UPDATE stok_digital SET iddetail_penjualan=v_detail
            WHERE idbarang=v_barang AND iddetail_penjualan IS NULL ORDER BY idakses LIMIT v_jumlah;
        IF ROW_COUNT()<>v_jumlah THEN
            SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='Akses digital belum mencukupi. Seluruh nota dibatalkan.';
        END IF;
    END LOOP;
    CLOSE baris;
END$$

-- Pembungkus tanpa COMMIT untuk transaksi Laravel dan uji rollback.
CREATE PROCEDURE sp_nota_manual(
    IN p_petugas INT, IN p_items JSON, IN p_aktif TINYINT, IN p_persen DECIMAL(5,2)
)
BEGIN
    DECLARE v_nota INT;
    CALL sp_catat_penjualan(p_petugas,p_items,p_aktif,p_persen,v_nota);
    SELECT v_nota AS idpenjualan;
END$$

CREATE PROCEDURE sp_bayar_pesanan(IN p_token CHAR(64), IN p_versi INT, IN p_pembeli INT)
bayar: BEGIN
    DECLARE v_id BIGINT;
    DECLARE v_pemilik INT;
    DECLARE v_versi INT;
    DECLARE v_status VARCHAR(12);
    DECLARE v_aktif TINYINT;
    DECLARE v_persen DECIMAL(5,2);
    DECLARE v_total BIGINT;
    DECLARE v_petugas INT;
    DECLARE v_nota INT;
    DECLARE v_items JSON;

    SELECT idpesanan,idpembeli,versi,status,margin_aktif,margin_persen,total
      INTO v_id,v_pemilik,v_versi,v_status,v_aktif,v_persen,v_total
      FROM pesanan WHERE token=p_token FOR UPDATE;
    IF v_id IS NULL OR (v_pemilik IS NOT NULL AND NOT (v_pemilik <=> p_pembeli)) THEN
        SIGNAL SQLSTATE '45004' SET MESSAGE_TEXT='Pesanan tidak ditemukan.';
    END IF;
    IF v_status='lunas' THEN LEAVE bayar; END IF;
    IF p_versi IS NULL OR v_versi<>p_versi THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Total pesanan telah berubah. Periksa kembali sebelum membayar.';
    END IF;
    SELECT t.iduser INTO v_petugas FROM toko t JOIN user u ON u.iduser=t.iduser
        WHERE t.idtoko=1 AND u.idrole=1;
    SELECT JSON_ARRAYAGG(JSON_OBJECT('idbarang',idbarang,'jumlah',jumlah)) INTO v_items
        FROM item_pesanan WHERE idpesanan=v_id;
    CALL sp_catat_penjualan(v_petugas,v_items,v_aktif,v_persen,v_nota);

    -- Periksa per baris, karena perubahan dua harga dapat saling menutupi.
    IF EXISTS (
        SELECT 1 FROM detail_penjualan d
        LEFT JOIN item_pesanan i ON i.idbarang=d.idbarang AND i.idpesanan=v_id
        WHERE d.penjualan_idpenjualan=v_nota AND (i.idbarang IS NULL OR d.harga_dasar<>i.harga_dasar
            OR d.harga_satuan<>i.harga_satuan OR d.idtoko<>i.idtoko
            OR d.jumlah<>i.jumlah OR d.nama_produk<>i.nama_produk)
    ) OR (SELECT total_nilai FROM penjualan WHERE idpenjualan=v_nota)<>v_total THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Produk berubah sejak checkout. Buat ulang pesanan untuk menyetujui rincian baru.';
    END IF;
    UPDATE pesanan SET status='lunas',idpenjualan=v_nota,dibayar_pada=NOW() WHERE idpesanan=v_id;
END$$
DELIMITER ;
