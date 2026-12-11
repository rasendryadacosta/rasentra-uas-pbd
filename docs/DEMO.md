# Demo Rasentra

Gunakan alur utama untuk menunjukkan empat arahan Pak Nasrul dalam satu transaksi yang bisa ditelusuri. Lihat [naskah presentasi dan tanya jawab](PRESENTASI.md) untuk penjelasan kodenya.

## Persiapan

- Gunakan database **latihan** yang sudah dipasang sesuai [README](../README.md), termasuk [06_web.sql](../database/sql/06_web.sql) dan [07_panel.sql](../database/sql/07_panel.sql). Transaksi dari aplikasi akan mengubah data latihan.
- Siapkan dua profil peramban terpisah. Masuk lewat [login panel](http://127.0.0.1:8020/login) sebagai `petugas` di profil pertama dan `kasir` di profil kedua. Gunakan [katalog](http://127.0.0.1:8020/) dalam sesi tamu untuk demo web.
- Buka [kueri pemeriksaan](demo/demonstrasi.sql) di DBeaver atau phpMyAdmin. Pilih skema latihan yang benar. Kueri pemeriksaan hanya membaca data.
- Angka di bawah mengasumsikan **Margin bawaan** aktif 10%. Periksa di **Penjualan** sebagai pengelola. Gunakan kode dan email fiktif. Jangan bagikan tautan privat struk, kredensial asli, atau isi `.env`.

## Alur utama · satu produk dari pengadaan sampai retur

### 1. Pisahkan tambah, ubah harga, dan hapus

1. Sebagai `petugas`, buka **Produk**. Buat **Lisensi Demo 01** dengan deskripsi *Lisensi untuk latihan*, pengiriman **Kode lisensi**, kategori **Produktivitas**, satuan **Lisensi**, harga dasar Rp9.000, dan status **Aktif**. Gunakan nama baru jika pernah menjalankan demo ini.
2. Pada baris produk, pilih **Ubah harga**, isi `10000`, lalu pilih **Simpan harga**. Bandingkan ID, nama, deskripsi, dan harga sebelum dan sesudah perubahan dengan kueri berikut. Sesuaikan nama produk jika perlu.

```sql
SELECT idbarang, nama, deskripsi, harga, pengiriman, status, stok
FROM vw_master_barang
WHERE nama = 'Lisensi Demo 01';
```

3. Tunjukkan [updateProduct()](../app/Http/Controllers/StaffController.php). Untuk perubahan harga, hanya kolom `harga` yang masuk ke bagian `SET`. Coba simpan nilai sama untuk memperlihatkan bahwa pembaruan yang tidak perlu dilewati.
4. Untuk contoh **Hapus**, buat produk kedua bernama **Contoh Hapus** lalu hapus sebelum dipakai transaksi. Pertahankan **Lisensi Demo 01** untuk langkah berikut.

### 2. Simpan satu pengadaan beserta detailnya

1. Di **Pengadaan**, pilih pemasok aktif, **Lisensi Demo 01**, jumlah `2`, dan harga beli `7000`. Pilih **Simpan pengadaan**. Catat nomor dokumennya.
2. Cocokkan nomor, jumlah, dan subtotal Rp14.000 dengan hasil kueri. Satu panggilan `sp_simpan_pengadaan` mengisi `pengadaan` serta `detail_pengadaan` menggunakan ID yang sama.

```sql
SELECT p.idpengadaan, p.nama_vendor, p.status, d.iddetail_pengadaan,
       d.nama, d.jumlah, d.harga_satuan, d.subtotal, p.total_nilai
FROM vw_pengadaan p
JOIN vw_detail_pengadaan d ON d.idpengadaan = p.idpengadaan
WHERE d.nama = 'Lisensi Demo 01'
ORDER BY p.idpengadaan DESC;
```

3. Di **Kartu Stok**, pilih produk tadi dan klik **Tampilkan**. Belum ada mutasi masuk karena pengadaan baru mencatat pemesanan ke pemasok.

### 3. Tunjukkan kapan trigger bekerja

1. Di **Penerimaan**, pilih nomor pengadaan tadi dan klik **Buat draft**. `sp_simpan_penerimaan` menyimpan induk dan detail sesuai pengadaan penuh. Catat nomor penerimaan. Periksa bahwa status masih `D` dan kartu stok belum berubah.
2. Klik **Sahkan penerimaan**. `sp_sahkan_penerimaan` mengubah status menjadi `S`. Trigger `trg_penerimaan_disahkan` mencatat dua unit masuk. Di **Kartu Stok**, cocokkan mutasi dengan nomor penerimaan.
3. Di **Stok digital**, pilih **Lisensi Demo 01**. Masukkan satu kode fiktif unik, misalnya `LATIHAN-RSN-01`, lalu klik **Simpan akses**. Tunjukkan saldo **2**, akses siap **1**, dan jumlah siap jual **1**.

### 4. Uji penjualan kasir dan pembatalan transaksi

1. Di profil `kasir`, buka **Penjualan**. Tunjukkan bahwa form hanya meminta barang dan jumlah. Coba buka [master barang](http://127.0.0.1:8020/petugas/barang) secara langsung. Hasil yang diharapkan adalah HTTP 403. Kembali ke **Penjualan**.
2. **Uji gagal terlebih dahulu.** Pilih produk tadi dan coba jual dua unit. Saldo kartu mencukupi, tetapi baru satu kode tersedia. Periksa pesan penolakan, daftar nota, dan kartu stok di profil pengelola. Setelah pembatalan, tidak boleh ada nota baru atau mutasi keluar untuk percobaan ini. Saldo harus tetap dua dan satu kode masih tersedia.
3. Ubah jumlah ke satu dan klik **Simpan penjualan**. Dengan harga dasar Rp10.000 dan tarif bawaan 10%, total yang diharapkan Rp11.000. Catat nomor nota. Di bagian **Akses untuk pembeli**, klik nama produk untuk membuka kode latihan. Saldo kartu menjadi satu.
4. Cocokkan nota melalui kueri di bawah. `username` harus sesuai dengan kasir yang masuk. `idpesanan` kosong karena nota dibuat langsung. Kasir hanya boleh melihat nota manual miliknya.

```sql
SELECT n.idpenjualan, n.username, n.idpesanan, d.nama,
       d.jumlah, d.harga_satuan, d.subtotal, n.total_nilai
FROM vw_nota_penjualan n
JOIN vw_baris_nota d ON d.idpenjualan = n.idpenjualan
WHERE d.nama = 'Lisensi Demo 01'
ORDER BY n.idpenjualan DESC;
```

### 5. Retur satu unit dan periksa saldo akhir

Sebagai `petugas`, pilih **Retur**, lalu pilih penerimaan tadi, produk, jumlah satu, dan alasan *Satu lisensi belum diterbitkan pemasok*. Klik **Simpan retur**. Buka **Kartu Stok** dan cocokkan urutan mutasi dari yang terlama.

| Jenis | Nomor yang dirujuk | Masuk | Keluar | Saldo yang diharapkan |
|---|---|---:|---:|---:|
| M | Penerimaan yang disahkan | 2 | 0 | 2 |
| J | Nota kasir | 0 | 1 | 1 |
| R | Retur ke pemasok | 0 | 1 | 0 |

```sql
SELECT jenis_transaksi, idtransaksi, masuk, keluar, stock AS saldo
FROM vw_kartu_stok
WHERE nama = 'Lisensi Demo 01'
ORDER BY idkartu_stok;
```

Buka [03_objek_sql.sql](../database/sql/03_objek_sql.sql) dan tunjukkan ketiga trigger stok. Lalu perlihatkan `trg_hitung_detail_penjualan` yang memanggil function harga serta subtotal. Keduanya menghitung nilai uang. Perubahan jumlah persediaan dilakukan oleh trigger stok.

## Demo tambahan · transaksi web dan margin

Gunakan data awal yang masih memiliki akses siap jual. Langkah berikut memakai produk berbeda dari alur utama.

1. Sebagai tamu, masukkan **Editing Premium 30 Hari** ke keranjang. Buka **Langganan AI 30 Hari**, pilih **Beli sekarang**, isi email fiktif dan klik **Buat pesanan**. Periksa bahwa hanya paket AI senilai Rp99.000 yang ditagihkan. Biarkan halaman pembayaran terbuka.
2. Sebagai `petugas`, buka **Pesanan web**, cocokkan kode, matikan **Margin pesanan ini**, dan klik **Perbarui tagihan**. Periksa perubahan versi dan total Rp90.000. Katalog tetap memakai tarif bawaan 10%.
3. Di halaman lama milik tamu, klik **Simulasikan pembayaran**. Periksa peringatan perubahan total. Setujui harga baru dengan menekan tombol pembayaran lagi. Cocokkan status lunas, nomor nota, mutasi keluar, dan akses pada struk. Gunakan [kueri pemeriksaan](demo/demonstrasi.sql) untuk menelusuri data.
4. Pilih **Cetak struk** sebagai tamu. Lalu pilih **Masuk untuk menyimpan riwayat** dan masuk atau daftar dengan email yang sama. Periksa riwayat serta keranjang. Paket Editing seharga Rp49.000 harus tetap di keranjang.
5. Sebagai kasir, periksa bahwa nota web tidak muncul di daftar. Coba akses `/petugas/penjualan/{id}` dengan nomor nota web tadi. Hasil yang diharapkan adalah HTTP 404.

**Variasi margin pengelola.** Pada form **Buat nota**, pilih satu paket AI, aktifkan margin khusus 12,50% dan periksa total Rp101.250. Matikan margin untuk melihat total Rp90.000. Pratinjau cukup untuk membandingkan tarif. Menyimpan nota akan menggunakan satu unit lagi.

**Variasi pengiriman.** Jika akses latihan masih tersedia, lanjutkan dari keranjang berisi satu paket Editing. Tambahkan satu paket AI dan checkout keduanya dengan margin bawaan 10%. Total yang diharapkan Rp148.000. Periksa satu akses akun dan satu tautan aktivasi setelah pembayaran. Untuk Room Zoom, **Tanya jadwal** membuka draf WhatsApp. Nomor konsultasi dapat diatur di **Ringkasan**.

## Hasil uji pada database latihan

Alur ini dijalankan melalui browser pada 11 Desember 2026. Harga **Lisensi Demo 01** berubah dari Rp9.000 menjadi Rp10.000. Pengadaan #4 memiliki dua unit dengan subtotal beli Rp14.000. Draf penerimaan belum mengubah saldo. Setelah penerimaan #4 disahkan, saldo menjadi dua unit.

Saat kasir mencoba menjual dua unit dengan satu kode tersedia, sistem menolak transaksi. Jumlah nota dan mutasi tetap. Penjualan satu unit kemudian berhasil pada nota #12 senilai Rp11.000. Retur #5 mengembalikan satu unit kepada pemasok. Kartu stok mencatat M, J, R dengan saldo berturut-turut 2, 1, 0. Nomor dokumen pada percobaan lain dapat berbeda.

[Lihat perubahan harga](images/ubah-harga.png) · [Panel kasir](images/kasir.png) · [Kartu stok sesudah retur](images/mutasi-demo.png)

## Bukti yang dicatat

Simpan hasil kueri sesuai nomor dokumen sesi sendiri, tangkapan layar stok sebelum dan sesudah pengesahan, serta bukti penolakan akses kasir. Untuk pengujian otomatis, ikuti [panduan pengujian](../README.md#pengujian). Catat hasil aktual secara terpisah dari nilai yang diharapkan di atas.
