# Basis data Rasentra

Seluruh **19 tabel** menggunakan InnoDB. Hubungan toko dan pemasok dipisahkan. `toko` menunjukkan penjual yang tampil di marketplace, sementara `vendor` memasok unit yang dicatat saat pengadaan.

## Pemetaan ERD praktikum

| Kelompok | Tabel | Aturan |
|---|---|---|
| Master | `role`, `user`, `vendor`, `satuan`, `barang`, `margin_penjualan` | Satu produk milik satu toko. Satu pengguna memiliki satu peran. Setiap perubahan tarif bawaan menambah baris kebijakan. |
| Pengadaan | `pengadaan`, `detail_pengadaan` | Satu pengadaan ke satu vendor dapat berisi beberapa produk. |
| Penerimaan | `penerimaan`, `detail_penerimaan` | Satu pengadaan diterima penuh satu kali. Status draf belum mengubah stok. |
| Penjualan | `penjualan`, `detail_penjualan` | Satu nota dapat memuat beberapa toko. Harga, nama produk dan nama toko disalin pada saat transaksi. |
| Retur | `retur`, `detail_retur` | Setiap baris mengacu pada detail penerimaan asal dan dibatasi oleh sisa penerimaan dan saldo. |
| Mutasi | `kartu_stok` | Jenis M, J, R menunjukkan penerimaan, penjualan dan retur. `idtransaksi` merujuk dokumen sesuai jenisnya. |
| Tambahan marketplace | `toko`, `pesanan`, `item_pesanan`, `stok_digital` | Memisahkan toko, tagihan sebelum pembayaran, rincian tagihan, dan unit akses yang dienkripsi. |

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
    user ||--o{ penjualan : petugas
    penjualan ||--|{ detail_penjualan : berisi
    toko ||--o{ detail_penjualan : menjual
    barang ||--o{ detail_penjualan : terjual
    barang ||--o{ stok_digital : menyediakan
    detail_penjualan |o--o{ stok_digital : mengambil
```

## Dari pesanan sampai struk

1. [View katalog](../database/sql/03_objek_sql.sql) membaca kebijakan dengan ID terbaru, termasuk saat statusnya 0. [View etalase](../database/sql/05_marketplace.sql) memakai nilai terkecil antara saldo stok dan jumlah akses yang belum terpakai.
2. Checkout memeriksa kembali ID, toko, jumlah dan harga di server. Harga dasar diambil dari `barang.harga`. Nilai tersebut merupakan harga dasar yang ditentukan penjual, sehingga bisa berbeda dengan harga beli pada pengadaan. Pesanan berstatus `menunggu` belum memesan unit stok secara eksklusif.
3. Perubahan margin per pesanan mengambil kunci `FOR UPDATE`, menghitung ulang seluruh baris dengan `fn_harga_jual` dan menaikkan versi tagihan. Pembayaran dari versi lama ditolak.
4. Saat pembayaran, [TradeService](../app/Services/TradeService.php) mengunci pesanan dan memanggil `sp_catat_penjualan`. Prosedur memproses produk menurut ID. [DigitalStock](../app/Services/DigitalStock.php) mengunci dan menautkan satu unit akses per unit terjual. Semuanya memakai satu transaksi database. Kesalahan di satu baris membatalkan seluruh nota. Permintaan pembayaran ulang atas pesanan lunas tidak membuat nota baru.
5. Untuk penjualan web, petugas pertama bertindak sebagai pencatat sistem. `pesanan.idpembeli` dapat kosong untuk tamu. Penautan setelah pembayaran memerlukan token struk dan akun dengan email yang sesuai. Nomor nota saja tidak memberi akses.
6. `sp_simpan_penjualan` merupakan pembungkus mandiri untuk latihan SQL. Gunakan halaman aplikasi untuk transaksi lengkap dengan pengiriman akses. Pemanggilan prosedur mandiri langsung di klien SQL hanya memproses nota dan kartu stok.

## Pemeriksaan di DBeaver

Jalankan setelah instalasi. Kueri berikut hanya membaca data.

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
