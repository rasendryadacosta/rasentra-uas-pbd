-- 03 | Harga, persediaan, dan transaksi Rasentra
-- Cara menelusuri satu penjualan di file ini
-- 1. Cari sp_catat_penjualan untuk melihat pembuatan nota dan detailnya.
-- 2. Saat detail masuk, trg_hitung_detail_penjualan menentukan harga dan subtotal.
-- 3. Setelah detail tersimpan, trg_stok_penjualan mencatat saldo baru.
-- 4. sp_alokasi_akses di 06_web.sql memasangkan akses digital dengan detail nota.

-- Contoh satu barang dalam kartu stok
-- Diterima 2 unit (M) → terjual 1 (J) → dikembalikan ke pemasok 1 (R).
-- Jika saldo awal nol, urutan saldo setelah tiap mutasi adalah 2, 1, lalu 0.
USE `rasentra-uas-pbd`;

-- DELIMITER mengubah tanda akhir perintah di klien MySQL menjadi $$.
-- Dengan begitu, titik koma di dalam BEGIN dan END tetap menjadi bagian dari prosedur atau trigger.
DELIMITER $$

-- Lepas definisi lama agar skrip bisa dimuat ulang. Tabel transaksi dan isinya tetap ada.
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

-- 1. Fungsi untuk menghitung nilai uang
-- Trigger memanggil kedua fungsi di bawah. Laravel membaca view atau memanggil prosedur.
-- DETERMINISTIC berarti masukan yang sama memberi hasil yang sama. NO SQL berarti
-- fungsi ini cukup memakai parameternya tanpa membaca atau menulis tabel.
-- Perkalian memakai BIGINT agar trigger bisa memeriksa batas INT sebelum menyimpan hasil.
CREATE FUNCTION fn_subtotal_barang(p_harga_satuan INT, p_jumlah INT)
RETURNS BIGINT
DETERMINISTIC
NO SQL
RETURN CAST(p_harga_satuan AS SIGNED) * p_jumlah$$

-- Harga dasar Rp90.000 menjadi Rp99.000 jika tambahan 10% aktif, atau tetap Rp90.000 jika mati.
-- Pembulatan dilakukan per unit. Dengan tambahan 10%, dua unit seharga Rp44.545
-- menghasilkan 2 × Rp49.000 = Rp98.000 setelah harga satuannya dibulatkan.
CREATE FUNCTION fn_harga_jual(p_dasar INT, p_aktif TINYINT, p_persen DECIMAL(5,2))
RETURNS BIGINT
DETERMINISTIC
NO SQL
BEGIN
    IF p_dasar IS NULL OR p_dasar < 0 OR p_aktif IS NULL OR p_aktif NOT IN (0, 1)
        OR p_persen IS NULL OR p_persen NOT BETWEEN 0 AND 100 THEN
        -- SIGNAL menghentikan operasi dan mengirim alasan penolakan ke pemanggil.
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Harga dasar, status atau persentase margin tidak valid.';
    END IF;
    RETURN IF(p_aktif = 1, ROUND(p_dasar * (100 + p_persen) / 100, 0), p_dasar);
END$$

-- 2. Riwayat margin dan harga di katalog
-- Setiap perubahan tarif menambah satu baris. Dua trigger ini menolak perubahan
-- dan penghapusan kebijakan lama agar referensi pada nota tetap bisa ditelusuri.
CREATE TRIGGER trg_margin_tolak_ubah BEFORE UPDATE ON margin_penjualan
FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tambahkan pengaturan margin baru untuk mengubah kebijakan.'$$

CREATE TRIGGER trg_margin_tolak_hapus BEFORE DELETE ON margin_penjualan
FOR EACH ROW SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Riwayat margin tidak dapat dihapus.'$$

