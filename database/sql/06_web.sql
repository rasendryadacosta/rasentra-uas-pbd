-- Alur web Rasentra
-- Laravel membaca data dan mengubah satu tabel melalui view yang sesuai.
-- Untuk menyimpan dokumen beserta detail, TradeService membuka transaksi InnoDB
-- lalu memanggil prosedur. Jika SQL gagal, Laravel membatalkan seluruh transaksi.
USE `rasentra-uas-pbd`;

-- 1. Master barang menggunakan view satu tabel yang dapat ditulis.
-- Tambah, ubah, dan hapus memakai perintah terpisah. Saat hanya harga berubah,
-- updateProduct() di StaffController menjalankan perintah berikut.
-- UPDATE vw_data_barang SET harga = ? WHERE idbarang = ? AND idtoko = 1
-- Laravel mengikat harga baru dan ID barang ke dua tanda tanya itu.
-- Hanya harga yang berubah. WITH CHECK OPTION menjaga hasil tulis tetap di toko 1.
CREATE OR REPLACE VIEW vw_data_barang AS
SELECT * FROM barang WHERE idtoko=1 WITH CHECK OPTION;
CREATE OR REPLACE VIEW vw_data_toko AS
SELECT idtoko, iduser, nama, whatsapp FROM toko WHERE idtoko=1 WITH CHECK OPTION;
-- Pengelola menambah baris setiap kali tarif bawaan berubah. Nota lama
-- tetap memakai tarif yang tersimpan saat penjualan dilakukan.
CREATE OR REPLACE VIEW vw_data_margin_penjualan AS
SELECT * FROM margin_penjualan;
CREATE OR REPLACE VIEW vw_data_stok_digital AS
SELECT * FROM stok_digital;
CREATE OR REPLACE VIEW vw_data_pesanan AS
SELECT * FROM pesanan;
CREATE OR REPLACE VIEW vw_data_item_pesanan AS
SELECT * FROM item_pesanan;
-- Pendaftaran lewat view ini hanya menerima peran pembeli (3).
CREATE OR REPLACE VIEW vw_pembeli AS
SELECT iduser, username, email, password, idrole FROM user WHERE idrole=3 WITH CHECK OPTION;
-- Panel mengenali kasir (4) dan pemilik toko (1). Middleware EnsureStaff
-- memeriksa peran saat membuka tiap rute dan membatasi kasir ke penjualan.
CREATE OR REPLACE VIEW vw_akun_panel AS
SELECT u.iduser, u.username, u.password, u.idrole, r.nama_role
FROM user u JOIN role r ON u.idrole=r.idrole
WHERE u.idrole=4 OR (u.idrole=1 AND EXISTS (
    SELECT 1 FROM toko t WHERE t.idtoko=1 AND t.iduser=u.iduser
));

-- Riwayat hanya memuat pesanan yang sudah terhubung ke akun.
-- AccountController menyaring lagi berdasarkan idpembeli dari sesi login.
CREATE OR REPLACE VIEW vw_riwayat_pembeli AS
SELECT p.idpesanan, p.idpembeli, p.kode, p.token, p.created_at, p.status, p.total,
       (SELECT GROUP_CONCAT(i.nama_produk ORDER BY i.idbarang SEPARATOR ', ')
          FROM item_pesanan i WHERE i.idpesanan=p.idpesanan) AS produk
FROM pesanan p WHERE p.idpembeli IS NOT NULL;

-- Akses yang sudah dialokasikan terhubung ke satu baris detail penjualan.
-- Setelah memeriksa hak akses, aplikasi membaca isi terenkripsi per nomor nota.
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

-- 2. Harga tiap produk mengikuti tarif yang tersimpan di pesanan.
-- BEFORE INSERT mengisi harga satuan sebelum MySQL menyimpan baris detail.
-- Hanya trigger yang memanggil fungsi harga. Laravel cukup memanggil prosedur.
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
    -- Contoh harga dasar Rp10.000 dengan margin aktif 10% menghasilkan Rp11.000.
    -- Kolom subtotal di item_pesanan otomatis mengalikan harga satuan dengan jumlah.
    SET tagihan=fn_harga_jual(NEW.harga_dasar,aktif,persen);
    IF tagihan > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Harga melebihi kapasitas nota.';
    END IF;
    SET NEW.harga_satuan=tagihan;
END$$

-- OLD adalah nilai tersimpan, NEW adalah nilai yang akan ditulis.
-- Saat tarif berubah, hitung ulang dari harga dasar agar margin tidak berlipat.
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

-- 3. Checkout menyimpan pesanan dan item_pesanan dalam satu transaksi.
-- Pembeli tamu memiliki idpembeli NULL. Status awal menunggu sehingga stok
-- belum berkurang dan belum ada akses digital yang diberikan.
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
    -- Ambil ID pesanan yang baru dibuat pada koneksi ini untuk semua baris detail.
    SET v_pesanan=LAST_INSERT_ID();

    -- JSON_TABLE mengubah daftar belanja menjadi satu baris per produk.
    -- JOIN dan WHERE mencocokkan rincian keranjang dengan etalase saat ini.
    -- Angka 0 pada harga_satuan akan diganti oleh trigger sebelum INSERT selesai.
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
    -- Jika ada item yang tidak lolos, SIGNAL mencegah keranjang tersimpan sebagian.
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

