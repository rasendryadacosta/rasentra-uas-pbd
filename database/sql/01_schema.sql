-- Kita buat skema khusus UAS supaya praktik MySQL 8.0 terpisah dari data UTS.
-- Jalankan sekali pada skema UAS yang masih kosong.
CREATE DATABASE IF NOT EXISTS `rasentra-uas-pbd`
    CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE `rasentra-uas-pbd`;

-- InnoDB menjaga relasi lewat foreign key dan mendukung pembatalan transaksi (ROLLBACK).
-- Kita buat tabel induk lebih dulu. Misalnya, setiap user.idrole harus merujuk
-- ke satu role yang ada, sedangkan satu role bisa dipakai oleh banyak akun.
CREATE TABLE role (
    idrole INT AUTO_INCREMENT PRIMARY KEY,
    nama_role VARCHAR(100) NOT NULL,
    UNIQUE KEY uk_role_nama (nama_role)
) ENGINE=InnoDB;

-- iduser menunjukkan siapa yang melakukan transaksi. idrole menentukan haknya
-- di aplikasi. Kode 1 untuk pengelola, 3 untuk pembeli, dan 4 untuk kasir.
CREATE TABLE user (
    iduser INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(45) NOT NULL,
    password VARCHAR(100) NOT NULL,
    email VARCHAR(190) NULL,
    UNIQUE KEY uk_user_email (email),
    idrole INT NOT NULL,
    UNIQUE KEY uk_user_username (username),
    -- Indeks unik mengizinkan banyak NULL (pembeli dan kasir), tetapi hanya satu pengelola.
    UNIQUE KEY uk_satu_pengelola ((IF(idrole=1, 1, NULL))),
    CONSTRAINT ck_peran_rasentra CHECK (idrole IN (1,3,4)),
    CONSTRAINT fk_user_role FOREIGN KEY (idrole) REFERENCES role (idrole)
) ENGINE=InnoDB;

-- Banyak barang dapat memakai satuan yang sama, misalnya Paket atau Lisensi.
CREATE TABLE satuan (
    idsatuan INT AUTO_INCREMENT PRIMARY KEY,
    nama_satuan VARCHAR(45) NOT NULL,
    status TINYINT NOT NULL DEFAULT 1,
    UNIQUE KEY uk_satuan_nama (nama_satuan),
    CONSTRAINT ck_satuan_status CHECK (status IN (0, 1))
) ENGINE=InnoDB;

-- CHECK membatasi idtoko ke angka 1. Karena idtoko juga primary key,
-- baris toko kedua akan ditolak meskipun namanya berbeda.
CREATE TABLE toko (
    idtoko INT NOT NULL DEFAULT 1 PRIMARY KEY,
    CONSTRAINT ck_toko_tunggal CHECK (idtoko=1),
    nama VARCHAR(100) NOT NULL,
    iduser INT NOT NULL,
    whatsapp VARCHAR(20) NULL,
    UNIQUE KEY uk_toko_nama (nama),
    UNIQUE KEY uk_toko_pemilik (iduser),
    CONSTRAINT fk_toko_user FOREIGN KEY (iduser) REFERENCES user (iduser)
) ENGINE=InnoDB;

-- Harga di master barang adalah harga dasar per unit. Perubahan harga cukup
-- memperbarui kolom harga pada ID yang sama agar relasi ke transaksi tetap utuh.
-- Status 0 menyembunyikan produk dari katalog tanpa menghapus riwayatnya.
CREATE TABLE barang (
    idbarang INT AUTO_INCREMENT PRIMARY KEY,
    jenis CHAR(1) NOT NULL,
    nama VARCHAR(45) NOT NULL,
    idsatuan INT NOT NULL,
    status TINYINT NOT NULL DEFAULT 1,
    harga INT NOT NULL DEFAULT 0,
    idtoko INT NOT NULL,
    deskripsi VARCHAR(500) NOT NULL DEFAULT '',
    pengiriman ENUM('akun','tautan','kode','konsultasi') NOT NULL DEFAULT 'kode',
    UNIQUE KEY uk_barang_nama (idtoko, nama),
    CONSTRAINT fk_barang_toko FOREIGN KEY (idtoko) REFERENCES toko (idtoko),
    KEY ix_barang_katalog (status, jenis, nama),
    CONSTRAINT fk_barang_satuan FOREIGN KEY (idsatuan) REFERENCES satuan (idsatuan),
    CONSTRAINT ck_barang_jenis CHECK (jenis IN ('A', 'D', 'P', 'E', 'R')),
    CONSTRAINT ck_barang_status CHECK (status IN (0, 1)),
    CONSTRAINT ck_barang_harga CHECK (harga >= 0)
) ENGINE=InnoDB;

