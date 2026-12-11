USE `rasentra-uas-pbd`;

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_simpan_retur$$
DROP PROCEDURE IF EXISTS sp_simpan_penjualan$$
DROP PROCEDURE IF EXISTS sp_catat_penjualan$$
DROP TRIGGER IF EXISTS trg_margin_tolak_ubah$$
DROP TRIGGER IF EXISTS trg_margin_tolak_hapus$$
DROP PROCEDURE IF EXISTS sp_sahkan_penerimaan$$
DROP PROCEDURE IF EXISTS sp_simpan_penerimaan$$
DROP PROCEDURE IF EXISTS sp_simpan_pengadaan$$
DROP TRIGGER IF EXISTS trg_stok_penjualan$$
DROP TRIGGER IF EXISTS trg_stok_retur$$
DROP TRIGGER IF EXISTS trg_hitung_detail_penjualan$$
DROP TRIGGER IF EXISTS trg_hitung_detail_pengadaan$$
DROP TRIGGER IF EXISTS trg_penerimaan_disahkan$$
DROP TRIGGER IF EXISTS trg_penerimaan_mulai_draft$$
DROP TRIGGER IF EXISTS trg_detail_penerimaan_tambah$$
DROP TRIGGER IF EXISTS trg_detail_penerimaan_ubah$$
DROP TRIGGER IF EXISTS trg_detail_penerimaan_hapus$$
DROP PROCEDURE IF EXISTS sp_baca_saldo_stok$$
DROP VIEW IF EXISTS vw_katalog_barang$$
DROP FUNCTION IF EXISTS fn_subtotal_barang$$
DROP FUNCTION IF EXISTS fn_harga_jual$$

-- Kita pakai BIGINT saat menghitung nilai, lalu periksa batas kolom INT
-- sebelum menyimpan subtotal atau total nota.
CREATE FUNCTION fn_subtotal_barang(p_harga_satuan INT, p_jumlah INT)
RETURNS BIGINT
DETERMINISTIC
NO SQL
RETURN CAST(p_harga_satuan AS SIGNED) * p_jumlah$$

-- Satu aturan untuk katalog maupun nota. Bulatkan sekali per unit, baru kalikan jumlah.
CREATE FUNCTION fn_harga_jual(p_dasar INT, p_aktif TINYINT, p_persen DECIMAL(5,2))
RETURNS BIGINT
DETERMINISTIC
NO SQL
BEGIN
    IF p_dasar IS NULL OR p_dasar < 0 OR p_aktif IS NULL OR p_aktif NOT IN (0, 1)
        OR p_persen IS NULL OR p_persen NOT BETWEEN 0 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Harga dasar, status atau persentase margin tidak valid.';
    END IF;
    RETURN IF(p_aktif = 1, ROUND(p_dasar * (100 + p_persen) / 100, 0), p_dasar);
END$$

-- Kita tambahkan kebijakan baru untuk setiap perubahan agar jejak pengaturan tetap utuh.
CREATE TRIGGER trg_margin_tolak_ubah BEFORE UPDATE ON margin_penjualan
FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tambahkan pengaturan margin baru untuk mengubah kebijakan.'$$

CREATE TRIGGER trg_margin_tolak_hapus BEFORE DELETE ON margin_penjualan
FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Riwayat margin tidak dapat dihapus.'$$

-- Ambil konfigurasi paling baru, termasuk ketika margin dinonaktifkan.
-- LEFT JOIN kartu stok menjaga produk baru tetap terlihat dengan stok nol.
CREATE VIEW vw_katalog_barang AS
SELECT b.idbarang, b.nama, b.jenis, b.deskripsi, b.pengiriman,
       t.idtoko, t.nama AS nama_toko, t.whatsapp,
       CASE b.jenis WHEN 'A' THEN 'AI'
                    WHEN 'D' THEN 'Desain'
                    WHEN 'P' THEN 'Produktivitas'
                    WHEN 'E' THEN 'Edukasi'
                    WHEN 'R' THEN 'Rapat' END AS kategori,
       b.idsatuan, s.nama_satuan, b.harga AS harga_dasar,
       m.status AS margin_aktif, m.persen AS margin_persen,
       CAST(IF(m.status = 1, ROUND(b.harga * (100 + m.persen) / 100, 0), b.harga) AS SIGNED) AS harga_jual,
       COALESCE(k.stock, 0) AS stok
