# Basis data Rasentra

Rasentra memakai MySQL dan InnoDB. Skrip [01–07](../database/sql) mendefinisikan **19 tabel, 26 view, 11 stored procedure, 14 trigger, dan 2 function** setelah prosedur sementara untuk data demo dihapus. Laravel mengakses data bisnis melalui view dan stored procedure. Trigger menangani mutasi stok dan memanggil kedua function untuk perhitungan harga serta subtotal.

## Satu toko dan satu pengelola

[Skema](../database/sql/01_schema.sql) membatasi `toko.idtoko` ke 1 dan menghubungkan `toko.iduser` ke pemilik. Indeks unik `uk_satu_pengelola` menghasilkan 1 untuk pengelola dan `NULL` untuk peran lain. Dengan demikian, paling banyak satu akun dapat menjadi pengelola. Vendor adalah pemasok pengadaan tanpa akun panel.

| Pengguna | Masuk | Hak akses |
|---|---|---|
| Pengelola (1) | `/login` | Mengatur master barang, akses digital, pengadaan, penerimaan, retur, margin, pesanan web dan penjualan. |
| Kasir (4) | `/login` | Membuat penjualan langsung dan melihat nota manual miliknya. Harga dan margin mengikuti kebijakan toko. |
| Pembeli (3) | `/masuk` | Berbelanja dan membuka riwayat pembelian sendiri. |
| Tamu | Tanpa akun | Melihat katalog, membeli, menerima struk dan membuka akses melalui tautan pribadi. |

[Middleware panel](../app/Http/Middleware/EnsureStaff.php) memeriksa ulang peran lewat `vw_akun_panel` pada setiap permintaan. [Pengendali penjualan](../app/Http/Controllers/StaffController.php) membatasi nota kasir berdasarkan `iduser` dan memastikan `idpesanan IS NULL`. Prosedur pengadaan, penerimaan dan retur juga memeriksa peran pengelola di MySQL.

Untuk **database satu toko yang sudah berisi data**, buat cadangan, jalankan [upgrade 02](../database/upgrades/02_peran_kasir.sql), lalu muat ulang [03](../database/sql/03_objek_sql.sql), [06](../database/sql/06_web.sql) dan [07](../database/sql/07_panel.sql) berurutan. Upgrade memperbarui batasan peran dan menambahkan akun contoh jika belum ada kasir. Jangan mengulang pembuatan tabel atau pengisian stok demo pada database lama.

## Diagram phpMyAdmin

Di **rasentra-uas-pbd → Designer**, pilih diagram sesuai alur yang diperiksa. Diagram lengkap menampilkan 19 tabel dan dua view katalog. View lain untuk akses aplikasi dan laporan dapat diperiksa lewat metadata MySQL.

| Diagram | Isi |
|---|---|
| [Diagram lengkap](images/erd-lengkap.png) | Hubungan antartabel dan dua view katalog. |
| [01 – Margin dan transaksi](images/erd-margin.png) | Kebijakan harga, pesanan, dan nota. |
| [02 – Pengadaan, penerimaan dan retur](images/erd-pengadaan.png) | Alur barang dari pemasok sampai retur. |
| [03 – Toko dan pengiriman digital](images/erd-pengiriman.png) | Produk, pesanan, dan alokasi akses. |
| [04 – Katalog dan stok](images/erd-stok.png) | Kartu stok, stok digital, dan etalase. |
| [05 – View aplikasi](images/view-aplikasi.png) | Daftar view yang digunakan aplikasi, dikelompokkan per alur. |

[Impor tata letak Designer](phpmyadmin/rasentra-designer.sql) bersifat opsional. Skrip menulis ke `phpmyadmin.pma__pdf_pages` dan `phpmyadmin.pma__table_coords` serta menimpa posisi manual pada enam halaman bernama sama. Halaman **05 - View aplikasi** memisahkan 26 view dari diagram relasi utama.

## CUD master barang melalui view

[06_web.sql](../database/sql/06_web.sql) mendefinisikan `vw_data_barang` dari satu tabel dengan filter `idtoko=1` dan `WITH CHECK OPTION`. MySQL meneruskan perubahan ke `barang` dan menolak hasil yang melanggar filter toko. [StaffController](../app/Http/Controllers/StaffController.php) memisahkan tiga operasi.