-- Vendor adalah pemasok yang dipilih pada pengadaan. Data pemasok tidak
-- memberi hak masuk ke panel Rasentra. Hanya vendor aktif (A) yang bisa dipilih.
CREATE TABLE vendor (
    idvendor INT AUTO_INCREMENT PRIMARY KEY,
    nama_vendor VARCHAR(100) NOT NULL,
    badan_hukum CHAR(1) NULL,
    status CHAR(1) NOT NULL DEFAULT 'A',
    UNIQUE KEY uk_vendor_nama (nama_vendor),
    CONSTRAINT ck_vendor_status CHECK (status IN ('A', 'N'))
) ENGINE=InnoDB;

-- Setiap perubahan tarif menambah baris baru. Katalog memakai ID terbesar,
-- termasuk saat statusnya 0 sehingga harga jual kembali ke harga dasar.
-- iduser menyimpan siapa yang menetapkan kebijakan tersebut.
CREATE TABLE margin_penjualan (
    idmargin_penjualan INT AUTO_INCREMENT PRIMARY KEY,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    persen DECIMAL(5,2) NOT NULL,
    status TINYINT NOT NULL DEFAULT 1,
    iduser INT NOT NULL,
    updated_at TIMESTAMP NULL DEFAULT NULL,
    KEY ix_margin_aktif (status, idmargin_penjualan),
    CONSTRAINT fk_margin_user FOREIGN KEY (iduser) REFERENCES user (iduser),
    CONSTRAINT ck_margin_status CHECK (status IN (0, 1)),
    CONSTRAINT ck_margin_persen CHECK (persen BETWEEN 0 AND 100)
) ENGINE=InnoDB;

-- Satu pengadaan menyimpan pemasok, petugas, dan total untuk seluruh dokumen.
-- sp_simpan_pengadaan membuatnya berstatus P, lalu memakai ID yang baru
-- terbentuk untuk menyimpan setiap produk ke detail_pengadaan.
CREATE TABLE pengadaan (
    idpengadaan BIGINT AUTO_INCREMENT PRIMARY KEY,
    timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    user_iduser INT NOT NULL,
    status CHAR(1) NOT NULL DEFAULT 'D',
    vendor_idvendor INT NOT NULL,
    subtotal_nilai INT NOT NULL DEFAULT 0,
    ppn INT NOT NULL DEFAULT 0,
    total_nilai INT NOT NULL DEFAULT 0,
    CONSTRAINT fk_pengadaan_user FOREIGN KEY (user_iduser) REFERENCES user (iduser),
    CONSTRAINT fk_pengadaan_vendor FOREIGN KEY (vendor_idvendor) REFERENCES vendor (idvendor),
    CONSTRAINT ck_pengadaan_status CHECK (status IN ('D', 'P', 'S')),
    CONSTRAINT ck_pengadaan_nilai CHECK (subtotal_nilai >= 0 AND ppn >= 0 AND total_nilai >= 0)
) ENGINE=InnoDB;

-- Harga satuan di sini adalah harga beli dari vendor. Trigger menghitung
-- sub_total tiap baris agar prosedur dapat menjumlahkannya ke dokumen induk.
CREATE TABLE detail_pengadaan (
    iddetail_pengadaan BIGINT AUTO_INCREMENT PRIMARY KEY,
    harga_satuan INT NOT NULL,
    jumlah INT NOT NULL,
    sub_total INT NOT NULL,
    idbarang INT NOT NULL,
    -- MySQL mengharuskan tipe FK sama dengan PK BIGINT pengadaan.
    idpengadaan BIGINT NOT NULL,
    -- Satu produk punya satu baris dalam satu pesanan supaya jumlahnya mudah divalidasi saat penerimaan.
    UNIQUE KEY uk_detail_pengadaan_barang (idpengadaan, idbarang),
    CONSTRAINT fk_detail_pengadaan_barang FOREIGN KEY (idbarang) REFERENCES barang (idbarang),
    CONSTRAINT fk_detail_pengadaan_pengadaan FOREIGN KEY (idpengadaan) REFERENCES pengadaan (idpengadaan),
    CONSTRAINT ck_detail_pengadaan_nilai CHECK (jumlah > 0 AND harga_satuan >= 0 AND sub_total >= 0)
) ENGINE=InnoDB;