FROM barang b
JOIN toko t ON t.idtoko = b.idtoko
JOIN satuan s ON s.idsatuan = b.idsatuan
JOIN margin_penjualan m ON m.idmargin_penjualan = (
    SELECT idmargin_penjualan FROM margin_penjualan ORDER BY idmargin_penjualan DESC LIMIT 1
)
LEFT JOIN kartu_stok k ON k.idkartu_stok = (
    SELECT idkartu_stok FROM kartu_stok
    WHERE idbarang = b.idbarang ORDER BY idkartu_stok DESC LIMIT 1
)
WHERE b.status = 1 AND s.status = 1$$

-- Nilai per baris dihitung saat data masuk. Prosedur mengakumulasi detail tersimpan.
CREATE TRIGGER trg_hitung_detail_pengadaan
BEFORE INSERT ON detail_pengadaan
FOR EACH ROW
BEGIN
    DECLARE nilai BIGINT;
    SET nilai = fn_subtotal_barang(NEW.harga_satuan, NEW.jumlah);
    IF nilai > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Subtotal pengadaan melebihi kapasitas nilai.';
    END IF;
    SET NEW.sub_total = nilai;
END$$

-- Kita wajib mulai dari draft supaya setiap stok masuk melewati trigger pengesahan.
CREATE TRIGGER trg_penerimaan_mulai_draft
BEFORE INSERT ON penerimaan
FOR EACH ROW
BEGIN
    IF NEW.status <> 'D' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan baru harus dimulai sebagai draft.';
    END IF;
END$$

-- Kunci nota induk pas detail disentuh. Kalau petugas lain sedang
-- mengesahkan nota, perubahan detail menunggu lalu membaca status terbaru.
CREATE TRIGGER trg_detail_penerimaan_tambah
BEFORE INSERT ON detail_penerimaan
FOR EACH ROW
BEGIN
    DECLARE nilai BIGINT;
    DECLARE status_nota CHAR(1) DEFAULT NULL;
    SELECT status INTO status_nota FROM penerimaan WHERE idpenerimaan = NEW.idpenerimaan FOR UPDATE;
    IF status_nota IS NULL OR status_nota <> 'D' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Detail hanya bisa ditambah ke penerimaan berstatus draft.';
    END IF;
    SET nilai = fn_subtotal_barang(NEW.harga_satuan_terima, NEW.jumlah_terima);
    IF nilai > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Subtotal penerimaan melebihi kapasitas nilai.';
    END IF;
    SET NEW.sub_total_terima = nilai;
END$$

CREATE TRIGGER trg_detail_penerimaan_ubah
BEFORE UPDATE ON detail_penerimaan
FOR EACH ROW
BEGIN
    DECLARE nilai BIGINT;
    DECLARE status_nota CHAR(1) DEFAULT NULL;
    SELECT status INTO status_nota FROM penerimaan WHERE idpenerimaan = OLD.idpenerimaan FOR UPDATE;
    IF status_nota IS NULL OR status_nota <> 'D' OR NEW.idpenerimaan <> OLD.idpenerimaan THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Detail hanya bisa diubah dalam draft penerimaan yang sama.';
    END IF;
    SET nilai = fn_subtotal_barang(NEW.harga_satuan_terima, NEW.jumlah_terima);
    IF nilai > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Subtotal penerimaan melebihi kapasitas nilai.';
    END IF;
    SET NEW.sub_total_terima = nilai;
END$$

CREATE TRIGGER trg_detail_penerimaan_hapus
BEFORE DELETE ON detail_penerimaan
FOR EACH ROW
BEGIN
    DECLARE status_nota CHAR(1) DEFAULT NULL;
    SELECT status INTO status_nota FROM penerimaan WHERE idpenerimaan = OLD.idpenerimaan FOR UPDATE;
    IF status_nota IS NULL OR status_nota <> 'D' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Detail penerimaan yang sudah sah tidak bisa dihapus.';
    END IF;
END$$

