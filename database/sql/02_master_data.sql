-- Hanya master fiktif. Stok demo masuk melalui pengadaan dan penerimaan di skrip 04.
USE `rasentra-uas-pbd`;
START TRANSACTION;

INSERT INTO role (idrole, nama_role) VALUES (1, 'Pengelola'), (3, 'Pembeli'), (4, 'Kasir');

-- Akun demo lokal memakai hash BCrypt. Ganti kredensial sebelum dipakai di luar latihan.
SET @demo_hash = '$2y$12$3WZbZv9y01KjsrSvPn1sGO2sU2zq6Bo5Fbm8pjgnxi4u01OTV/srG';
INSERT INTO user (iduser, username, password, idrole, email) VALUES
    (1, 'petugas', @demo_hash, 1, 'petugas@rasentra.example');
SET @demo_hash = NULL;
INSERT INTO user (username, password, idrole, email) VALUES
    ('kasir', '$2y$12$x.nT5DVxhxZH6Nz0do9RDeCtw.Ts9NKaFqGxEFELNVQSLX.ayMz4W', 4, 'kasir@rasentra.example');

-- Isi nomor WhatsApp toko yang benar sebelum menggunakan tautan konsultasi langsung.
INSERT INTO toko (idtoko, nama, iduser, whatsapp) VALUES
    (1, 'Rasentra', 1, NULL);

INSERT INTO satuan (idsatuan, nama_satuan, status) VALUES
    (1, 'Paket', 1), (2, 'Lisensi', 1), (3, 'Sesi', 1);
INSERT INTO vendor (idvendor, nama_vendor, badan_hukum, status) VALUES
    (1, 'PT Akses Digital Nusantara', 'P', 'A'),
    (2, 'CV Sarana Teknologi', 'C', 'A');

-- Nilai terbaru menentukan harga katalog. Penjualan menyimpan salinan keputusan per nota.
INSERT INTO margin_penjualan (idmargin_penjualan, persen, status, iduser) VALUES (1, 10.00, 1, 1);

INSERT INTO barang (idbarang, jenis, nama, idsatuan, status, harga, idtoko, pengiriman, deskripsi) VALUES
    (1, 'A', 'Langganan AI 30 Hari', 1, 1, 90000, 1, 'akun',
        'Akses personal selama 30 hari untuk menyusun ide, meringkas bacaan, dan meninjau tulisan. Data akun tersedia di struk setelah pembayaran.'),
    (2, 'D', 'Editing Premium 30 Hari', 1, 1, 44545, 1, 'tautan',
        'Paket editor video dengan templat dan ekspor premium selama 30 hari. Buka tautan aktivasi dari struk menggunakan akun pribadi.'),
    (3, 'R', 'Room Zoom', 3, 1, 25000, 1, 'konsultasi',
        'Sewa ruang rapat daring. Diskusikan tanggal, durasi, dan kapasitas peserta dengan Rasentra sebelum memesan.'),
    (4, 'P', 'Office Personal 1 Tahun', 2, 1, 180000, 1, 'kode',
        'Lisensi untuk menulis dokumen, mengolah data, dan membuat presentasi di satu perangkat selama satu tahun.'),
    (5, 'D', 'Desain Pro 30 Hari', 1, 1, 30000, 1, 'tautan',
        'Templat premium untuk poster, presentasi, dan konten media sosial. Tautan undangan berlaku untuk satu pengguna.'),
    (6, 'E', 'Kelas Bahasa 90 Hari', 1, 1, 75000, 1, 'kode',
        'Belajar mandiri selama tiga bulan dengan latihan percakapan dan kosakata. Gunakan kode pada struk untuk mulai belajar.'),
    (7, 'P', 'Cloud 100 GB 30 Hari', 1, 1, 20000, 1, 'tautan',
        'Tambahan ruang penyimpanan untuk dokumen, foto, dan cadangan berkas pribadi. Aktifkan melalui tautan pada struk.'),
    (8, 'A', 'Asisten Koding 30 Hari', 1, 1, 80000, 1, 'kode',
        'Bantuan menulis, menjelaskan, dan meninjau kode selama 30 hari. Satu kode berlaku untuk satu akun pengembang.'),
    (9, 'E', 'Kelas UI/UX 30 Hari', 1, 1, 50000, 1, 'akun',
        'Akses kelas mandiri dari riset pengguna hingga uji prototipe. Data masuk kelas tersedia setelah pembayaran.');

COMMIT;