-- Draf penerimaan (D) belum menambah stok. Saat disahkan (S), trigger
-- memeriksa rincian dan mencatat barang masuk pada kartu stok.
CREATE TABLE penerimaan (
    idpenerimaan BIGINT AUTO_INCREMENT PRIMARY KEY,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status CHAR(1) NOT NULL DEFAULT 'D',
    idpengadaan BIGINT NOT NULL,
    iduser INT NOT NULL,
    -- Versi UAS memakai satu penerimaan penuh per pengadaan.
    UNIQUE KEY uk_penerimaan_pengadaan (idpengadaan),
    CONSTRAINT fk_penerimaan_pengadaan FOREIGN KEY (idpengadaan) REFERENCES pengadaan (idpengadaan),
    CONSTRAINT fk_penerimaan_user FOREIGN KEY (iduser) REFERENCES user (iduser),
    CONSTRAINT ck_penerimaan_status CHECK (status IN ('D', 'S'))
) ENGINE=InnoDB;

-- Pas penerimaan disahkan, trigger mencocokkan barang dan jumlah terima
-- dengan detail pengadaan. Baris penerimaan ini juga menjadi acuan retur.
CREATE TABLE detail_penerimaan (
    iddetail_penerimaan BIGINT AUTO_INCREMENT PRIMARY KEY,
    idpenerimaan BIGINT NOT NULL,
    barang_idbarang INT NOT NULL,
    jumlah_terima INT NOT NULL,
    harga_satuan_terima INT NOT NULL,
    sub_total_terima INT NOT NULL,
    UNIQUE KEY uk_detail_penerimaan_barang (idpenerimaan, barang_idbarang),
    CONSTRAINT fk_detail_penerimaan_penerimaan FOREIGN KEY (idpenerimaan) REFERENCES penerimaan (idpenerimaan),
    CONSTRAINT fk_detail_penerimaan_barang FOREIGN KEY (barang_idbarang) REFERENCES barang (idbarang),
    CONSTRAINT ck_detail_penerimaan_nilai
        CHECK (jumlah_terima > 0 AND harga_satuan_terima >= 0 AND sub_total_terima >= 0)
) ENGINE=InnoDB;

-- iduser mencatat petugas yang membuat nota. Untuk pembelian web, identitas
-- pembeli terdaftar disimpan terpisah di pesanan.idpembeli pada skrip 05.
-- idmargin_penjualan merujuk kebijakan awal. margin_aktif dan margin_persen
-- merekam pilihan yang benar-benar dipakai untuk nota ini.
CREATE TABLE penjualan (
    idpenjualan INT AUTO_INCREMENT PRIMARY KEY,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    subtotal_nilai INT NOT NULL DEFAULT 0,
    ppn INT NOT NULL DEFAULT 0,
    total_nilai INT NOT NULL DEFAULT 0,
    iduser INT NOT NULL,
    idmargin_penjualan INT NOT NULL,
    margin_aktif TINYINT NOT NULL,
    margin_persen DECIMAL(5,2) NOT NULL,
    nilai_margin INT NOT NULL DEFAULT 0,
    total_dasar INT NOT NULL DEFAULT 0,
    -- Jika margin mati, tambahan wajib nol. Contoh dengan margin aktif 10%
    -- dan PPN nol, total dasar Rp90.000 ditambah Rp9.000 menghasilkan Rp99.000.
    CONSTRAINT ck_penjualan_margin CHECK (margin_aktif IN (0,1)
        AND margin_persen BETWEEN 0 AND 100 AND nilai_margin >= 0 AND total_dasar >= 0
        AND (margin_aktif = 1 OR nilai_margin = 0)
        AND subtotal_nilai = total_dasar + nilai_margin AND total_nilai = subtotal_nilai + ppn),
    CONSTRAINT fk_penjualan_user FOREIGN KEY (iduser) REFERENCES user (iduser),
    CONSTRAINT fk_penjualan_margin FOREIGN KEY (idmargin_penjualan) REFERENCES margin_penjualan (idmargin_penjualan),
    CONSTRAINT ck_penjualan_nilai CHECK (subtotal_nilai >= 0 AND ppn >= 0 AND total_nilai >= 0)
) ENGINE=InnoDB;