CREATE TRIGGER trg_penerimaan_disahkan
AFTER UPDATE ON penerimaan
FOR EACH ROW
BEGIN
    DECLARE selesai BOOLEAN DEFAULT FALSE;
    DECLARE barang_id INT;
    DECLARE jumlah_terima INT;
    DECLARE saldo_awal INT;
    DECLARE barang_terkunci INT;
    DECLARE detail CURSOR FOR
        SELECT d.barang_idbarang, d.jumlah_terima FROM detail_penerimaan d
        WHERE d.idpenerimaan = NEW.idpenerimaan
        ORDER BY d.barang_idbarang;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET selesai = TRUE;

    IF OLD.status = 'S' AND (
        NEW.status <> 'S' OR NEW.idpenerimaan <> OLD.idpenerimaan
        OR NEW.idpengadaan <> OLD.idpengadaan OR NEW.iduser <> OLD.iduser
        OR NEW.created_at <> OLD.created_at
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan yang sudah sah tidak bisa diubah.';
    END IF;

    IF OLD.status = 'D' AND NEW.status = 'S' THEN
        IF NEW.idpenerimaan > 2147483647 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ID penerimaan melebihi kapasitas referensi kartu stok.';
        END IF;
        IF NOT EXISTS (
            SELECT 1 FROM pengadaan p WHERE p.idpengadaan = NEW.idpengadaan AND p.status = 'P'
        ) OR NOT EXISTS (
            SELECT 1 FROM detail_pengadaan p WHERE p.idpengadaan = NEW.idpengadaan
        ) OR EXISTS (
            SELECT 1 FROM detail_pengadaan p
            LEFT JOIN detail_penerimaan d ON d.idpenerimaan = NEW.idpenerimaan AND d.barang_idbarang = p.idbarang
            WHERE p.idpengadaan = NEW.idpengadaan AND (d.iddetail_penerimaan IS NULL OR d.jumlah_terima <> p.jumlah)
        ) OR EXISTS (
            SELECT 1 FROM detail_penerimaan d
            LEFT JOIN detail_pengadaan p ON p.idpengadaan = NEW.idpengadaan AND p.idbarang = d.barang_idbarang
            WHERE d.idpenerimaan = NEW.idpenerimaan AND p.iddetail_pengadaan IS NULL
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan harus memuat semua barang dan jumlah yang dipesan.';
        END IF;

        -- Kita kunci barang dalam urutan ID yang sama dengan penjualan dan
        -- retur supaya saldo dibaca serta ditulis satu transaksi pada satu waktu.
        OPEN detail;
        stok_masuk: LOOP
            FETCH detail INTO barang_id, jumlah_terima;
            IF selesai THEN
                LEAVE stok_masuk;
            END IF;
            SELECT b.idbarang INTO barang_terkunci FROM barang b WHERE b.idbarang = barang_id FOR UPDATE;
            -- Kunci saldo terbaru setelah baris barang terkunci. Saldo awal barang baru adalah nol.
            SET saldo_awal = COALESCE((
                SELECT k.stock FROM kartu_stok k WHERE k.idbarang = barang_id
                ORDER BY k.idkartu_stok DESC LIMIT 1 FOR UPDATE
            ), 0);
            IF CAST(saldo_awal AS SIGNED) + jumlah_terima > 2147483647 THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Jumlah penerimaan melebihi kapasitas saldo barang.';
            END IF;
            -- Jenis M membuat idtransaksi dibaca sebagai idpenerimaan.
            INSERT INTO kartu_stok (jenis_transaksi, masuk, keluar, stock, idtransaksi, idbarang)
            VALUES ('M', jumlah_terima, 0, saldo_awal + jumlah_terima, NEW.idpenerimaan, barang_id);
        END LOOP;
        CLOSE detail;
        UPDATE pengadaan SET status = 'S' WHERE idpengadaan = NEW.idpengadaan;
    END IF;
END$$

-- Gunakan tarif yang sudah disimpan pada nota, termasuk jika nilainya dinonaktifkan.
CREATE TRIGGER trg_hitung_detail_penjualan
BEFORE INSERT ON detail_penjualan
FOR EACH ROW
BEGIN
    DECLARE aktif TINYINT;
    DECLARE persen_nota DECIMAL(5,2);
    DECLARE harga BIGINT;
    DECLARE nilai BIGINT;
    SELECT p.margin_aktif, p.margin_persen INTO aktif, persen_nota
    FROM penjualan p WHERE p.idpenjualan = NEW.penjualan_idpenjualan FOR SHARE;
    SET harga = fn_harga_jual(NEW.harga_dasar, aktif, persen_nota);
    IF harga > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Harga jual melebihi kapasitas nilai.';
    END IF;
    SET nilai = fn_subtotal_barang(harga, NEW.jumlah);
    IF nilai > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Subtotal penjualan melebihi kapasitas nilai.';
    END IF;
    SET NEW.harga_satuan = harga;
    SET NEW.subtotal = nilai;
END$$

-- J dan R mengurangi saldo setelah detail tersimpan. Kunci barang lebih dulu
-- agar setiap transaksi membaca saldo terbaru, termasuk saat stok habis.
CREATE TRIGGER trg_stok_penjualan
AFTER INSERT ON detail_penjualan
FOR EACH ROW
BEGIN
    DECLARE barang_terkunci INT;
    DECLARE saldo_awal INT;
    SELECT idbarang INTO barang_terkunci FROM barang WHERE idbarang = NEW.idbarang FOR UPDATE;
    -- Kunci saldo terbaru setelah baris barang terkunci. Saldo awal barang baru adalah nol.
    SET saldo_awal = COALESCE((
        SELECT k.stock FROM kartu_stok k WHERE k.idbarang = NEW.idbarang
        ORDER BY k.idkartu_stok DESC LIMIT 1 FOR UPDATE
    ), 0);
    IF NEW.jumlah > saldo_awal THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stok tidak cukup. Seluruh nota penjualan dibatalkan.';
    END IF;
    INSERT INTO kartu_stok (jenis_transaksi, masuk, keluar, stock, idtransaksi, idbarang)
    VALUES ('J', 0, NEW.jumlah, saldo_awal - NEW.jumlah, NEW.penjualan_idpenjualan, NEW.idbarang);
END$$

CREATE TRIGGER trg_stok_retur
AFTER INSERT ON detail_retur
FOR EACH ROW
BEGIN
    DECLARE barang_id INT DEFAULT NULL;
    DECLARE saldo_awal INT;
    IF NEW.idretur > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ID retur melebihi kapasitas referensi kartu stok.';
    END IF;
    SELECT b.idbarang INTO barang_id
    FROM detail_penerimaan d
    JOIN retur r ON r.idpenerimaan = d.idpenerimaan AND r.idretur = NEW.idretur
    JOIN barang b ON b.idbarang = d.barang_idbarang
    WHERE d.iddetail_penerimaan = NEW.iddetail_penerimaan FOR UPDATE OF b;
    IF barang_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Detail retur tidak sesuai dengan penerimaan asal.';
    END IF;
    -- Kunci saldo terbaru setelah baris barang terkunci. Saldo awal barang baru adalah nol.
    SET saldo_awal = COALESCE((
        SELECT k.stock FROM kartu_stok k WHERE k.idbarang = barang_id
        ORDER BY k.idkartu_stok DESC LIMIT 1 FOR UPDATE
    ), 0);
    IF NEW.jumlah > saldo_awal THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Jumlah retur melebihi stok yang tersedia.';
    END IF;
    INSERT INTO kartu_stok (jenis_transaksi, masuk, keluar, stock, idtransaksi, idbarang)
    VALUES ('R', 0, NEW.jumlah, saldo_awal - NEW.jumlah, NEW.idretur, barang_id);
END$$

CREATE PROCEDURE sp_simpan_pengadaan(IN p_iduser INT, IN p_idvendor INT, IN p_items JSON)
MODIFIES SQL DATA
BEGIN
    DECLARE pengadaan_id BIGINT;
    DECLARE jumlah_baris INT;
    DECLARE total_baris DECIMAL(24, 0);

    -- Kalau detail gagal, nota pengadaan ikut dibatalkan.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    IF p_items IS NULL OR JSON_TYPE(p_items) <> 'ARRAY' OR JSON_LENGTH(p_items) NOT BETWEEN 1 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pengadaan harus berisi 1 sampai 100 barang.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM user WHERE iduser = p_iduser AND idrole = 1)
        OR NOT EXISTS (SELECT 1 FROM vendor WHERE idvendor = p_idvendor AND status = 'A') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pengelola atau pemasok aktif tidak ditemukan.';
    END IF;

    SELECT COUNT(DISTINCT j.idbarang) INTO jumlah_baris
    FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
        idbarang BIGINT PATH '$.idbarang'
    )) j
    JOIN barang b ON b.idbarang = j.idbarang AND b.status = 1;
    IF jumlah_baris <> JSON_LENGTH(p_items) OR EXISTS (
        SELECT 1 FROM JSON_TABLE(p_items, '$[*]' COLUMNS (pos FOR ORDINALITY)) i
        WHERE COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].idbarang'))), '') <> 'INTEGER'
           OR COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].jumlah'))), '') <> 'INTEGER'
           OR COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].harga_satuan'))), '') <> 'INTEGER'
           OR JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].jumlah')) NOT BETWEEN 1 AND 2147483647
           OR JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].harga_satuan')) NOT BETWEEN 0 AND 2147483647
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Barang pengadaan harus aktif, unik, dan punya jumlah serta harga yang valid.';
    END IF;
    INSERT INTO pengadaan (user_iduser, status, vendor_idvendor)
    VALUES (p_iduser, 'P', p_idvendor);
    SET pengadaan_id = LAST_INSERT_ID();

    INSERT INTO detail_pengadaan (harga_satuan, jumlah, sub_total, idbarang, idpengadaan)
    SELECT j.harga_satuan, j.jumlah, 0, j.idbarang, pengadaan_id
    FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
        idbarang INT PATH '$.idbarang', jumlah INT PATH '$.jumlah', harga_satuan INT PATH '$.harga_satuan'
    )) j;
    SELECT SUM(sub_total) INTO total_baris FROM detail_pengadaan WHERE idpengadaan = pengadaan_id;
    IF total_baris > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Total pengadaan melebihi kapasitas nilai nota.';
    END IF;
    UPDATE pengadaan SET subtotal_nilai = total_baris, total_nilai = total_baris
    WHERE idpengadaan = pengadaan_id;
    COMMIT;
    SELECT pengadaan_id AS idpengadaan;