-- View menampilkan harga katalog dari kebijakan terbaru, termasuk saat statusnya 0.
-- Rumus pembulatannya sama dengan fungsi harga yang digunakan trigger pada nota.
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
-- Kolom stock sudah berisi saldo setelah suatu mutasi. Menjumlahkan seluruh stock
-- akan menghitung unit lama berulang kali. Ambil satu baris terakhir per barang.
-- LEFT JOIN dan COALESCE membuat produk tanpa riwayat tetap tampil dengan saldo 0.
LEFT JOIN kartu_stok k ON k.idkartu_stok = (
    SELECT idkartu_stok FROM kartu_stok
    WHERE idbarang = b.idbarang ORDER BY idkartu_stok DESC LIMIT 1
)
WHERE b.status = 1 AND s.status = 1$$

-- 3. Pengadaan dan penerimaan
-- Pengadaan adalah pesanan ke pemasok. Stok baru bertambah saat penerimaan disahkan.
-- BEFORE INSERT bisa mengisi NEW, yaitu baris yang akan disimpan. Dua unit dengan
-- harga beli Rp7.000 menghasilkan sub_total Rp14.000 pada detail pengadaan.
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

-- Penerimaan harus dimulai sebagai draf (D). Hanya perubahan D ke S yang menambah stok.
CREATE TRIGGER trg_penerimaan_mulai_draft
BEFORE INSERT ON penerimaan
FOR EACH ROW
BEGIN
    IF NEW.status <> 'D' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan baru harus dimulai sebagai draft.';
    END IF;
END$$

-- Kunci penerimaan induk selama detail ditambahkan. Bila pengesahan terjadi lebih dulu,
-- FOR UPDATE menunggu transaksi tersebut selesai lalu membaca status yang terakhir.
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

-- OLD menyimpan nilai sebelum perubahan dan NEW berisi nilai yang diajukan.
-- Jumlah atau harga boleh dikoreksi dalam draf yang sama. Subtotal ikut dihitung ulang.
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

-- Pada DELETE hanya ada OLD. ID induk diambil dari baris yang hendak dihapus.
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

-- Mutasi M untuk barang masuk
-- AFTER UPDATE dijalankan untuk setiap baris penerimaan yang diperbarui.
-- Jika validasi gagal, pengesahan dan mutasi di dalam transaksi ikut dibatalkan.
CREATE TRIGGER trg_penerimaan_disahkan
AFTER UPDATE ON penerimaan
FOR EACH ROW
BEGIN
    DECLARE selesai BOOLEAN DEFAULT FALSE;
    DECLARE barang_id INT;
    DECLARE jumlah_terima INT;
    DECLARE saldo_awal INT;
    DECLARE barang_terkunci INT;
    -- Satu penerimaan bisa memuat beberapa produk. CURSOR membaca satu detail per FETCH.
    -- Ketika baris habis, handler NOT FOUND menandai selesai agar perulangan berhenti.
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

    -- Memeriksa kedua status mencegah pencatatan ulang saat dokumen sudah sah.
    IF OLD.status = 'D' AND NEW.status = 'S' THEN
        IF NEW.idpenerimaan > 2147483647 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ID penerimaan melebihi kapasitas referensi kartu stok.';
        END IF;
        -- Penerimaan di Rasentra harus lengkap. Periksa dua arah agar barang yang kurang,
        -- jumlah yang berubah, dan barang tambahan di luar pengadaan semuanya terdeteksi.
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

        -- Kunci barang sesuai urutan ID yang juga dipakai pada penjualan dan retur.
        -- Urutan yang seragam mengurangi risiko dua transaksi saling menunggu kunci.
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
            -- Simpan saldo baru pada baris terpisah. Untuk M, idtransaksi menunjuk ke idpenerimaan.
            INSERT INTO kartu_stok (jenis_transaksi, masuk, keluar, stock, idtransaksi, idbarang)
            VALUES ('M', jumlah_terima, 0, saldo_awal + jumlah_terima, NEW.idpenerimaan, barang_id);
        END LOOP;
        CLOSE detail;
        UPDATE pengadaan SET status = 'S' WHERE idpengadaan = NEW.idpengadaan;
    END IF;
END$$

