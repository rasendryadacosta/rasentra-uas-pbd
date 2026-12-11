# Basis data Rasentra

Seluruh **19 tabel** menggunakan InnoDB. `toko` berisi satu profil Rasentra dan nomor konsultasi. `vendor` menyimpan data pemasok untuk pengadaan. Pemasok tidak memiliki akun panel.

## Satu toko dan satu pengelola

- [Skema](../database/sql/01_schema.sql#L15-L51) membatasi ID toko ke 1 melalui `ck_toko_tunggal` dan primary key. Kolom `toko.iduser` merujuk ke akun pemilik.
- Akun pengelola memakai `idrole=1`, pembeli memakai `idrole=3`. Indeks unik `uk_satu_pengelola` menghasilkan 1 untuk pengelola dan NULL untuk pembeli. MySQL mengizinkan banyak nilai NULL dalam indeks unik. Hanya satu akun bisa memiliki peran pengelola.
- [Login pengelola](../app/Http/Controllers/StaffSessionController.php) dan [middleware](../app/Http/Middleware/EnsureStaff.php) memeriksa peran sekaligus kepemilikan toko. [Pendaftaran pembeli](../app/Http/Controllers/AccountController.php) selalu membuat akun pembeli. Tamu dapat membeli tanpa baris baru di `user`.
- [Skrip pembaruan](../database/upgrades/01_toko_tunggal.sql) mempertahankan ID produk, salinan nama toko saat transaksi lunas, isi stok terenkripsi, nominal, dan tautan struk lama. Barang baru otomatis masuk ke satu toko.

## Diagram phpMyAdmin

Buka **rasentra-uas-pbd → Designer**. Pilih halaman sesuai alur yang ingin diperiksa. Gambar di bawah bisa dibuka langsung tanpa menjalankan aplikasi.

| Halaman | Isi |
|---|---|
| [Diagram lengkap](images/erd-lengkap.png) | 19 tabel InnoDB dan 2 view. Pengadaan di kiri, pengguna dan produk di tengah, penjualan dan katalog di kanan. |
| [01 – Margin dan transaksi](images/erd-margin.png) | Pengaturan pengelola, pesanan, nota, dan harga per produk. |
| [02 – Pengadaan, penerimaan dan retur](images/erd-pengadaan.png) | Perjalanan stok dari vendor sampai retur. |
| [03 – Toko dan pengiriman digital](images/erd-pengiriman.png) | Pemilik toko, produk, pesanan, dan alokasi akses digital. |
| [04 – Katalog dan stok](images/erd-stok.png) | Harga dasar, kartu stok, stok digital, dan kedua view katalog. |

phpMyAdmin menyimpan posisi tabel terpisah dari skema aplikasi. Untuk memulihkan susunan ini pada instalasi lain, pastikan `phpmyadmin.pma__pdf_pages` dan `phpmyadmin.pma__table_coords` tersedia, lalu impor [rasentra-designer.sql](phpmyadmin/rasentra-designer.sql) dengan akun yang boleh menulis ke kedua tabel tersebut. Skrip opsional ini mengembalikan posisi objek pada lima halaman bernama sama, termasuk posisi yang sebelumnya dipindah manual. Nomor halaman dapat berbeda antarinstalasi.

## Cara kerja margin

[Sakelar Blade](../resources/views/staff/partials/margin.blade.php#L8-L14) mengirim `margin_aktif=1` saat dicentang. Saat dimatikan, kolom tersembunyi mengirim `0`. Persentase boleh tetap tersimpan, misalnya 10%, tetapi tambahan harga menjadi Rp0.

| Tindakan pengelola | Kode Laravel | Penyimpanan di MySQL |
|---|---|---|
| Menyimpan **Margin bawaan** | [StaffController::saveMargin](../app/Http/Controllers/StaffController.php#L221-L233) | Setiap perubahan menambah baris `margin_penjualan`. [Katalog](../database/sql/03_objek_sql.sql#L53-L70) membaca `status` dan `persen` dari ID terbaru, termasuk ketika statusnya 0. |
| Membuat **nota manual** | [StaffController::storeSale](../app/Http/Controllers/StaffController.php#L235-L257) | Pilihan **Margin untuk nota ini** berlaku untuk semua produk pada satu nota. Pengaturan bawaan tetap sama. |
| Memperbarui **pesanan web** | [TradeService::create dan reprice](../app/Services/TradeService.php#L67-L119) | Checkout menyalin tarif ke `pesanan.margin_aktif` dan `margin_persen`. Selama statusnya `menunggu`, pengelola bisa mengubah satu pesanan. Sistem menghitung ulang `item_pesanan.harga_satuan` dan `pesanan.total`, lalu menaikkan `versi`. |
| Menerima pembayaran | [TradeService::pay](../app/Services/TradeService.php#L121-L156) | [Prosedur penjualan](../database/sql/03_objek_sql.sql#L414-L429) memakai nilai transaksi. Nilai `0` mematikan margin meski bawaan aktif. Hanya `NULL` yang mengambil nilai bawaan melalui `COALESCE`. |

[Fungsi fn_harga_jual](../database/sql/03_objek_sql.sql#L32-L42) menghitung tambahan dari harga dasar produk (`barang.harga`). Jika aktif, MySQL membulatkan `harga_dasar × (100 + persen) / 100` ke rupiah terdekat per unit. Jika nonaktif, harga jual sama dengan harga dasar. Harga satuan kemudian dikalikan jumlah produk.

Contohnya, bila harga dasar Rp90.000 dan bawaan 10%, pembeli membayar Rp99.000. Jika pengelola mematikan margin hanya untuk pesanan itu lalu memilih **Perbarui tagihan**, totalnya menjadi Rp90.000. Pesanan baru tetap mengikuti bawaan 10%.

Untuk mengetahui tambahan yang benar-benar dikenakan pada nota lama, baca `penjualan.margin_aktif`, `margin_persen`, `total_dasar`, `nilai_margin`, dan `total_nilai`. [Nilai margin](../database/sql/03_objek_sql.sql#L459-L486) adalah selisih antara subtotal penjualan dan total harga dasar sebelum biaya operasional. Kolom `idmargin_penjualan` menunjuk kebijakan saat nota dicatat. Tarif pada nota dapat berbeda bila pengelola mengubahnya untuk satu transaksi.

## Pemetaan ERD praktikum

| Kelompok | Tabel | Aturan |
|---|---|---|
| Master | `role`, `user`, `vendor`, `satuan`, `barang`, `margin_penjualan` | Satu produk milik satu toko. Satu pengguna memiliki satu peran. Setiap perubahan tarif bawaan menambah baris kebijakan. |
| Pengadaan | `pengadaan`, `detail_pengadaan` | Satu pengadaan ke satu vendor dapat berisi beberapa produk. |
| Penerimaan | `penerimaan`, `detail_penerimaan` | Satu pengadaan diterima penuh satu kali. Status draf belum mengubah stok. |
| Penjualan | `penjualan`, `detail_penjualan` | Satu nota dapat memuat beberapa produk. Harga, nama produk dan nama toko disalin pada saat transaksi. |
| Retur | `retur`, `detail_retur` | Setiap baris mengacu pada detail penerimaan asal dan dibatasi oleh sisa penerimaan dan saldo. |
| Mutasi | `kartu_stok` | Jenis M, J, R menunjukkan penerimaan, penjualan dan retur. `idtransaksi` merujuk dokumen sesuai jenisnya. |
| Tambahan toko web | `toko`, `pesanan`, `item_pesanan`, `stok_digital` | Memisahkan toko, tagihan sebelum pembayaran, rincian tagihan, dan unit akses yang dienkripsi. |

```mermaid
erDiagram
    role ||--o{ user : menaungi
    user ||--o| toko : memiliki
    toko ||--o{ barang : menawarkan
    satuan ||--o{ barang : mengukur
    user ||--o{ margin_penjualan : menetapkan
    vendor ||--o{ pengadaan : memasok
    user ||--o{ pengadaan : mencatat
    pengadaan ||--|{ detail_pengadaan : berisi
    barang ||--o{ detail_pengadaan : dipesan
    pengadaan ||--o| penerimaan : diterima
    user ||--o{ penerimaan : memeriksa
    penerimaan ||--|{ detail_penerimaan : merinci
    barang ||--o{ detail_penerimaan : masuk
    penerimaan ||--o{ retur : memiliki
    user ||--o{ retur : memproses
    retur ||--|{ detail_retur : memuat
    detail_penerimaan ||--o{ detail_retur : dikembalikan
    barang ||--o{ kartu_stok : mutasi
    user |o--o{ pesanan : pembeli
    user |o--o{ pesanan : pengubah_margin
    pesanan ||--|{ item_pesanan : memuat
    barang ||--o{ item_pesanan : dipilih
    toko ||--o{ item_pesanan : menawarkan
    pesanan |o--o| penjualan : dibayar
    margin_penjualan ||--o{ penjualan : acuan
    user ||--o{ penjualan : pengelola
    penjualan ||--|{ detail_penjualan : berisi
    toko ||--o{ detail_penjualan : menjual
    barang ||--o{ detail_penjualan : terjual
    barang ||--o{ stok_digital : menyediakan
    detail_penjualan |o--o{ stok_digital : mengambil
```

## Dari pesanan sampai struk

1. [View katalog](../database/sql/03_objek_sql.sql) membaca kebijakan dengan ID terbaru, termasuk saat statusnya 0. [View etalase](../database/sql/05_toko_web.sql) memakai nilai terkecil antara saldo stok dan jumlah akses yang belum terpakai.
2. Checkout memeriksa kembali ID, toko, jumlah dan harga di server. Harga dasar diambil dari `barang.harga`. Nilai tersebut merupakan harga dasar yang ditentukan pengelola, sehingga bisa berbeda dengan harga beli pada pengadaan. Pesanan berstatus `menunggu` belum memesan unit stok secara eksklusif.
3. Perubahan margin per pesanan mengambil kunci `FOR UPDATE`, menghitung ulang seluruh baris dengan `fn_harga_jual` dan menaikkan versi tagihan. Pembayaran dari versi lama ditolak.
4. Saat pembayaran, [TradeService](../app/Services/TradeService.php) mengunci pesanan dan memanggil `sp_catat_penjualan`. Prosedur memproses produk menurut ID. [DigitalStock](../app/Services/DigitalStock.php) mengunci dan menautkan satu unit akses per unit terjual. Semuanya memakai satu transaksi database. Kesalahan di satu baris membatalkan seluruh nota. Permintaan pembayaran ulang atas pesanan lunas tidak membuat nota baru.
5. Untuk penjualan web, akun pemilik Rasentra menjadi pencatat transaksi. `pesanan.idpembeli` dapat kosong untuk tamu. Penautan setelah pembayaran memerlukan token struk dan akun dengan email yang sesuai. Nomor nota saja tidak memberi akses.
6. `sp_simpan_penjualan` merupakan pembungkus mandiri untuk latihan SQL. Gunakan halaman aplikasi untuk transaksi lengkap dengan pengiriman akses. Pemanggilan prosedur mandiri langsung di klien SQL hanya memproses nota dan kartu stok.

## Pemeriksaan di DBeaver

Jalankan setelah instalasi. Kueri berikut hanya membaca data. Untuk demo, buka [tujuh kueri siap pakai](demo/demonstrasi.sql).

```sql
USE `rasentra-uas-pbd`;

SELECT TABLE_TYPE, ENGINE, COUNT(*) AS jumlah
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = DATABASE()
GROUP BY TABLE_TYPE, ENGINE;

SELECT ROUTINE_TYPE, ROUTINE_NAME
FROM information_schema.ROUTINES
WHERE ROUTINE_SCHEMA = DATABASE()
ORDER BY ROUTINE_TYPE, ROUTINE_NAME;

SELECT TRIGGER_NAME, EVENT_MANIPULATION, EVENT_OBJECT_TABLE
FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = DATABASE();

SELECT nama_toko, nama, harga_dasar, margin_aktif, margin_persen, harga_jual, stok
FROM vw_etalase ORDER BY idbarang;

SELECT fn_harga_jual(90000, 1, 10) AS aktif,
       fn_harga_jual(90000, 0, 10) AS nonaktif,
       fn_harga_jual(90000, 1, 12.50) AS desimal;

SELECT p.idpenjualan, p.margin_aktif, p.margin_persen, p.total_dasar,
       p.nilai_margin, p.total_nilai, SUM(d.subtotal) AS jumlah_detail
FROM penjualan p
JOIN detail_penjualan d ON d.penjualan_idpenjualan = p.idpenjualan
GROUP BY p.idpenjualan ORDER BY p.idpenjualan DESC;

SELECT k.idbarang, b.nama, k.jenis_transaksi, k.idtransaksi,
       k.masuk, k.keluar, k.stock
FROM kartu_stok k JOIN barang b ON b.idbarang=k.idbarang
ORDER BY k.idkartu_stok DESC LIMIT 20;
```

Pada skema demo, pemeriksaan metadata menghasilkan 19 tabel InnoDB, 2 view, 8 trigger, 7 procedure dan 2 function. Hasil fungsi harga berturut-turut adalah 99000, 90000 dan 101250.
