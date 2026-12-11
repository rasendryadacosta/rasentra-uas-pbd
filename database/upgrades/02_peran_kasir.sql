-- Untuk database satu toko yang sudah berisi data, jalankan sekali sebelum
-- memuat ulang 03_objek_sql.sql, 06_web.sql dan 07_panel.sql, sesuai README.
-- Akun demo bisa diganti sandinya tanpa ditimpa jika skrip dijalankan ulang.
USE `rasentra-uas-pbd`;
DELIMITER $$
DROP PROCEDURE IF EXISTS sp_pasang_peran_kasir$$
CREATE PROCEDURE sp_pasang_peran_kasir()
BEGIN
    -- Hentikan proses bila ID 4, nama peran, atau identitas akun contoh bentrok
    -- dengan data yang sudah ada. Akun lama tidak diubah menjadi kasir.
    IF EXISTS (SELECT 1 FROM role WHERE (idrole=4 AND nama_role<>'Kasir')
        OR (nama_role='Kasir' AND idrole<>4)) OR EXISTS (
        SELECT 1 FROM user WHERE (username='kasir' OR email='kasir@rasentra.example')
            AND (idrole<>4 OR username<>'kasir')
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Periksa akun atau peran yang bentrok dengan akun contoh kasir.';
    END IF;
    -- CHECK menerima pengelola (1), pembeli (3), dan kasir (4). Indeks unik
    -- untuk satu pengelola tetap berlaku. Middleware membatasi kasir ke penjualan.
    ALTER TABLE user DROP CHECK ck_peran_rasentra,
        ADD CONSTRAINT ck_peran_rasentra CHECK (idrole IN (1,3,4));
    -- Buat peran lebih dulu karena user.idrole adalah foreign key ke role.idrole.
    -- WHERE NOT EXISTS mencegah duplikasi peran dan akun saat migrasi diulang.
    INSERT INTO role (idrole,nama_role)
        SELECT 4,'Kasir' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM role WHERE idrole=4);
    INSERT INTO user (username,password,idrole,email)
        SELECT 'kasir','$2y$12$x.nT5DVxhxZH6Nz0do9RDeCtw.Ts9NKaFqGxEFELNVQSLX.ayMz4W',4,'kasir@rasentra.example'
        FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM user WHERE idrole=4);
END$$
DELIMITER ;
CALL sp_pasang_peran_kasir();
-- Hanya prosedur migrasi yang dihapus. Peran dan akun kasir tetap tersimpan.
DROP PROCEDURE sp_pasang_peran_kasir;