-- Satu nota bisa memuat beberapa produk. Nama dan harga saat transaksi ikut
-- disimpan agar struk lama tetap sama walau master barang kemudian berubah.
CREATE TABLE detail_penjualan (
    iddetail_penjualan BIGINT AUTO_INCREMENT PRIMARY KEY,
    harga_satuan INT NOT NULL,
    jumlah INT NOT NULL,
    subtotal INT NOT NULL,
    penjualan_idpenjualan INT NOT NULL,
    idbarang INT NOT NULL,
    harga_dasar INT NOT NULL,
    nama_produk VARCHAR(45) NOT NULL,
    idtoko INT NOT NULL,
    nama_toko VARCHAR(100) NOT NULL,
    CONSTRAINT fk_detail_penjualan_toko FOREIGN KEY (idtoko) REFERENCES toko (idtoko),
    CONSTRAINT ck_detail_penjualan_harga CHECK (harga_dasar BETWEEN 0 AND harga_satuan),
    UNIQUE KEY uk_detail_penjualan_barang (penjualan_idpenjualan, idbarang),
    CONSTRAINT fk_detail_penjualan_penjualan
        FOREIGN KEY (penjualan_idpenjualan) REFERENCES penjualan (idpenjualan),
    CONSTRAINT fk_detail_penjualan_barang FOREIGN KEY (idbarang) REFERENCES barang (idbarang),
    CONSTRAINT ck_detail_penjualan_nilai CHECK (jumlah > 0 AND harga_satuan >= 0 AND subtotal >= 0)
) ENGINE=InnoDB;

-- Retur ke vendor mengurangi persediaan. Induk retur merujuk satu penerimaan,
-- sedangkan tiap rincian menunjuk barang yang diterima pada dokumen tersebut.
CREATE TABLE retur (
    idretur BIGINT AUTO_INCREMENT PRIMARY KEY,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idpenerimaan BIGINT NOT NULL,
    iduser INT NOT NULL,
    CONSTRAINT fk_retur_penerimaan FOREIGN KEY (idpenerimaan) REFERENCES penerimaan (idpenerimaan),
    CONSTRAINT fk_retur_user FOREIGN KEY (iduser) REFERENCES user (iduser)
) ENGINE=InnoDB;

-- Kombinasi unik mencegah satu baris penerimaan ditulis dua kali dalam retur
-- yang sama. Prosedur memeriksa jumlah kumulatif jika ada retur sebelumnya.
CREATE TABLE detail_retur (
    iddetail_retur INT AUTO_INCREMENT PRIMARY KEY,
    jumlah INT NOT NULL,
    alasan VARCHAR(200) NOT NULL,
    idretur BIGINT NOT NULL,
    iddetail_penerimaan BIGINT NOT NULL,
    UNIQUE KEY uk_detail_retur_penerimaan (idretur, iddetail_penerimaan),
    CONSTRAINT fk_detail_retur_retur FOREIGN KEY (idretur) REFERENCES retur (idretur),
    CONSTRAINT fk_detail_retur_detail_penerimaan
        FOREIGN KEY (iddetail_penerimaan) REFERENCES detail_penerimaan (iddetail_penerimaan),
    CONSTRAINT ck_detail_retur_jumlah CHECK (jumlah > 0),
    CONSTRAINT ck_detail_retur_alasan CHECK (CHAR_LENGTH(TRIM(alasan)) > 0)
) ENGINE=InnoDB;

-- Satu baris mencatat satu mutasi. Trigger menghitung stock sebagai saldo
-- sebelumnya ditambah masuk dan dikurangi keluar. Saldo awal barang baru nol.
-- Untuk membaca saldo saat ini, ambil baris dengan idkartu_stok terbesar
-- per barang. Menjumlahkan kolom stock akan menghitung saldo lama berulang kali.
CREATE TABLE kartu_stok (
    idkartu_stok BIGINT AUTO_INCREMENT PRIMARY KEY,
    jenis_transaksi CHAR(1) NOT NULL,
    masuk INT NOT NULL DEFAULT 0,
    keluar INT NOT NULL DEFAULT 0,
    stock INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    -- Baca idtransaksi bersama jenis_transaksi. M merujuk idpenerimaan,
    -- J merujuk idpenjualan, dan R merujuk idretur.
    idtransaksi INT NOT NULL,
    idbarang INT NOT NULL,
    -- Pas dokumen diproses ulang, indeks unik mencegah mutasi ganda untuk barang yang sama.
    UNIQUE KEY uk_kartu_stok_asal (jenis_transaksi, idtransaksi, idbarang),
    KEY ix_kartu_stok_saldo (idbarang, idkartu_stok),
    CONSTRAINT fk_kartu_stok_barang FOREIGN KEY (idbarang) REFERENCES barang (idbarang),
    CONSTRAINT ck_kartu_stok_asal CHECK (idtransaksi > 0),
    CONSTRAINT ck_kartu_stok_saldo CHECK (stock >= 0),
    -- Penerimaan mencatat masuk, sedangkan penjualan dan retur vendor mencatat keluar.
    CONSTRAINT ck_kartu_stok_arah CHECK (
        (jenis_transaksi = 'M' AND masuk > 0 AND keluar = 0)
        OR (jenis_transaksi IN ('J', 'R') AND keluar > 0 AND masuk = 0)
    )
) ENGINE=InnoDB;