-- 4. Penjualan dan retur ke pemasok
-- Satu INSERT detail penjualan memicu dua langkah. BEFORE INSERT menetapkan
-- nilai uang menggunakan tarif pada nota. AFTER INSERT mencatat unit yang keluar.
CREATE TRIGGER trg_hitung_detail_penjualan
BEFORE INSERT ON detail_penjualan
FOR EACH ROW
BEGIN
    DECLARE aktif TINYINT;
    DECLARE persen_nota DECIMAL(5,2);
    DECLARE harga BIGINT;
    DECLARE nilai BIGINT;
    -- FOR SHARE menjaga tarif pada nota tetap sama selama detail ini diproses.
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
    -- Nilai 0 yang dikirim prosedur diganti sebelum baris masuk ke tabel.
    SET NEW.harga_satuan = harga;
    SET NEW.subtotal = nilai;
END$$

-- Mutasi J untuk barang terjual
-- NEW.jumlah adalah banyaknya unit pada satu baris produk. Menjual dua unit
-- sekaligus menghasilkan satu mutasi dengan keluar = 2 untuk produk tersebut.
CREATE TRIGGER trg_stok_penjualan
AFTER INSERT ON detail_penjualan
FOR EACH ROW
BEGIN
    DECLARE barang_terkunci INT;
    DECLARE saldo_awal INT;
    -- Dua pembeli bisa memilih unit terakhir. Kunci barang terlebih dahulu, lalu baca
    -- saldo terbarunya agar transaksi kedua tidak memakai saldo sebelum penjualan pertama.
    SELECT idbarang INTO barang_terkunci FROM barang WHERE idbarang = NEW.idbarang FOR UPDATE;
    SET saldo_awal = COALESCE((
        SELECT k.stock FROM kartu_stok k WHERE k.idbarang = NEW.idbarang
        ORDER BY k.idkartu_stok DESC LIMIT 1 FOR UPDATE
    ), 0);
    -- Jika saldo kurang, tolak detail ini. Transaksi pemanggil juga membatalkan
    -- nota induk, detail lain, dan mutasi yang sempat dibuat pada nota yang sama.
    IF NEW.jumlah > saldo_awal THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stok tidak cukup. Seluruh nota penjualan dibatalkan.';
    END IF;
    -- Untuk J, idtransaksi menunjuk ke nomor nota penjualan yang mengurangi saldo.
    INSERT INTO kartu_stok (jenis_transaksi, masuk, keluar, stock, idtransaksi, idbarang)
    VALUES ('J', 0, NEW.jumlah, saldo_awal - NEW.jumlah, NEW.penjualan_idpenjualan, NEW.idbarang);
END$$

-- Mutasi R untuk barang yang kembali ke pemasok
-- Retur ini mengurangi persediaan toko. Misalnya, saldo 1 menjadi 0 saat satu
-- unit dikembalikan. sp_simpan_retur memeriksa batas retur dari penerimaan asal.
CREATE TRIGGER trg_stok_retur
AFTER INSERT ON detail_retur
FOR EACH ROW
BEGIN
    DECLARE barang_id INT DEFAULT NULL;
    DECLARE saldo_awal INT;
    IF NEW.idretur > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'ID retur melebihi kapasitas referensi kartu stok.';
    END IF;
    -- Telusuri barang melalui detail penerimaan dan pastikan induknya cocok dengan retur.
    SELECT b.idbarang INTO barang_id
    FROM detail_penerimaan d
    JOIN retur r ON r.idpenerimaan = d.idpenerimaan AND r.idretur = NEW.idretur
    JOIN barang b ON b.idbarang = d.barang_idbarang
    WHERE d.iddetail_penerimaan = NEW.iddetail_penerimaan FOR UPDATE OF b;
    IF barang_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Detail retur tidak sesuai dengan penerimaan asal.';
    END IF;
    -- Pemeriksaan berikut memakai saldo saat ini karena sebagian barang bisa sudah terjual.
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

