# Rasentra

**Toko Produk dan Layanan Digital Berbasis Web** · Proyek UAS Pemrograman Basis Data (Praktikum)

Shafrie Alvito Wimala Rasendrya · 434251142 · D4 Teknik Informatika, Universitas Airlangga

Rasentra adalah satu toko digital yang dikelola pemiliknya. Katalog, pembayaran simulasi, struk, dan pengiriman akses tersedia di web. Pembeli bisa mengambil akses tanpa menunggu balasan chat. Untuk layanan yang memerlukan penjadwalan seperti Room Zoom, tombol **Tanya jadwal** membuka draf WhatsApp.

![Katalog Rasentra dengan pilihan toko, kategori, keranjang dan pembelian langsung](docs/images/home.png)

[Instalasi lokal](#instalasi-lokal) · [Akun demo](#akun-demo) · [Margin per transaksi](#margin-per-transaksi) · [Skema dan pengujian SQL](docs/DATABASE.md) · [Panduan demo](docs/DEMO.md) · [Persiapan presentasi PBD](docs/PRESENTASI.md)

## Cara kerja

| Pengguna | Yang bisa dilakukan |
|---|---|
| Tamu | Menelusuri katalog, memfilter toko dan kategori, membeli langsung, memakai keranjang, serta membuka struk privat dan akses digital. |
| Pembeli | Semua fitur tamu, ditambah riwayat pesanan milik sendiri. Struk tamu bisa disimpan dari tautan pesanan setelah masuk memakai email yang sesuai. |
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

MySQL membulatkan harga jual satuan ke rupiah terdekat, lalu mengalikannya dengan jumlah. Untuk harga dasar Rp44.545 dan tarif 10%, satu paket menjadi Rp49.000. Dua paket menjadi Rp98.000. Fungsi [`fn_harga_jual`](database/sql/03_objek_sql.sql) dipakai pada katalog, perubahan tagihan, dan penjualan.

## Pembaruan dari versi dua toko

Untuk instalasi lama dengan dua toko demo, cadangkan database beserta routine, trigger, dan kunci aplikasi. Hentikan transaksi, lalu jalankan `source database/upgrades/01_toko_tunggal.sql` di klien MySQL. Skrip ini menyatukan produk ke Rasentra, mempertahankan struk dan stok, serta menghapus dua akun penjual demo. Skrip berhenti jika identitas toko berbeda, terdapat nama produk kembar, atau nomor kontak saling bertentangan. Setelah memperbarui kode, jalankan `php artisan optimize:clear` dan buka kembali web. Panduan instalasi berikut khusus untuk database kosong.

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
exit
```

### 3. Isi akses contoh dan buka web

```powershell
php artisan rasentra:demo
php artisan serve --host=127.0.0.1 --port=8020
```

Buka [katalog lokal](http://127.0.0.1:8020/) atau [panel pengelola](http://127.0.0.1:8020/login). Data awal berisi **1 toko, 9 produk, dan 40 akses latihan**. Satu layanan memakai konsultasi. Perintah pengisian akses menolak dijalankan ulang jika stok digital atau nota sudah ada. Untuk mulai tanpa stok contoh, lewati skrip 04 dan perintah `rasentra:demo`.

## Akun demo

| Peran | Nama pengguna | Kata sandi lokal |
|---|---|---|
| Pengelola | `petugas` | `RasentraDemo2026!` |

Pembeli bisa [mendaftar](http://127.0.0.1:8020/masuk?daftar=1) atau checkout sebagai tamu. Saat demo, gunakan email fiktif. Untuk menguji perubahan harga dari dua sisi, buka katalog dan panel pengelola di dua profil browser yang berbeda.

## Ketentuan praktikum

| Ketentuan | Penerapan |
|---|---|
| Form input, edit, delete | [Master produk](resources/views/staff/products.blade.php) dengan perlindungan foreign key untuk produk yang sudah punya riwayat. |
| SQL View | `vw_katalog_barang` membaca harga serta saldo, kemudian `vw_etalase` membatasi stok jual sesuai ketersediaan akses. |
| Trigger | `trg_penerimaan_disahkan` mencatat stok masuk ketika pengelola mengesahkan penerimaan. |
| Stored Procedure | `sp_catat_penjualan` mengunci barang, menghitung nota, memeriksa saldo dan menyimpan stok keluar. [TradeService](app/Services/TradeService.php) menyatukannya dengan alokasi akses dalam transaksi InnoDB. |
| Function | `fn_harga_jual` menghitung harga satuan dan `fn_subtotal_barang` menghitung subtotal. |
| SQL langsung | Akses data bisnis menggunakan SQL berparameter melalui `DB::select`, `DB::statement`, `DB::insert`, `DB::update` dan `DB::delete`. Tidak ada Eloquent atau Query Builder dalam alur data aplikasi. |
| Logbook | Catat pekerjaan dan bukti uji tiap minggu di logbook HEBAT. [Panduan demo](docs/DEMO.md) memuat langkah pemeriksaan yang bisa diulang. |

Struktur menggunakan 15 tabel inti dari ERD praktikum dan 4 tabel untuk profil toko, pesanan web, serta akses digital. Lihat [diagram relasi, daftar objek SQL, dan kueri DBeaver](docs/DATABASE.md).

## Pengujian

Jalankan dari direktori proyek setelah instalasi MySQL lokal. Setiap tes menggunakan transaksi yang dibatalkan setelah selesai.

```powershell
php vendor/bin/phpunit
```

[Pengujian transaksi](tests/Feature/TradeServiceTest.php) mencakup pembulatan per unit, keranjang berisi beberapa produk, perlindungan harga lama, pembayaran berulang, dan pembatalan seluruh transaksi saat akses tidak cukup. [Pengujian HTTP](tests/Feature/StorefrontHttpTest.php) mencakup batas satu pengelola, penolakan rute penjual lama, CRUD produk, konsultasi, dan penolakan manipulasi harga oleh pembeli.

## Batas demo

Pembayaran berjalan sebagai simulasi lokal saat `DEMO_PAYMENT=true` dan `APP_ENV=local` atau `testing`. Tidak ada dana yang dipindahkan, integrasi QRIS, atau pengiriman email sungguhan. WhatsApp membuka draf. Pengelola dapat mengisi nomor tujuan di **Ringkasan → Kontak WhatsApp**. Tautan dan kredensial awal menggunakan data fiktif.

Jangan memakai akun demo, database latihan, atau akses contoh untuk transaksi nyata. Sebelum penggunaan publik, siapkan verifikasi email, pengelolaan kredensial produksi, verifikasi pembayaran dari penyedia, dan pembatasan akses server.