END$$

CREATE PROCEDURE sp_simpan_penerimaan(IN p_iduser INT, IN p_idpengadaan BIGINT, IN p_items JSON)
MODIFIES SQL DATA
BEGIN
    DECLARE penerimaan_id BIGINT;
    DECLARE status_pengadaan CHAR(1);
    DECLARE jumlah_baris INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    IF p_items IS NULL OR JSON_TYPE(p_items) <> 'ARRAY' OR JSON_LENGTH(p_items) NOT BETWEEN 1 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan harus berisi 1 sampai 100 barang.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM user WHERE iduser = p_iduser AND idrole = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Akses pengelola diperlukan.';
    END IF;

    -- Satu pengadaan hanya punya satu penerimaan. Kunci pesanan supaya
    -- dua petugas tidak membuat draft dari pengadaan yang sama.
    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET status_pengadaan = NULL;
        SELECT status INTO status_pengadaan FROM pengadaan WHERE idpengadaan = p_idpengadaan FOR UPDATE;
    END;
    IF status_pengadaan IS NULL OR status_pengadaan <> 'P' OR EXISTS (
        SELECT 1 FROM penerimaan WHERE idpengadaan = p_idpengadaan
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pengadaan tidak tersedia atau sudah mempunyai penerimaan.';
    END IF;

    SELECT COUNT(*) INTO jumlah_baris FROM detail_pengadaan WHERE idpengadaan = p_idpengadaan;
    IF jumlah_baris <> JSON_LENGTH(p_items) OR (
        SELECT COUNT(DISTINCT j.idbarang)
        FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
            idbarang BIGINT PATH '$.idbarang', jumlah BIGINT PATH '$.jumlah'
        )) j
        JOIN detail_pengadaan d ON d.idpengadaan = p_idpengadaan AND d.idbarang = j.idbarang AND d.jumlah = j.jumlah
    ) <> jumlah_baris OR EXISTS (
        SELECT 1 FROM JSON_TABLE(p_items, '$[*]' COLUMNS (pos FOR ORDINALITY)) i
        WHERE COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].idbarang'))), '') <> 'INTEGER'
           OR COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].jumlah'))), '') <> 'INTEGER'
           OR COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].harga_satuan'))), 'NULL') NOT IN ('INTEGER', 'NULL')
           OR (
               JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].harga_satuan'))) = 'INTEGER'
               AND JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].harga_satuan')) NOT BETWEEN 0 AND 2147483647
           )
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Daftar barang dan jumlah penerimaan harus sama dengan pengadaan.';
    END IF;

    -- Draft mencatat barang yang tiba. Saldo baru berubah saat draft disahkan.
    INSERT INTO penerimaan (status, idpengadaan, iduser)
    VALUES ('D', p_idpengadaan, p_iduser);
    SET penerimaan_id = LAST_INSERT_ID();

    INSERT INTO detail_penerimaan (idpenerimaan, barang_idbarang, jumlah_terima, harga_satuan_terima, sub_total_terima)
    SELECT penerimaan_id, j.idbarang, j.jumlah, COALESCE(j.harga_satuan, d.harga_satuan), 0
    FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
        idbarang INT PATH '$.idbarang', jumlah INT PATH '$.jumlah', harga_satuan INT PATH '$.harga_satuan'
    )) j
    JOIN detail_pengadaan d ON d.idpengadaan = p_idpengadaan AND d.idbarang = j.idbarang;

    COMMIT;
    SELECT penerimaan_id AS idpenerimaan;