-- 5. Menyimpan pengadaan beserta detailnya
-- Contoh isi p_items dari formulir pengadaan untuk dua unit barang nomor 10
-- [{"idbarang":10,"jumlah":2,"harga_satuan":7000}]
-- Satu panggilan membuat satu pengadaan. Setiap elemen daftar menjadi satu detail.
CREATE PROCEDURE sp_simpan_pengadaan(IN p_iduser INT, IN p_idvendor INT, IN p_items JSON)
MODIFIES SQL DATA
BEGIN
    DECLARE pengadaan_id BIGINT;
    DECLARE jumlah_baris INT;
    DECLARE total_baris DECIMAL(24, 0);

    -- Jika ada kesalahan, ROLLBACK membatalkan seluruh perubahan sejak START TRANSACTION.
    -- RESIGNAL meneruskan pesan asli agar aplikasi bisa menjelaskan alasan kegagalan.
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

    -- JSON_TABLE mengubah daftar dari formulir menjadi baris. Jumlah ID unik yang
    -- cocok dengan barang aktif harus sama dengan panjang daftar agar tidak ada duplikat.
    SELECT COUNT(DISTINCT j.idbarang) INTO jumlah_baris
    FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
        idbarang BIGINT PATH '$.idbarang'
    )) j
    JOIN barang b ON b.idbarang = j.idbarang AND b.status = 1;
    -- FOR ORDINALITY mulai dari 1, sedangkan posisi elemen JSON mulai dari 0.
    -- Karena itu, elemen pertama diperiksa dengan indeks i.pos - 1.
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
    -- Simpan induk dulu. LAST_INSERT_ID() mengambil ID baru pada koneksi ini
    -- sehingga transaksi pengguna lain tidak bisa tertukar dengan pengadaan kita.
    INSERT INTO pengadaan (user_iduser, status, vendor_idvendor)
    VALUES (p_iduser, 'P', p_idvendor);
    SET pengadaan_id = LAST_INSERT_ID();

    -- Semua detail memakai pengadaan_id yang sama sebagai foreign key.
    -- Trigger mengganti sub_total awal 0 dengan harga beli dikalikan jumlah.
    INSERT INTO detail_pengadaan (harga_satuan, jumlah, sub_total, idbarang, idpengadaan)
    SELECT j.harga_satuan, j.jumlah, 0, j.idbarang, pengadaan_id
    FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
        idbarang INT PATH '$.idbarang', jumlah INT PATH '$.jumlah', harga_satuan INT PATH '$.harga_satuan'
    )) j;
    -- Jumlahkan subtotal detail yang benar-benar tersimpan untuk mendapatkan total induk.
    SELECT SUM(sub_total) INTO total_baris FROM detail_pengadaan WHERE idpengadaan = pengadaan_id;
    IF total_baris > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Total pengadaan melebihi kapasitas nilai nota.';
    END IF;
    UPDATE pengadaan SET subtotal_nilai = total_baris, total_nilai = total_baris
    WHERE idpengadaan = pengadaan_id;
    -- COMMIT menyimpan induk dan rincian bersama. ID hasil SELECT dipakai untuk membuka dokumen.
    COMMIT;
    SELECT pengadaan_id AS idpengadaan;
END$$

