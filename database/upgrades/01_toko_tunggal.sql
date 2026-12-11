-- Hanya untuk instalasi Rasentra lama dengan dua toko contoh. Cadangkan database
-- beserta routine dan trigger, lalu jalankan saat tidak ada transaksi berjalan.
-- Instalasi baru menggunakan skrip 01 sampai 07 di database/sql.
-- Migrasi lama ini mendahului 02_peran_kasir.sql. Jangan jalankan setelah kasir dibuat.
USE `rasentra-uas-pbd`;
DELIMITER $$
DROP PROCEDURE IF EXISTS sp_migrasi_rasentra_tunggal$$
CREATE PROCEDURE sp_migrasi_rasentra_tunggal()
BEGIN
    DECLARE nomor VARCHAR(20);
    DECLARE cek_fk INT DEFAULT 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        SET SESSION FOREIGN_KEY_CHECKS=cek_fk;
        ROLLBACK;
        RESIGNAL;
    END;

    SET cek_fk=@@SESSION.FOREIGN_KEY_CHECKS;
    START TRANSACTION;
    -- Validasi pemilik dan peran lama sebelum mengubah data. Syarat berikut
    -- hanya cocok untuk skema lama dengan peran pengelola, penjual, dan pembeli.
    IF (SELECT COUNT(*) FROM user WHERE idrole = 1) <> 1
        OR NOT EXISTS (SELECT 1 FROM user WHERE iduser = 1 AND idrole = 1)
        OR EXISTS (SELECT 1 FROM user WHERE idrole NOT IN (1, 2, 3)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Periksa akun pengelola dan peran sebelum migrasi.';
    END IF;

    IF (SELECT COUNT(*) FROM toko) = 1
        AND EXISTS (SELECT 1 FROM toko WHERE idtoko = 1 AND iduser = 1)
        AND NOT EXISTS (SELECT 1 FROM user WHERE idrole = 2) THEN
        -- Jika data sudah tergabung, cukup pastikan batasan skema terpasang.
        COMMIT;
    ELSE
        -- Cocokkan ID, nama toko, dan akun dengan data contoh sebelum menghapus penjual lama.
        IF (SELECT COUNT(*) FROM toko) <> 2
            OR NOT EXISTS (SELECT 1 FROM toko WHERE idtoko=1 AND iduser=2 AND nama='Studio Digital')
            OR NOT EXISTS (SELECT 1 FROM toko WHERE idtoko=2 AND iduser=3 AND nama='Ruang Kreatif')
            OR (SELECT COUNT(*) FROM user WHERE idrole=2) <> 2
            OR NOT EXISTS (SELECT 1 FROM user WHERE idrole=2 AND iduser=2 AND username='studio' AND email='studio@rasentra.example')
            OR NOT EXISTS (SELECT 1 FROM user WHERE idrole=2 AND iduser=3 AND username='ruang' AND email='ruang@rasentra.example') THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Akun atau toko berbeda dari data demo. Periksa data sebelum menggabungkan.';
        END IF;
        IF EXISTS (SELECT 1 FROM barang GROUP BY nama HAVING COUNT(*) > 1)
            OR (SELECT COUNT(DISTINCT NULLIF(whatsapp, '')) FROM toko) > 1 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Samakan kontak dan bedakan nama produk yang kembar terlebih dahulu.';
        END IF;
        SELECT MAX(NULLIF(whatsapp, '')) INTO nomor FROM toko;
        -- Satukan produk di toko nomor 1 dengan mengubah foreign key toko.
        -- ID barang tetap sama sehingga riwayat persediaan masih bisa ditelusuri.
        UPDATE toko SET iduser=1, nama='Rasentra', whatsapp=nomor WHERE idtoko=1;
        UPDATE barang SET idtoko=1 WHERE idtoko=2;
        UPDATE barang SET deskripsi='Sewa ruang rapat daring. Diskusikan tanggal, durasi, dan kapasitas peserta dengan Rasentra sebelum memesan.'
        WHERE idbarang=3 AND deskripsi='Sewa ruang rapat daring. Diskusikan tanggal, durasi, dan kapasitas peserta dengan penjual sebelum memesan.';

        -- Identitas produk, nominal, akses dan nama toko pada struk lama tetap utuh.
        UPDATE item_pesanan i JOIN pesanan p ON p.idpesanan=i.idpesanan
            SET i.idtoko=1, i.nama_toko=IF(p.status='menunggu','Rasentra',i.nama_toko)
            WHERE i.idtoko=2 OR p.status='menunggu';
        UPDATE detail_penjualan SET idtoko=1 WHERE idtoko=2;
        -- Setelah referensi dipindahkan, hapus toko kedua dan akun penjual contoh.
        -- Akun pembeli tetap dipertahankan.
        DELETE FROM toko WHERE idtoko=2 AND iduser=3;
        DELETE FROM user WHERE idrole=2 AND iduser IN (2,3);
        DELETE FROM role WHERE idrole=2;
        UPDATE role SET nama_role='Pengelola' WHERE idrole=1;
        COMMIT;
    END IF;

    -- ALTER TABLE membuat commit implisit di MySQL. Tiap langkah dapat diulang.
    IF NOT EXISTS (SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
        WHERE CONSTRAINT_SCHEMA=DATABASE() AND TABLE_NAME='toko' AND CONSTRAINT_NAME='ck_toko_tunggal') THEN
        -- MySQL hanya mengizinkan pelepasan AUTO_INCREMENT pada PK yang dirujuk
        -- jika pemeriksaan FK untuk sesi ini dijeda selama ALTER. Tidak ada DML di sini.
        SET SESSION FOREIGN_KEY_CHECKS=0;
        ALTER TABLE toko MODIFY idtoko INT NOT NULL DEFAULT 1,
            ADD CONSTRAINT ck_toko_tunggal CHECK (idtoko=1);
        SET SESSION FOREIGN_KEY_CHECKS=cek_fk;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
        WHERE CONSTRAINT_SCHEMA=DATABASE() AND TABLE_NAME='user' AND CONSTRAINT_NAME='uk_satu_pengelola') THEN
        ALTER TABLE user ADD UNIQUE KEY uk_satu_pengelola ((IF(idrole=1, 1, NULL))),
            ADD CONSTRAINT ck_peran_rasentra CHECK (idrole IN (1,3));
    END IF;
END$$
DELIMITER ;
CALL sp_migrasi_rasentra_tunggal();
DROP PROCEDURE sp_migrasi_rasentra_tunggal;
