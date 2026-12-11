USE `rasentra-uas-pbd`;

-- Pesanan yang belum dibayar tidak mengubah kartu stok. Token acak pada URL
-- berfungsi sebagai bukti akses untuk tamu. Jaga kerahasiaannya seperti struk.
CREATE TABLE pesanan (
    idpesanan BIGINT AUTO_INCREMENT PRIMARY KEY,
    kode VARCHAR(24) NOT NULL UNIQUE,
    token CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
    idpembeli INT NULL,
    email VARCHAR(190) NOT NULL,
    status ENUM('menunggu','lunas') NOT NULL DEFAULT 'menunggu',
    versi INT UNSIGNED NOT NULL DEFAULT 1,
    margin_aktif TINYINT NOT NULL,
    margin_persen DECIMAL(5,2) NOT NULL,
    total_dasar BIGINT NOT NULL,
    total BIGINT NOT NULL,
    idpenjualan INT NULL UNIQUE,
    diubah_oleh INT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    dibayar_pada TIMESTAMP NULL,
    INDEX ix_riwayat (idpembeli, status, idpesanan),
    FOREIGN KEY (idpembeli) REFERENCES user(iduser),
    FOREIGN KEY (diubah_oleh) REFERENCES user(iduser),
    FOREIGN KEY (idpenjualan) REFERENCES penjualan(idpenjualan),
    CHECK (margin_aktif IN (0,1) AND margin_persen BETWEEN 0 AND 100),
    CHECK (total_dasar >= 0 AND total BETWEEN total_dasar AND 2147483647
        AND (margin_aktif = 1 OR total = total_dasar)),
    CHECK ((status='menunggu' AND idpenjualan IS NULL AND dibayar_pada IS NULL)
        OR (status='lunas' AND idpenjualan IS NOT NULL AND dibayar_pada IS NOT NULL))
) ENGINE=InnoDB;

CREATE TABLE item_pesanan (
    idpesanan BIGINT NOT NULL,
    idbarang INT NOT NULL,
    idtoko INT NOT NULL,
    nama_produk VARCHAR(45) NOT NULL,
    nama_toko VARCHAR(100) NOT NULL,
    harga_dasar INT NOT NULL,
    harga_satuan INT NOT NULL,
    jumlah INT NOT NULL,
    subtotal BIGINT GENERATED ALWAYS AS (CAST(harga_satuan AS SIGNED) * jumlah) STORED,
    PRIMARY KEY (idpesanan, idbarang),
    FOREIGN KEY (idpesanan) REFERENCES pesanan(idpesanan),
    FOREIGN KEY (idbarang) REFERENCES barang(idbarang),
    FOREIGN KEY (idtoko) REFERENCES toko(idtoko),
    CHECK (jumlah BETWEEN 1 AND 99 AND harga_dasar BETWEEN 0 AND harga_satuan)
) ENGINE=InnoDB;

-- Isi dienkripsi di Laravel. Sidik HMAC mencegah satu akses diunggah dua kali.
CREATE TABLE stok_digital (
    idakses BIGINT AUTO_INCREMENT PRIMARY KEY,
    idbarang INT NOT NULL,
    isi TEXT NOT NULL,
    sidik CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
    iddetail_penjualan BIGINT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX ix_akses_siap (idbarang, iddetail_penjualan, idakses),
    FOREIGN KEY (idbarang) REFERENCES barang(idbarang),
    FOREIGN KEY (iddetail_penjualan) REFERENCES detail_penjualan(iddetail_penjualan)
) ENGINE=InnoDB;

CREATE VIEW vw_etalase AS
SELECT v.idbarang, v.nama, v.nama_satuan, v.jenis, v.kategori, v.deskripsi,
       v.idtoko, v.nama_toko, v.whatsapp, v.pengiriman, v.harga_dasar, v.harga_jual,
       v.margin_aktif, v.margin_persen,
       LEAST(v.stok, (SELECT COUNT(*) FROM stok_digital d
           WHERE d.idbarang = v.idbarang AND d.iddetail_penjualan IS NULL)) AS stok
FROM vw_katalog_barang v;

DELIMITER $$
CREATE TRIGGER trg_jaga_nota_web BEFORE UPDATE ON pesanan FOR EACH ROW
BEGIN
    IF OLD.status = 'lunas' AND (
        NEW.status <> OLD.status OR NEW.total <> OLD.total OR NEW.total_dasar <> OLD.total_dasar
        OR NEW.margin_aktif <> OLD.margin_aktif OR NEW.margin_persen <> OLD.margin_persen
        OR NOT (NEW.idpenjualan <=> OLD.idpenjualan) OR NOT (NEW.dibayar_pada <=> OLD.dibayar_pada)
        OR NEW.email <> OLD.email OR NEW.token <> OLD.token OR NEW.kode <> OLD.kode
        OR (OLD.idpembeli IS NOT NULL AND NOT (NEW.idpembeli <=> OLD.idpembeli))
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pesanan lunas tidak dapat dihitung ulang.';
    END IF;
END$$
DELIMITER ;