-- 6. Menerima dan mengesahkan pengadaan
-- Prosedur pertama menyimpan draf dan rinciannya. Prosedur kedua mengesahkan draf.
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

    -- Dengan READ COMMITTED, setiap SELECT biasa melihat perubahan transaksi lain
    -- yang sudah di-COMMIT sebelum SELECT itu dimulai.
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    IF p_items IS NULL OR JSON_TYPE(p_items) <> 'ARRAY' OR JSON_LENGTH(p_items) NOT BETWEEN 1 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan harus berisi 1 sampai 100 barang.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM user WHERE iduser = p_iduser AND idrole = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Akses pengelola diperlukan.';
    END IF;

    -- Jika dua permintaan membuat draf yang sama, permintaan kedua menunggu kunci
    -- pada pengadaan. Sesudah itu, pemeriksaan berikut menolak draf ganda.
    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET status_pengadaan = NULL;
        SELECT status INTO status_pengadaan FROM pengadaan WHERE idpengadaan = p_idpengadaan FOR UPDATE;
    END;
    IF status_pengadaan IS NULL OR status_pengadaan <> 'P' OR EXISTS (
        SELECT 1 FROM penerimaan WHERE idpengadaan = p_idpengadaan
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pengadaan tidak tersedia atau sudah mempunyai penerimaan.';
    END IF;

    -- Bandingkan jumlah baris, ID barang unik, dan kuantitasnya dengan pengadaan asal.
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

    -- Status D menyimpan draf. Pada tahap ini kartu stok belum berubah.
    INSERT INTO penerimaan (status, idpengadaan, iduser)
    VALUES ('D', p_idpengadaan, p_iduser);
    SET penerimaan_id = LAST_INSERT_ID();

    -- Pakai harga dari pengadaan bila harga terima tidak diisi. Hubungkan setiap
    -- baris ke penerimaan yang baru dibuat menggunakan penerimaan_id.
    INSERT INTO detail_penerimaan (idpenerimaan, barang_idbarang, jumlah_terima, harga_satuan_terima, sub_total_terima)
    SELECT penerimaan_id, j.idbarang, j.jumlah, COALESCE(j.harga_satuan, d.harga_satuan), 0
    FROM JSON_TABLE(p_items, '$[*]' COLUMNS (
        idbarang INT PATH '$.idbarang', jumlah INT PATH '$.jumlah', harga_satuan INT PATH '$.harga_satuan'
    )) j
    JOIN detail_pengadaan d ON d.idpengadaan = p_idpengadaan AND d.idbarang = j.idbarang;

    COMMIT;
    SELECT penerimaan_id AS idpenerimaan;
END$$

-- Pengesahan memicu trg_penerimaan_disahkan. Prosedur cukup mengubah status
-- karena trigger tersebut sudah mencatat semua mutasi M dan menyelesaikan pengadaan.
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
    -- Bila tidak ada satu pun draf yang cocok, tidak ada stok yang boleh ditambahkan lagi.
    IF ROW_COUNT() <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penerimaan tidak ditemukan atau sudah disahkan.';
    END IF;
    COMMIT;
    SELECT p_idpenerimaan AS idpenerimaan;
END$$

-- 7. Menyimpan penjualan dari kasir atau pembayaran web
-- Kedua jalur memakai prosedur ini. OUT p_idpenjualan mengembalikan nomor nota.
-- Pemanggil mengatur transaksi agar kegagalan pengiriman akses juga membatalkan penjualan.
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
    -- Ambil ID dan jumlah dari daftar belanja. Harga dasar dibaca dari master barang
    -- ketika produk dikunci, sehingga harga yang dikirim browser tidak dipakai.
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
    -- Periksa peran dari tabel user. ID 1 dan 4 di bawah adalah ID peran,
    -- bukan nomor akun petugas. Satu peran kasir bisa dimiliki beberapa akun.
    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET peran = NULL;
        SELECT idrole INTO peran FROM user WHERE iduser = p_iduser FOR SHARE;
    END;
    IF peran IS NULL OR peran NOT IN (1,4) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Penjualan hanya dapat dicatat pengelola atau kasir.';
    END IF;
    -- Kasir wajib mengirim NULL untuk kedua parameter margin. Mengirim p_margin_aktif = 0
    -- berarti meminta margin dimatikan. Prosedur menolak permintaan ini dari kasir.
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

    -- COALESCE memilih pengaturan terbaru hanya jika parameter bernilai NULL.
    -- Pengelola dapat memasukkan 0 untuk mematikan tambahan harga khusus nota ini.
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

    -- Salin kebijakan yang berlaku ke induk nota agar perubahan tarif berikutnya
    -- tidak mengubah nilai transaksi yang sudah tercatat.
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
        -- Handler di blok ini menangani produk yang tidak ditemukan secara terpisah
        -- dari kondisi akhir cursor. Layanan konsultasi diproses lewat WhatsApp.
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

        -- Simpan salinan nama dan harga dasar untuk struk. Trigger BEFORE INSERT mengisi
        -- harga_satuan dan subtotal, lalu trigger AFTER INSERT menulis mutasi J.
        INSERT INTO detail_penjualan (
            harga_satuan, jumlah, subtotal, penjualan_idpenjualan, idbarang,
            harga_dasar, nama_produk, idtoko, nama_toko
        ) VALUES (
            0, jumlah_item, 0, p_idpenjualan, barang_id,
            dasar_item, nama_item, toko_id, toko_nama
        );
    END LOOP;
    CLOSE daftar_barang;

    -- Setelah seluruh detail berhasil, bandingkan total harga jual dengan total dasar.
    -- Selisih ini adalah tambahan harga kotor sebelum memperhitungkan biaya lain.
    SELECT SUM(d.subtotal), SUM(CAST(d.harga_dasar AS SIGNED) * d.jumlah)
    INTO subtotal_nota, dasar_nota
    FROM detail_penjualan d WHERE d.penjualan_idpenjualan = p_idpenjualan;
    IF subtotal_nota > 2147483647 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Total penjualan melebihi kapasitas nilai nota.';
    END IF;
    UPDATE penjualan SET subtotal_nilai = subtotal_nota, total_nilai = subtotal_nota,
        total_dasar = dasar_nota, nilai_margin = subtotal_nota - dasar_nota
    WHERE idpenjualan = p_idpenjualan;

    -- Saldo kartu dan ketersediaan akses diperiksa terpisah. Jika dua unit laku
    -- tetapi hanya satu kode tersedia, pemanggil membatalkan seluruh nota.
    CALL sp_alokasi_akses(p_idpenjualan);
END$$

-- Untuk penjualan mandiri dari klien SQL, prosedur ini membuka dan menutup transaksinya.
-- Panel Laravel memakai sp_nota_manual di 06_web.sql karena TradeService membuka transaksi.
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

-- 8. Menyimpan retur beserta detailnya
-- Setiap baris retur harus mengacu ke detail dari penerimaan sah yang sama.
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
    -- Kunci penerimaan agar dua retur bersamaan tidak memakai sisa kuantitas yang sama.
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

    -- Buat satu induk retur. Tiap baris yang lolos pemeriksaan akan memakai retur_id ini.
    INSERT INTO retur (idpenerimaan, iduser) VALUES (p_idpenerimaan, p_iduser);
    SET retur_id = LAST_INSERT_ID();
    OPEN detail;
    retur_barang: LOOP
        FETCH detail INTO detail_id, jumlah_diterima, jumlah_item, alasan_retur;
        IF selesai THEN
            LEAVE retur_barang;
        END IF;
        -- Contoh penerimaan 5 unit dengan 2 unit sudah diretur. Dari dokumen ini tersisa
        -- maksimal 3 unit untuk diretur. Trigger juga memeriksa saldo aktual barang.
        SELECT COALESCE(SUM(d.jumlah), 0) INTO jumlah_pernah_diretur
        FROM detail_retur d WHERE d.iddetail_penerimaan = detail_id;
        IF jumlah_pernah_diretur + jumlah_item > jumlah_diterima THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Jumlah retur melebihi sisa penerimaan.';
        END IF;
        -- Penyimpanan detail otomatis memicu trg_stok_retur untuk mencatat mutasi R.
        INSERT INTO detail_retur (jumlah, alasan, idretur, iddetail_penerimaan)
        VALUES (jumlah_item, alasan_retur, retur_id, detail_id);
    END LOOP;
    CLOSE detail;

    COMMIT;
    SELECT retur_id AS idretur;
END$$

-- Kembalikan pemisah perintah ke titik koma untuk skrip selanjutnya.
DELIMITER ;
