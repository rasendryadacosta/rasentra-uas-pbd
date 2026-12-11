# Demo PBD Rasentra

**Shafrie Alvito Wimala Rasendrya · 434251142**

## Pembuka

> Saya melihat banyak penjualan langganan digital masih dilayani lewat chat. Pembeli harus menanyakan stok, menunggu konfirmasi, lalu menunggu akses dikirim. Di Rasentra, satu pengelola menyiapkan produk dan akses. Setelah simulasi pembayaran berhasil, pembeli dapat membuka akses dan mencetak struk di web. Untuk layanan seperti Room Zoom yang perlu kesepakatan jadwal, web menyiapkan pesan WhatsApp.

## Urutan demo yang disarankan

Siapkan dua jendela terpisah untuk [pembeli](http://127.0.0.1:8020/) dan [pengelola](http://127.0.0.1:8020/login). Buka [diagram margin](images/erd-margin.png) dan [tujuh kueri demonstrasi](demo/demonstrasi.sql) di phpMyAdmin atau DBeaver. Kueri hanya membaca data. Transaksi di web menggunakan stok, jadi gunakan data latihan. Jangan tampilkan isi akses asli, token struk, atau file `.env` saat berbagi layar.

| Waktu | Tindakan | Bukti yang dijelaskan |
|---|---|---|
| 0–1 menit | Buka katalog, lalu jalankan kueri 1 dan 2. | Satu pengelola, dua jenis pengguna terdaftar, dan perbedaan stok administrasi dengan akses yang siap dikirim. |
| 1–2 menit | Di **Produk**, buat satu produk uji, ubah harganya, lalu hapus sebelum dipakai transaksi. | CRUD. Untuk produk yang sudah dirujuk transaksi, foreign key melindungi riwayat dan tersedia status nonaktif. |
| 2–3 menit | Beli satu **Langganan AI 30 Hari** sebagai tamu. Berhenti di halaman pembayaran. Jalankan kueri 3 dan 4. | Pada harga dasar Rp90.000 dan tarif 10%, total Rp99.000. Pesanan masih menunggu, belum ada nomor nota. |
| 3–4 menit | Buka **Pesanan web**, cocokkan kode, matikan **Margin pesanan ini**, lalu pilih **Perbarui tagihan**. Coba bayar dari halaman pembeli yang lama. | Versi tagihan bertambah. Sistem meminta pembeli memeriksa total baru Rp90.000. Katalog tetap memakai margin bawaan. |
| 4–5 menit | Konfirmasi total baru, lakukan simulasi pembayaran, lalu jalankan kueri 4–6. | Pesanan lunas terhubung ke satu nota. Stok keluar satu unit dan satu akses teralokasi. Tamu dapat mencetak struk dan memilih masuk untuk menyimpan riwayat. |
| 5–6 menit | Tunjukkan kueri 7 dan buka kode SQL yang relevan. Jika diminta, demonstrasikan pengesahan penerimaan. | Jelaskan kapan view dibaca, function dipanggil, procedure dijalankan, dan trigger terpicu. |

## Bukti untuk syarat modul

Slide 2–3 *Project Pemrograman Basis Data (praktikum)* memuat larangan Query Builder, kewajiban form input, edit dan hapus, penggunaan view, minimal satu trigger, satu stored procedure, satu function, serta logbook mingguan di HEBAT.

| Yang dapat ditanyakan | Bukti di proyek |
|---|---|
| Bagaimana aplikasi mengakses database? | [StaffController](../app/Http/Controllers/StaffController.php#L36-L100) memakai SQL berparameter dengan `DB::select`, `DB::insert`, `DB::update` dan `DB::delete`. Nilai pengguna dikirim sebagai parameter. Tunjukkan perintah SQL di kode. |
| Apa perbedaan view MySQL dan Blade? | [vw_etalase](../database/sql/05_toko_web.sql#L62-L69) menggabungkan data katalog dan stok. [ShopController](../app/Http/Controllers/ShopController.php#L13-L26) membacanya. [Blade](../resources/views/catalog.blade.php) menyusun HTML. |
| Kapan trigger bekerja? | [trg_penerimaan_disahkan](../database/sql/03_objek_sql.sql#L134-L198) berjalan setelah perubahan pada penerimaan. Perubahan status dari D ke S memvalidasi detail dan mencatat stok masuk. Menyimpan draf belum menambah stok. |
| Apa tugas procedure? | [sp_catat_penjualan](../database/sql/03_objek_sql.sql#L366-L487) memeriksa data, mengunci barang, menghitung nota, dan mencatat mutasi keluar. [TradeService](../app/Services/TradeService.php#L18-L31) memasukkan alokasi akses ke transaksi yang sama. |
| Apa tugas function? | [fn_harga_jual](../database/sql/03_objek_sql.sql#L32-L42) menghasilkan satu nilai harga. [fn_subtotal_barang](../database/sql/03_objek_sql.sql#L25-L29) mengalikan harga satuan dengan jumlah. |
| Apa bukti progresnya? | Tunjukkan logbook HEBAT yang benar-benar sudah diisi tiap minggu. Gunakan riwayat commit dan hasil uji sebagai bukti pendukung. |

## Pertanyaan lanjutan

**Kenapa masih ada tabel toko dan vendor kalau dikelola satu orang?**

`toko` menyimpan profil Rasentra, pemilik dan nomor konsultasi. `vendor` menyimpan pemasok untuk pengadaan. Pemasok tidak punya login. [Batasan tabel dan indeks unik](../database/sql/01_schema.sql#L15-L51) membatasi satu toko dan maksimal satu pengelola. Pembeli dapat memiliki akun masing-masing. [Middleware](../app/Http/Middleware/EnsureStaff.php) memeriksa peran dan kepemilikan pada setiap permintaan panel.

**Mengapa pesanan dan penjualan terpisah?**

`pesanan` adalah tagihan web yang bisa menunggu pembayaran. `penjualan` adalah nota final. Satu pesanan web bisa belum punya nota atau terhubung ke satu nota. Penjualan manual langsung membuat nota. Detail disimpan terpisah agar satu transaksi dapat memuat beberapa produk. Nama dan harga disalin saat transaksi agar struk lama tidak ikut berubah.

**Apakah tambahan 10% berarti laba 10%?**

Persentase pada aplikasi merupakan *markup* atas harga dasar. Harga dasar Rp90.000 ditambah Rp9.000 menjadi Rp99.000. Selisih tersebut setara dengan 9,09% dari harga jual. Laba bersih memerlukan HPP aktual dan biaya lain. Harga dasar di master dapat berbeda dari biaya pengadaan. [Lihat alur margin](DATABASE.md#cara-kerja-margin).

**Apa yang mencegah stok ganda atau pembayaran dua kali?**

Checkout tidak mencadangkan stok. Saat membayar, [TradeService::pay](../app/Services/TradeService.php#L121-L156) mengunci pesanan dengan `FOR UPDATE` dan memeriksa status serta versi. Pesanan lunas tidak diproses ulang. Procedure mengunci barang, lalu [DigitalStock](../app/Services/DigitalStock.php#L19-L37) memilih akses yang belum dialokasikan dan menguncinya. Bila akses kurang, transaksi InnoDB dibatalkan sehingga nota, mutasi dan alokasi tidak tersimpan sebagian.

Dalam uji dua proses PHP dengan koneksi MySQL terpisah, dua pesanan menunggu satu unit terakhir. Satu pembayaran berhasil, satu ditolak. Jumlah nota, mutasi stok dan akses terpakai masing-masing bertambah satu. Saldo akhir nol.

**Mengapa saldo dan akses yang tersedia bisa berbeda?**

Kartu stok mencatat jumlah masuk, keluar dan retur. Stok digital memuat unit akses individual. Jika saldo lima tetapi baru tiga kode diinput, etalase menampilkan tiga. Nilai diambil dari jumlah terkecil melalui `LEAST`. Retur di sini adalah pengembalian ke pemasok.

**Bagaimana menjaga privasi pembeli?**

Kata sandi login disimpan sebagai hash. Akses produk dienkripsi karena harus dapat dibuka kembali oleh penerima. Struk tamu memakai tautan rahasia. Setelah masuk, pembeli dapat menautkan satu struk lunas dengan token dan email yang cocok. Setelah terhubung, akses memerlukan sesi pemilik. Jaga kerahasiaan tautan selama struk masih berstatus tamu.

**Apa batas aplikasi saat ini?**

Demo pembayaran berjalan lokal. Integrasi pembayaran nyata perlu verifikasi notifikasi penyedia di server. Verifikasi kepemilikan email dan pengiriman email otomatis belum tersedia. WhatsApp hanya membuka draf konsultasi. Pengelola mengisi nomor pada **Ringkasan → Kontak WhatsApp**.

## Jika waktu demo dipersingkat

Tunjukkan satu alur perubahan harga dari Rp99.000 menjadi Rp90.000, lalu perlihatkan nota dan mutasi stok. Gunakan kueri 3–6 untuk membuktikan hasilnya. Siapkan [skenario pengujian](DEMO.md) dan jalankan `php vendor/bin/phpunit --testdox` untuk memperlihatkan pengujian pembayaran berulang, hak akses, dan pembatalan transaksi.