-- 4. Hanya pemilik yang boleh mengubah tarif pesanan yang belum lunas.
-- FOR UPDATE mengunci pesanan sampai transaksi selesai. Nomor versi mencegah
-- perubahan lama menimpa tagihan yang lebih baru.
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
    -- UPDATE ini memicu trg_harga_item_ubah untuk tiap baris. Trigger menetapkan
    -- harga akhir sebelum SUM membaca kembali subtotal yang baru.
    UPDATE item_pesanan SET harga_satuan=harga_dasar WHERE idpesanan=p_id;
    SELECT SUM(subtotal) INTO v_total FROM item_pesanan WHERE idpesanan=p_id;
    IF v_total IS NULL OR v_total>2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Total baru tidak valid atau melebihi batas satu nota.';
    END IF;
    UPDATE pesanan SET total=v_total WHERE idpesanan=p_id;
END$$

-- 5. sp_catat_penjualan memanggil prosedur ini untuk membagikan akses.
-- Trigger penjualan sudah mencatat stok keluar (J). Menautkan kode atau akun
-- ke detail nota di sini tidak mengurangi saldo untuk kedua kalinya.
CREATE PROCEDURE sp_alokasi_akses(IN p_nota INT)
BEGIN
    DECLARE selesai BOOLEAN DEFAULT FALSE;
    DECLARE v_detail BIGINT;
    DECLARE v_barang INT;
    DECLARE v_jumlah INT;
    -- Cursor membaca detail satu per satu karena jumlah akses tiap produk bisa berbeda.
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
        -- Ambil akses yang masih bebas, mulai dari ID terkecil. Jika pembeli memesan
        -- dua unit, ROW_COUNT harus dua. Kekurangan satu kode membatalkan seluruh nota.
        UPDATE stok_digital SET iddetail_penjualan=v_detail
            WHERE idbarang=v_barang AND iddetail_penjualan IS NULL ORDER BY idakses LIMIT v_jumlah;
        IF ROW_COUNT()<>v_jumlah THEN
            SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='Akses digital belum mencukupi. Seluruh nota dibatalkan.';
        END IF;
    END LOOP;
    CLOSE baris;
END$$

-- 6. Kasir langsung membuat nota tanpa membuat pesanan web.
-- Untuk kasir, p_aktif dan p_persen harus NULL agar tarif bawaan toko dipakai.
-- Hanya pengelola yang boleh mengirim p_aktif = 0 untuk mematikan margin.
-- sp_catat_penjualan di 03_objek_sql.sql memeriksa peran, menulis penjualan
-- beserta detail dan mengalokasikan akses. Laravel menerima nomor nota.
CREATE PROCEDURE sp_nota_manual(
    IN p_petugas INT, IN p_items JSON, IN p_aktif TINYINT, IN p_persen DECIMAL(5,2)
)
BEGIN
    DECLARE v_nota INT;
    CALL sp_catat_penjualan(p_petugas,p_items,p_aktif,p_persen,v_nota);
    SELECT v_nota AS idpenjualan;
END$$

-- 7. Pembayaran web mengubah tagihan yang sudah disetujui menjadi nota penjualan.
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

    -- Kunci pesanan berdasarkan token agar dua permintaan bayar diproses bergiliran.
    -- Jika pesanan sudah terhubung ke akun, ID pembeli harus sama dengan pemiliknya.
    -- Operator <=> tetap memberi hasil pasti ketika ID dari sesi tamu bernilai NULL.
    SELECT idpesanan,idpembeli,versi,status,margin_aktif,margin_persen,total
      INTO v_id,v_pemilik,v_versi,v_status,v_aktif,v_persen,v_total
      FROM pesanan WHERE token=p_token FOR UPDATE;
    IF v_id IS NULL OR (v_pemilik IS NOT NULL AND NOT (v_pemilik <=> p_pembeli)) THEN
        SIGNAL SQLSTATE '45004' SET MESSAGE_TEXT='Pesanan tidak ditemukan.';
    END IF;
    -- Permintaan ulang untuk pesanan lunas selesai di sini. Nota, mutasi stok dan
    -- akses hanya dibuat sekali meski pembeli menekan tombol bayar dua kali.
    IF v_status='lunas' THEN LEAVE bayar; END IF;
    IF p_versi IS NULL OR v_versi<>p_versi THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Total pesanan telah berubah. Periksa kembali sebelum membayar.';
    END IF;
    -- Nota web dicatat atas nama pengelola. Daftar produk dan jumlah diambil
    -- dari pesanan tersimpan, lalu diproses dengan prosedur penjualan yang sama.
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
    -- Setelah semua cocok, hubungkan pesanan dengan nota untuk membuka struk.
    UPDATE pesanan SET status='lunas',idpenjualan=v_nota,dibayar_pada=NOW() WHERE idpesanan=v_id;
END$$
DELIMITER ;