END$$

CREATE PROCEDURE sp_sahkan_penerimaan(IN p_iduser INT, IN p_idpenerimaan BIGINT)
MODIFIES SQL DATA
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM user WHERE iduser = p_iduser AND idrole = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Akses pengelola diperlukan.';
    END IF;
    -- Pembaruan bersyarat hanya mengesahkan draft. Trigger menulis catatan
    -- masuk dalam transaksi yang sama dan kegagalan membatalkan pengesahan.
    UPDATE penerimaan SET status = 'S', iduser = p_iduser
    WHERE idpenerimaan = p_idpenerimaan AND status = 'D';
    IF ROW_COUNT() <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan tidak ditemukan atau sudah disahkan.';
    END IF;
    COMMIT;
    SELECT p_idpenerimaan AS idpenerimaan;
END$$

-- Pemanggil wajib membuka transaksi terlebih dahulu. Laravel menggabungkan
-- pencatatan nota dan pengiriman akses digital dalam satu transaksi yang sama.
CREATE PROCEDURE sp_catat_penjualan(
    IN p_iduser INT, IN p_items JSON, IN p_margin_aktif TINYINT,
    IN p_persen DECIMAL(5,2), OUT p_idpenjualan INT
)
MODIFIES SQL DATA
BEGIN
    DECLARE selesai BOOLEAN DEFAULT FALSE;
    DECLARE barang_id INT;
    DECLARE jumlah_item INT;
    DECLARE dasar_item INT;
    DECLARE nama_item VARCHAR(45);
    DECLARE toko_id INT;
    DECLARE toko_nama VARCHAR(100);
    DECLARE peran INT;
    DECLARE margin_id INT;
    DECLARE aktif_nota TINYINT;
    DECLARE persen_nota DECIMAL(5,2);
    DECLARE subtotal_nota BIGINT DEFAULT 0;
    DECLARE dasar_nota BIGINT DEFAULT 0;
    DECLARE daftar_barang CURSOR FOR
        SELECT j.idbarang, j.jumlah
        FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
            idbarang INT PATH '$.idbarang', jumlah INT PATH '$.jumlah'
        )) j ORDER BY j.idbarang;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET selesai = TRUE;

    SET p_idpenjualan = NULL;
    IF p_items IS NULL OR JSON_TYPE(p_items) <> 'ARRAY' OR JSON_LENGTH(p_items) NOT BETWEEN 1 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penjualan harus berisi 1 sampai 100 barang.';
    END IF;
    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET peran = NULL;
        SELECT idrole INTO peran FROM user WHERE iduser = p_iduser FOR SHARE;
    END;
    IF peran IS NULL OR peran NOT IN (1,4) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penjualan hanya dapat dicatat pengelola atau kasir.';
    END IF;
    IF peran = 4 AND (p_margin_aktif IS NOT NULL OR p_persen IS NOT NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Kasir hanya dapat memakai margin bawaan.';
    END IF;
    IF EXISTS (
        SELECT 1 FROM JSON_TABLE(p_items, '$[*]' COLUMNS (pos FOR ORDINALITY)) i
        WHERE COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].idbarang'))), '') <> 'INTEGER'
           OR COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].jumlah'))), '') <> 'INTEGER'
           OR JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].idbarang')) NOT BETWEEN 1 AND 2147483647
           OR JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].jumlah')) NOT BETWEEN 1 AND 2147483647
    ) OR (
        SELECT COUNT(DISTINCT j.idbarang)
        FROM JSON_TABLE(p_items, '$[*]' COLUMNS (idbarang INT PATH '$.idbarang')) j
    ) <> JSON_LENGTH(p_items) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Barang penjualan harus unik dan jumlahnya harus bilangan bulat positif.';
    END IF;

    -- Jika parameter kosong, gunakan nilai bawaan. Status 0 adalah pilihan yang sah.
    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET margin_id = NULL;
        SELECT idmargin_penjualan, COALESCE(p_margin_aktif, status), COALESCE(p_persen, persen)
        INTO margin_id, aktif_nota, persen_nota
        FROM margin_penjualan ORDER BY idmargin_penjualan DESC LIMIT 1 FOR SHARE;
    END;
    IF margin_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pengaturan awal margin belum tersedia.';
    END IF;
    IF aktif_nota NOT IN (0,1) OR persen_nota NOT BETWEEN 0 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Status margin harus 0 atau 1 dan persentase antara 0 dan 100.';
    END IF;

    INSERT INTO penjualan (iduser, idmargin_penjualan, margin_aktif, margin_persen)
    VALUES (p_iduser, margin_id, aktif_nota, persen_nota);
    SET p_idpenjualan = LAST_INSERT_ID();

    -- Urutkan ID lalu kunci produk supaya saldo terakhir tidak terjual dua kali.
    OPEN daftar_barang;
    jual_barang: LOOP
        FETCH daftar_barang INTO barang_id, jumlah_item;
        IF selesai THEN
            LEAVE jual_barang;
        END IF;
        BEGIN
            DECLARE CONTINUE HANDLER FOR NOT FOUND SET dasar_item = NULL;
            SELECT b.harga, b.nama, b.idtoko, t.nama
            INTO dasar_item, nama_item, toko_id, toko_nama
            FROM barang b
            JOIN toko t ON t.idtoko = b.idtoko
            JOIN satuan s ON s.idsatuan = b.idsatuan
            WHERE b.idbarang = barang_id AND b.status = 1 AND s.status = 1
              AND b.pengiriman <> 'konsultasi'
            FOR UPDATE OF b;
        END;
        IF dasar_item IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Produk tidak tersedia atau perlu konsultasi terlebih dahulu.';
        END IF;

        -- Perubahan nama, harga, dan persentase berikutnya tidak mengubah struk ini.
        INSERT INTO detail_penjualan (
            harga_satuan, jumlah, subtotal, penjualan_idpenjualan, idbarang,
            harga_dasar, nama_produk, idtoko, nama_toko
        ) VALUES (
            0, jumlah_item, 0, p_idpenjualan, barang_id,
            dasar_item, nama_item, toko_id, toko_nama
        );
    END LOOP;
    CLOSE daftar_barang;

    -- Trigger detail sudah membulatkan harga per unit dan menghitung subtotal baris.
    SELECT SUM(d.subtotal), SUM(CAST(d.harga_dasar AS SIGNED) * d.jumlah)
    INTO subtotal_nota, dasar_nota
    FROM detail_penjualan d WHERE d.penjualan_idpenjualan = p_idpenjualan;
    IF subtotal_nota > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Total penjualan melebihi kapasitas nilai nota.';
    END IF;
    UPDATE penjualan SET subtotal_nilai = subtotal_nota, total_nilai = subtotal_nota,
        total_dasar = dasar_nota, nilai_margin = subtotal_nota - dasar_nota
    WHERE idpenjualan = p_idpenjualan;

    -- Jika akses tidak cukup, pemanggil membatalkan nota beserta seluruh mutasi.
    CALL sp_alokasi_akses(p_idpenjualan);
