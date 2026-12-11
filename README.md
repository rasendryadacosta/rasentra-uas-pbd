# Rasentra

**Toko Produk dan Layanan Digital Berbasis Web** · Proyek UAS Pemrograman Basis Data (Praktikum)

Shafrie Alvito Wimala Rasendrya · 434251142 · D4 Teknik Informatika, Universitas Airlangga

Rasentra adalah satu toko digital yang dikelola pemiliknya. Katalog, pembayaran simulasi, struk, dan pengiriman akses tersedia di web. Pembeli bisa mengambil akses tanpa menunggu balasan chat. Untuk layanan yang memerlukan penjadwalan seperti Room Zoom, tombol **Tanya jadwal** membuka draf WhatsApp.

![Katalog Rasentra dengan kategori, keranjang dan pembelian langsung](docs/images/home.png)

[Instalasi lokal](#instalasi-lokal) · [Akun demo](#akun-demo) · [Margin per transaksi](#margin-per-transaksi) · [Skema dan pengujian SQL](docs/DATABASE.md) · [Panduan demo](docs/DEMO.md) · [Persiapan presentasi PBD](docs/PRESENTASI.md)

## Cara kerja

| Pengguna | Yang bisa dilakukan |
|---|---|
| Tamu | Menelusuri katalog, memfilter kategori, membeli langsung, memakai keranjang, serta membuka struk privat dan akses digital. |
| Pembeli | Semua fitur tamu, ditambah riwayat pesanan milik sendiri. Struk tamu bisa disimpan dari tautan pesanan setelah masuk memakai email yang sesuai. |
| Kasir | Membuat nota penjualan langsung dan membuka nota sendiri. Harga mengikuti pengaturan pemilik. |
| Pengelola | Satu pemilik mengatur produk, harga, nomor WhatsApp, akses digital, pengadaan, penerimaan, retur, persediaan, penjualan manual, pesanan web, dan margin. |

**Beli sekarang** membawa satu paket langsung ke checkout tanpa menghapus isi keranjang. **Tambah ke keranjang** memungkinkan beberapa produk dibayar dalam satu nota. Saat pembayaran berhasil, setiap unit mendapat satu akses berupa data akun paket, kode lisensi, atau tautan aktivasi. Data akses dienkripsi di database dan disembunyikan saat struk dicetak.

<details>
<summary>Lihat tampilan ponsel dan panel pengelola</summary>

<img src="docs/images/mobile.png" alt="Katalog ponsel" width="300"> <img src="docs/images/detail.png" alt="Detail paket dan dua cara membeli" width="300">

![Ringkasan penjualan dan kontak WhatsApp toko](docs/images/owner.png)
</details>

## Margin per transaksi

[Diagram phpMyAdmin](docs/DATABASE.md#diagram-phpmyadmin) · [Alur margin dari Blade ke MySQL](docs/DATABASE.md#cara-kerja-margin)

Pengelola menentukan tambahan harga dari **harga dasar tiap produk**. Perhitungan ini memakai persentase atas harga dasar (markup). Nilai margin menunjukkan selisih kotor sebelum biaya operasional.

| Harga dasar | Pengaturan | Tambahan | Dibayar pembeli |
|---:|---|---:|---:|
| Rp90.000 | Aktif 10% | Rp9.000 | **Rp99.000** |
| Rp90.000 | Nonaktif | Rp0 | **Rp90.000** |
| Rp90.000 | Aktif 12,50% | Rp11.250 | **Rp101.250** |

- **Penjualan → Margin bawaan** mengatur harga katalog dan pesanan baru. Nilai awal 10% bisa diganti antara 0 dan 100% dengan dua angka desimal.
- **Penjualan → Margin untuk nota ini** mengubah satu penjualan manual. Pratinjau menghitung ulang harga saat sakelar atau persentase berubah.
- **Pesanan web → Margin pesanan ini** mengubah satu tagihan yang masih menunggu pembayaran. Jika pembeli masih melihat versi lama, sistem menolak pembayaran pertama dan menampilkan total terbaru untuk diperiksa.
- Setelah lunas, harga dasar, tarif, status margin, nominal dan harga akhir tetap tercatat pada nota. Perubahan pengaturan berikutnya tidak mengubah nota lama.

![Sakelar per nota dan pengaturan bawaan, dengan contoh tambahan Rp9.000](docs/images/sales.png)

MySQL membulatkan harga jual satuan ke rupiah terdekat, lalu mengalikannya dengan jumlah. Untuk harga dasar Rp44.545 dan tarif 10%, satu paket menjadi Rp49.000. Dua paket menjadi Rp98.000. Katalog menampilkan harga melalui `vw_etalase`. Saat pesanan atau nota disimpan, trigger memanggil [fungsi harga dan subtotal](database/sql/03_objek_sql.sql). Laravel tidak memanggil function SQL secara langsung.

## Memperbarui database yang sudah berisi transaksi

Cadangkan database beserta routine, trigger, dan `APP_KEY`. Hentikan transaksi dengan `php artisan down` sebelum memuat ulang objek SQL. Jika instalasi masih memakai dua toko demo, jalankan [migrasi satu toko](database/upgrades/01_toko_tunggal.sql) terlebih dahulu. Instalasi satu toko langsung memakai empat skrip berikut dari direktori proyek di klien MySQL.

```sql
source database/upgrades/02_peran_kasir.sql
source database/sql/03_objek_sql.sql
source database/sql/06_web.sql
source database/sql/07_panel.sql
```

Pastikan semua skrip berhasil, lalu jalankan `php artisan optimize:clear` dan `php artisan up`. Periksa nota lama dan stok dengan [kueri demonstrasi](docs/demo/demonstrasi.sql). Skrip 02 menambahkan akun latihan kasir bila belum ada. Jangan memuat ulang skema awal maupun data demo pada database berisi transaksi.

## Instalasi lokal

Gunakan PHP 8.5 dengan ekstensi `pdo_mysql`, `mbstring` dan `openssl`, Composer 2, Git serta MySQL 8.0.30 atau versi MySQL 8 yang kompatibel. Antarmuka menggunakan Laravel 13, **Blade**, CSS, SVG, dan JavaScript biasa. Semua aset tersedia di `public/`, termasuk [Inter](public/fonts/OFL.txt). Tidak ada langkah build Node.js.

### 1. Siapkan Laravel

Dari PowerShell atau terminal Laragon, jalankan perintah berikut dengan akun GitHub yang punya akses repo.

```powershell
git clone https://github.com/rasendryadacosta/rasentra-uas-pbd.git
Set-Location rasentra-uas-pbd
Copy-Item .env.example .env
composer install
php artisan key:generate
```

Sesuaikan `DB_HOST`, `DB_PORT`, `DB_USERNAME`, dan `DB_PASSWORD` pada `.env`. Nama skema bawaan adalah `rasentra-uas-pbd`. Simpan `APP_KEY` dengan aman. Buat kunci sekali saat instalasi karena data akses dienkripsi dengan kunci tersebut.

### 2. Pasang skema MySQL

Nyalakan MySQL di Laragon. Masuk ke klien MySQL dari direktori proyek. Pakai akun lokal yang bisa membuat tabel, view, trigger, function, dan procedure.

```powershell
mysql --host=127.0.0.1 --port=3306 --user=root --password
```

Di prompt `mysql>`, jalankan berurutan pada **skema baru**. Skrip pertama membuat database. Gunakan skrip SQL ini sebagai sumber skema proyek.

```text
source database/sql/01_schema.sql
source database/sql/02_master_data.sql
source database/sql/03_objek_sql.sql
source database/sql/04_demo_stok.sql
source database/sql/05_toko_web.sql
source database/sql/06_web.sql
source database/sql/07_panel.sql
exit
```

### 3. Isi akses contoh dan buka web

```powershell
php artisan rasentra:demo
php artisan serve --host=127.0.0.1 --port=8020
```

Buka [katalog lokal](http://127.0.0.1:8020/) atau [login pengelola dan kasir](http://127.0.0.1:8020/login). Data awal berisi **1 toko, 9 produk, dan 40 akses latihan**. Satu layanan memakai konsultasi. Perintah pengisian akses menolak dijalankan ulang jika stok digital atau nota sudah ada. Untuk mulai tanpa stok contoh, lewati skrip 04 dan perintah `rasentra:demo`.

## Akun demo

| Peran | Nama pengguna | Kata sandi lokal |
|---|---|---|
| Pengelola | `petugas` | `RasentraDemo2026!` |
| Kasir | `kasir` | `KasirDemo2026!` |

Keduanya masuk lewat [halaman yang sama](http://127.0.0.1:8020/login). Kasir langsung menuju **Penjualan**. [Middleware](app/Http/Middleware/EnsureStaff.php) memeriksa peran pada tiap permintaan. Prosedur penjualan juga menolak perubahan margin oleh kasir.

![Form penjualan dan daftar nota kasir](docs/images/kasir.png)

Pembeli bisa [mendaftar](http://127.0.0.1:8020/masuk?daftar=1) atau checkout sebagai tamu. Saat demo, gunakan email fiktif. Untuk menguji perubahan harga dari dua sisi, buka katalog dan panel pengelola di dua profil browser yang berbeda.

## Ketentuan praktikum

| Ketentuan | Penerapan |
|---|---|
| CUD master barang | [Form produk](resources/views/staff/products.blade.php) memisahkan tambah, edit, ubah harga, dan hapus. [Controller](app/Http/Controllers/StaffController.php) hanya memperbarui kolom yang berubah. **Ubah harga** menulis kolom `harga` saja. |
| View | Laravel membaca data dari view dan menjalankan perubahan satu tabel melalui view yang dapat ditulis, misalnya `vw_data_barang`. Lihat [view web](database/sql/06_web.sql) dan [view panel](database/sql/07_panel.sql). |
| Trigger | [Tiga trigger](database/sql/03_objek_sql.sql) membaca saldo terakhir dan mencatat mutasi di `kartu_stok`. Penerimaan sah menambah saldo (M), penjualan (J) dan retur ke pemasok (R) menguranginya. |
| Stored procedure | Satu panggilan menyimpan dokumen induk dan detail pengadaan, penerimaan, retur, atau penjualan. Jika salah satu item gagal, seluruh transaksi dibatalkan. |
| Function | Hanya trigger yang memanggil `fn_harga_jual` dan `fn_subtotal_barang`. Keduanya menangani nilai uang. |
| SQL di PHP | Aplikasi memakai SQL berparameter pada view dan `CALL` untuk prosedur. Alur data bisnis tidak memakai Eloquent atau Query Builder. |
| Logbook | Catat pekerjaan dan bukti uji tiap minggu di logbook HEBAT. [Panduan demo](docs/DEMO.md) memuat langkah pemeriksaan yang bisa diulang. |

Struktur menggunakan 15 tabel inti dari ERD praktikum dan 4 tabel untuk profil toko, pesanan web, serta akses digital. Lihat [diagram relasi, daftar objek SQL, dan kueri DBeaver](docs/DATABASE.md).

## Pengujian

Jalankan dari direktori proyek setelah instalasi MySQL lokal. Setiap tes menggunakan transaksi yang dibatalkan setelah selesai.

```powershell
php vendor/bin/phpunit
```

[Pengujian transaksi](tests/Feature/TradeServiceTest.php) mencakup pembulatan per unit, keranjang berisi beberapa produk, perlindungan harga lama, pembayaran berulang, dan pembatalan seluruh transaksi saat akses tidak cukup. [Pengujian HTTP](tests/Feature/StorefrontHttpTest.php) mencakup batas satu pengelola, penolakan rute penjual lama, CRUD produk, konsultasi, dan penolakan manipulasi harga oleh pembeli. Uji tambahan memeriksa hak akses kasir, isi perintah perubahan harga, serta lokasi penulisan mutasi stok dan pemanggilan function.

## Batas demo

Pembayaran berjalan sebagai simulasi lokal saat `DEMO_PAYMENT=true` dan `APP_ENV=local` atau `testing`. Tidak ada dana yang dipindahkan, integrasi QRIS, atau pengiriman email sungguhan. WhatsApp membuka draf. Pengelola dapat mengisi nomor tujuan di **Ringkasan → Kontak WhatsApp**. Tautan dan kredensial awal menggunakan data fiktif.

Jangan memakai akun demo, database latihan, atau akses contoh untuk transaksi nyata. Sebelum penggunaan publik, siapkan verifikasi email, pengelolaan kredensial produksi, verifikasi pembayaran dari penyedia, dan pembatasan akses server.