- **Tambah** menjalankan `INSERT INTO vw_data_barang` untuk produk baru.
- **Ubah** memperbarui kolom yang berubah. Saat harga saja yang berubah, perintahnya `UPDATE vw_data_barang SET harga = ? WHERE idbarang = ? AND idtoko = 1`.
- **Hapus** menjalankan `DELETE FROM vw_data_barang` berdasarkan ID. Jika produk masih dirujuk transaksi, foreign key mencegah penghapusan. Pengelola dapat menonaktifkan produk.

Panel membaca daftar melalui `vw_master_barang`, termasuk barang nonaktif. Katalog publik memakai `vw_etalase`. Pemisahan ini memungkinkan pengelola mengubah harga tanpa memasukkan ulang data produk atau membuat mutasi stok.

## Pemetaan ERD praktikum

Header menyimpan satu dokumen. Setiap baris detail mengacu ke header dan mewakili satu barang. [Prosedur transaksi](../database/sql/03_objek_sql.sql) dan [prosedur web](../database/sql/06_web.sql) menyimpan dokumen beserta rinciannya dalam satu transaksi.

| Proses | Stored procedure | Header dan detail | Dampak |
|---|---|---|---|
| Pengadaan | `sp_simpan_pengadaan` | `pengadaan` + `detail_pengadaan` | Menyimpan pesanan ke vendor dan menjumlahkan subtotal detail. |
| Penerimaan | `sp_simpan_penerimaan` | `penerimaan` + `detail_penerimaan` | Membuat draf (D) untuk satu pengadaan. Stok bertambah ketika `sp_sahkan_penerimaan` mengubah D menjadi S. |
| Retur pemasok | `sp_simpan_retur` | `retur` + `detail_retur` | Memeriksa sisa jumlah yang boleh diretur dari penerimaan asal dan ketersediaan stok. |
| Checkout | `sp_buat_pesanan_web` | `pesanan` + `item_pesanan` | Menyimpan tagihan berstatus `menunggu` tanpa mencadangkan stok. |
| Penjualan | `sp_catat_penjualan` | `penjualan` + `detail_penjualan` | Mencatat nota, menjumlahkan detail, dan memanggil `sp_alokasi_akses` untuk menautkan unit digital ke detail nota. |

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
    user ||--o{ penjualan : mencatat
    penjualan ||--|{ detail_penjualan : berisi
    toko ||--o{ detail_penjualan : menjual
    barang ||--o{ detail_penjualan : terjual
    barang ||--o{ stok_digital : menyediakan
    detail_penjualan |o--o{ stok_digital : mengambil
```

## Mutasi stok oleh trigger

| Kode | Trigger | Peristiwa | Saldo baru per barang |
|---|---|---|---|
| M | `trg_penerimaan_disahkan` | Setelah status penerimaan berubah dari D ke S | Saldo sebelumnya + jumlah diterima |
| J | `trg_stok_penjualan` | Setelah detail penjualan ditambahkan | Saldo sebelumnya − jumlah terjual |
| R | `trg_stok_retur` | Setelah detail retur ditambahkan | Saldo sebelumnya − jumlah retur |

Ketiga trigger mengunci baris barang, membaca saldo terakhir langsung dengan `SELECT ... FOR UPDATE`, lalu menulis `kartu_stok`. Barang tanpa mutasi memiliki saldo awal nol. Saldo terkini adalah `stock` pada `idkartu_stok` terbesar untuk barang itu. Kunci unik `(jenis_transaksi, idtransaksi, idbarang)` mencegah pencatatan ganda.

`vw_etalase` menampilkan nilai terkecil dari saldo kartu dan jumlah unit `stok_digital` yang belum dialokasikan. Misalnya, saldo lima unit dan tiga kode siap kirim menghasilkan tiga unit yang bisa dibeli. Alokasi akses tidak mencatat mutasi J kedua.

## Cara kerja margin

1. Pengelola menyimpan kebijakan baru lewat `vw_data_margin_penjualan`. Katalog membaca baris `margin_penjualan` dengan ID terbaru, termasuk saat `status=0`. Dua trigger menolak perubahan dan penghapusan riwayat kebijakan.
2. Pengelola dapat mengganti margin satu nota atau satu pesanan yang masih menunggu. `sp_ubah_margin_pesanan` memperbarui header dan detail, lalu versi tagihan bertambah. Pembayaran dengan versi lama ditolak. Pada nota kasir, kedua parameter margin harus `NULL` agar MySQL mengambil bawaan. Nilai `0` berarti menonaktifkan margin dan hanya boleh dipilih pengelola.
3. `fn_harga_jual` dipanggil oleh trigger item pesanan dan detail penjualan. Harga aktif dibulatkan per unit dengan `ROUND(harga_dasar × (100 + persen) / 100)`. Saat nonaktif, harga jual sama dengan harga dasar. Katalog memakai ekspresi SQL bawaan yang setara. `fn_subtotal_barang` dipanggil trigger detail pengadaan, penerimaan dan penjualan untuk mengalikan harga satuan dengan jumlah.

Dua unit seharga dasar Rp90.000 dengan margin 10% menghasilkan total Rp198.000. Jika margin dimatikan, totalnya Rp180.000. Nota menyimpan tarif dan nominal saat transaksi. `nilai_margin` adalah selisih subtotal penjualan dan total harga dasar produk. Nilai ini belum memperhitungkan biaya operasional atau selisih harga pengadaan.

## Dari pesanan sampai struk

- **Penjualan kasir** langsung memanggil `sp_nota_manual` untuk membuat nota melalui `sp_catat_penjualan`. Jalur ini tidak membuat pesanan web. Untuk uji SQL mandiri, `sp_simpan_penjualan` membungkus proses yang sama dalam transaksi sendiri.
- **Pembayaran web** memakai `sp_bayar_pesanan` untuk mengunci pesanan, memeriksa pemilik dan versi, lalu membuat nota atas nama pengelola. Rincian serta total harus cocok dengan tagihan sebelum status menjadi `lunas`. Permintaan ulang atas pesanan lunas tidak membuat nota kedua.
- **Jika terjadi kegagalan**, [TradeService](../app/Services/TradeService.php) membatalkan transaksi. Contohnya, jika akses digital untuk barang kedua tidak cukup, nota, detail, mutasi dan alokasi barang pertama ikut dibatalkan.
- **Struk tamu** dapat dibuka dengan token pribadi. Untuk menyimpan transaksi ke riwayat, pembeli harus masuk dengan email yang sesuai dan menautkan struk tersebut.

## Pemeriksaan di DBeaver

Jalankan kueri baca berikut setelah instalasi. [Kueri demonstrasi](demo/demonstrasi.sql) tersedia untuk penelusuran transaksi.

```sql
USE `rasentra-uas-pbd`;

SELECT TABLE_NAME, IS_UPDATABLE, CHECK_OPTION
FROM information_schema.VIEWS
WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN ('vw_data_barang', 'vw_pembeli');

-- Audit trigger yang mencatat stok atau memanggil function buatan sendiri.
SELECT TRIGGER_NAME, ACTION_TIMING, EVENT_MANIPULATION, EVENT_OBJECT_TABLE,
       ACTION_STATEMENT
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = DATABASE()
  AND (ACTION_STATEMENT LIKE '%INSERT INTO kartu_stok%'
    OR ACTION_STATEMENT LIKE '%fn_harga_jual%'
    OR ACTION_STATEMENT LIKE '%fn_subtotal_barang%')
ORDER BY EVENT_OBJECT_TABLE, TRIGGER_NAME;

SELECT idbarang, nama, jenis_transaksi, idtransaksi, masuk, keluar, stock
FROM vw_kartu_stok ORDER BY idkartu_stok DESC LIMIT 20;

SELECT n.idpenjualan, n.username, n.margin_aktif, n.margin_persen,
       n.total_dasar, n.nilai_margin, n.total_nilai, d.jumlah_detail
FROM vw_nota_penjualan n
JOIN (SELECT idpenjualan, SUM(subtotal) AS jumlah_detail
      FROM vw_baris_nota GROUP BY idpenjualan) d USING (idpenjualan)
ORDER BY n.idpenjualan DESC LIMIT 10;
```

Untuk demo, bandingkan kartu stok sebelum dan sesudah pengesahan penerimaan, lalu buat nota kasir. Mutasi M baru muncul setelah pengesahan dan mutasi J muncul saat nota berhasil disimpan. Cocokkan `idtransaksi` pada J dengan `idpenjualan` di nota.