END$$

-- Panggil prosedur ini dari panel petugas atau klien SQL untuk nota mandiri.
CREATE PROCEDURE sp_simpan_penjualan(
    IN p_iduser INT, IN p_items JSON, IN p_margin_aktif TINYINT, IN p_persen DECIMAL(5,2)
)
MODIFIES SQL DATA
BEGIN
    DECLARE penjualan_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_catat_penjualan(p_iduser, p_items, p_margin_aktif, p_persen, penjualan_id);
    COMMIT;
    SELECT penjualan_id AS idpenjualan;
END$$

CREATE PROCEDURE sp_simpan_retur(IN p_iduser INT, IN p_idpenerimaan BIGINT, IN p_items JSON)
MODIFIES SQL DATA
BEGIN
    DECLARE selesai BOOLEAN DEFAULT FALSE;
    DECLARE retur_id BIGINT;
    DECLARE status_penerimaan CHAR(1);
    DECLARE detail_id BIGINT;
    DECLARE jumlah_item INT;
    DECLARE jumlah_diterima INT;
    DECLARE alasan_retur VARCHAR(200);
    DECLARE jumlah_pernah_diretur BIGINT;
    DECLARE detail CURSOR FOR
        SELECT d.iddetail_penerimaan, d.jumlah_terima, j.jumlah, TRIM(j.alasan)
        FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
            iddetail_penerimaan BIGINT PATH '$.iddetail_penerimaan',
            jumlah INT PATH '$.jumlah', alasan VARCHAR(200) PATH '$.alasan'
        )) j
        JOIN detail_penerimaan d ON d.iddetail_penerimaan = j.iddetail_penerimaan
            AND d.idpenerimaan = p_idpenerimaan
        ORDER BY d.barang_idbarang;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET selesai = TRUE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    IF p_items IS NULL OR JSON_TYPE(p_items) <> 'ARRAY' OR JSON_LENGTH(p_items) NOT BETWEEN 1 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Retur harus berisi 1 sampai 100 barang.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM user WHERE iduser = p_iduser AND idrole = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Akses pengelola diperlukan.';
    END IF;
    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET status_penerimaan = NULL;
        SELECT status INTO status_penerimaan FROM penerimaan WHERE idpenerimaan = p_idpenerimaan FOR UPDATE;
    END;
    IF status_penerimaan IS NULL OR status_penerimaan <> 'S' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Retur hanya bisa dibuat dari penerimaan yang sudah sah.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM JSON_TABLE(p_items, '$[*]' COLUMNS (pos FOR ORDINALITY)) i
        WHERE COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].iddetail_penerimaan'))), '') <> 'INTEGER'
           OR COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].jumlah'))), '') <> 'INTEGER'
           OR JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].jumlah')) NOT BETWEEN 1 AND 2147483647
           OR COALESCE(JSON_TYPE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].alasan'))), '') <> 'STRING'
           OR CHAR_LENGTH(TRIM(JSON_UNQUOTE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].alasan'))))) NOT BETWEEN 1 AND 200
           OR CHAR_LENGTH(JSON_UNQUOTE(JSON_EXTRACT(p_items, CONCAT('$[', i.pos - 1, '].alasan')))) > 200
    ) OR (
        SELECT COUNT(DISTINCT d.iddetail_penerimaan)
        FROM JSON_TABLE(p_items, '$[*]' COLUMNS (id BIGINT PATH '$.iddetail_penerimaan')) j
        JOIN detail_penerimaan d ON d.iddetail_penerimaan = j.id AND d.idpenerimaan = p_idpenerimaan
    ) <> JSON_LENGTH(p_items) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Detail retur harus unik, berasal dari penerimaan ini, dan punya alasan serta jumlah valid.';
    END IF;

    INSERT INTO retur (idpenerimaan, iduser) VALUES (p_idpenerimaan, p_iduser);
    SET retur_id = LAST_INSERT_ID();
    OPEN detail;
    retur_barang: LOOP
        FETCH detail INTO detail_id, jumlah_diterima, jumlah_item, alasan_retur;
        IF selesai THEN
            LEAVE retur_barang;
        END IF;
        -- Penerimaan asal sudah dikunci. Trigger memeriksa saldo barang secara terpisah.
        SELECT COALESCE(SUM(d.jumlah), 0) INTO jumlah_pernah_diretur
        FROM detail_retur d WHERE d.iddetail_penerimaan = detail_id;
        IF jumlah_pernah_diretur + jumlah_item > jumlah_diterima THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Jumlah retur melebihi sisa penerimaan.';
        END IF;
        INSERT INTO detail_retur (jumlah, alasan, idretur, iddetail_penerimaan)
        VALUES (jumlah_item, alasan_retur, retur_id, detail_id);
    END LOOP;
    CLOSE detail;

    COMMIT;
    SELECT retur_id AS idretur;
END$$

DELIMITER ;
