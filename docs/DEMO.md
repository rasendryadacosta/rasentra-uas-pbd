# Demo Rasentra

Baca juga [pertanyaan dosen dan bukti SQL](PRESENTASI.md). Gunakan jendela biasa untuk pembeli dan jendela privat untuk pengelola. Semua harga di sini memakai data awal dari [panduan instalasi](../README.md#instalasi-lokal).

## 1. Ubah margin untuk satu tagihan

1. Sebagai tamu, buka **Editing Premium 30 Hari** dan pilih **Tambah ke keranjang**.
2. Kembali ke katalog, buka **Langganan AI 30 Hari** dan pilih **Beli sekarang**. Checkout hanya berisi paket AI Rp99.000. Masukkan email fiktif dan pilih **Buat pesanan**. Biarkan halaman pembayaran terbuka.
3. Di jendela privat, masuk melalui [panel pengelola](http://127.0.0.1:8020/login) sebagai `petugas`. Buka **Pesanan web** dan cocokkan kode pesanan dengan halaman pembeli.
4. Matikan **Margin pesanan ini** dan pilih **Perbarui tagihan**. Total menjadi Rp90.000. Harga di katalog tetap Rp99.000 karena margin bawaan masih aktif.
5. Di halaman pembeli yang masih menampilkan harga lama, pilih **Simulasikan pembayaran**. Periksa peringatan perubahan harga dan total Rp90.000. Setelah total baru disetujui lewat tombol pembayaran, struk dan akses paket tampil.
6. Pilih **Masuk untuk menyimpan riwayat**, lalu buat akun dengan email yang dipakai saat checkout. Cek riwayat dan buka lagi keranjang. Paket Editing Rp49.000 masih ada.

![Perubahan margin pada tagihan sebelum dibayar](images/orders.png)

## 2. Bandingkan margin per nota dan margin bawaan

Di **Penjualan**, pilih paket AI dengan jumlah satu. Ubah tarif menjadi 12,50% pada bagian **Buat nota**. Total harus Rp101.250. Matikan sakelar dan perhatikan total kembali ke Rp90.000. Aktifkan kembali lalu simpan. Buka nota untuk melihat rincian harga dasar dan selisih.

Di bagian **Margin bawaan**, matikan sakelar dan simpan. Buka lagi katalog untuk memeriksa harga produk baru. Nota yang sudah disimpan tetap Rp101.250. Aktifkan kembali margin bawaan 10% untuk melanjutkan demo.

## 3. Buktikan pengiriman dua jenis akses

Tambahkan masing-masing satu paket AI dan Editing ke keranjang kosong. Lanjutkan checkout. Totalnya Rp148.000. Setelah simulasi pembayaran, periksa satu akses akun dan satu tautan aktivasi di halaman yang sama. Buka **Kartu Stok** untuk memeriksa mutasi keluar masing-masing produk.

Room Zoom menampilkan **Tanya jadwal**. Untuk mengarahkan draf WhatsApp langsung ke nomor toko, buka **Ringkasan → Kontak WhatsApp** sebagai pengelola, lalu isi nomor dengan kode negara tanpa tanda tambah. Tombol hanya membuka draf.

## 4. Buktikan perubahan stok

1. Di menu **Produk**, buat produk baru dengan pengiriman kode. Edit deskripsinya dan hapus sebelum ada transaksi terkait. Ini menguji input, edit, dan delete.
2. Tambahkan lagi satu produk. Buat pengadaan dua unit, catat penerimaan dan sahkan. Periksa dua unit masuk di **Kartu stok**.
3. Di **Stok digital**, masukkan dua kode fiktif berbeda, satu per penyimpanan. Katalog sekarang menunjukkan dua unit siap jual.
4. Jual satu unit. Periksa mutasi keluar dengan jenis J. Retur satu unit tersisa dari penerimaan yang sama. Periksa mutasi R dan saldo akhir nol.

## Hasil verifikasi lokal

Pengujian memakai Laravel 13, PHP 8.5, dan MySQL 8.0.30 InnoDB. Sebanyak 19 pengujian otomatis dengan 159 pemeriksaan lulus. Simulasi pembayaran dijalankan pada skema latihan terpisah.

| Pemeriksaan | Hasil yang diamati |
|---|---|
| Keranjang dan beli langsung | Paket yang disimpan tetap ada setelah transaksi langsung selesai. |
| Perubahan harga | Versi pembayaran lama ditolak. Pembeli menerima total baru sebelum membayar. |
| Akses dan riwayat | Struk menampilkan akses setelah lunas. Setelah ditautkan, peramban lain tanpa sesi pemilik mendapat HTTP 404. |
| Nota manual | Tarif 12,50% atas Rp90.000 menghasilkan total Rp101.250. |
| Keranjang dua produk | Total Rp148.000 dan kedua jenis akses tersedia dalam satu pesanan. |
| Pembayaran berulang | Pengujian integrasi menunjukkan nota dan alokasi akses tidak terduplikasi. |
| Persediaan tidak cukup | Transaksi dibatalkan, termasuk baris yang sempat diproses lebih dulu. |
| Dua pembayaran untuk unit terakhir | Dua proses PHP memakai koneksi terpisah. Hanya satu nota, satu mutasi keluar dan satu alokasi akses yang bertambah. Saldo akhir nol. |
| Pembatasan pengelola | Dua akun demo lama gagal masuk, `/penjual` mengembalikan HTTP 404, dan MySQL menolak pengelola kedua. |

Untuk mengulang pemeriksaan otomatis, jalankan `php vendor/bin/phpunit`. Untuk melihat objek dan hasil perhitungan lewat DBeaver, gunakan [kueri pemeriksaan](DATABASE.md#pemeriksaan-di-dbeaver).
