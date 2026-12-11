# Presentasi praktikum PBD · Rasentra

**Shafrie Alvito Wimala Rasendrya · 434251142**

Toko Produk dan Layanan Digital Berbasis Web

## Pembuka

> Banyak penjual langganan digital masih mengecek stok, menghitung harga, dan mengirim akses satu per satu lewat WhatsApp. Di Rasentra, pembeli bisa memesan dan menerima akses di web setelah simulasi pembayaran. WhatsApp tetap dipakai untuk layanan yang perlu kesepakatan jadwal. Saya akan menunjukkan perjalanan satu produk dari pengadaan sampai terjual, lalu membuktikan perubahan saldonya di MySQL.

## Urutan presentasi sekitar tujuh menit

Siapkan [langkah demo](DEMO.md), [kueri pemeriksaan](demo/demonstrasi.sql), dan [diagram stok](images/erd-stok.png). Gunakan data latihan. Pertahankan satu nama produk selama demo supaya mutasinya mudah dilacak.

| Waktu | Tunjukkan | Poin yang disampaikan |
|---|---|---|
| 0–1 menit | **Produk → Ubah harga** | Harga dasar produk uji berubah dari Rp9.000 menjadi Rp10.000. ID dan kolom lain tetap. Tunjukkan perintah `UPDATE` di `updateProduct()`. |
| 1–2 menit | **Pengadaan → Simpan pengadaan** | Satu pemanggilan prosedur menyimpan dokumen dan rinciannya. Dua unit yang dipesan belum menambah saldo. |
| 2–3 menit | **Penerimaan → Buat draft → Sahkan penerimaan** | Bandingkan kartu stok sebelum dan sesudah pengesahan. Perubahan status dari `D` ke `S` memicu mutasi masuk dua unit. |
| 3–4 menit | **Stok digital** | Masukkan satu kode latihan. Saldo dua unit, akses siap satu, sehingga etalase menawarkan satu unit. |
| 4–5 menit | Masuk sebagai `kasir` dan jual satu unit | Kasir memilih barang dan jumlah. Nota langsung tersimpan di `penjualan` beserta rinciannya. Coba buka `/petugas/barang` untuk menunjukkan pembatasan akses. |
| 5–6 menit | Kembali sebagai `petugas`, buka **Retur** lalu **Kartu Stok** | Retur satu unit ke pemasok. Telusuri saldo produk dari 0 ke 2, lalu 1, lalu 0. Cocokkan setiap mutasi dengan nomor dokumennya. |
| 6–7 menit | Tunjukkan kode trigger dan prosedur | Jelaskan siapa yang menghitung stok, kapan function dipanggil, dan apa yang dibatalkan jika satu detail gagal. |

Jika waktu terbatas, siapkan draf penerimaan dan satu kode latihan lebih dahulu. Saat presentasi, ubah harga, sahkan draf, jual satu unit sebagai kasir, lalu tunjukkan perubahan saldo beserta prosedur yang menyimpan dokumen dan detailnya.

## Empat arahan Pak Nasrul dan letak kodenya

### 1. Trigger menghitung stok

| Kejadian | Trigger | Perubahan pada `kartu_stok` |
|---|---|---|
| Penerimaan disahkan | `trg_penerimaan_disahkan` | `M` menambah saldo sebesar jumlah yang diterima. |
| Detail penjualan masuk | `trg_stok_penjualan` | `J` mengurangi saldo sebesar jumlah terjual. |
| Detail retur pemasok masuk | `trg_stok_retur` | `R` mengurangi saldo sebesar jumlah yang dikembalikan. |

Ketiga trigger di [03_objek_sql.sql](../database/sql/03_objek_sql.sql) mengunci barang dan membaca saldo terakhir dengan `SELECT ... FOR UPDATE`. Trigger melakukan penjumlahan atau pengurangan dan menulis mutasi baru. Saldo awal barang tanpa mutasi adalah nol. Penjualan dan retur yang melampaui saldo ditolak.

Function buatan sendiri dipanggil di dalam trigger untuk perhitungan nilai uang. Contohnya, sebelum detail penjualan disimpan, `trg_hitung_detail_penjualan` memanggil `fn_harga_jual` dan `fn_subtotal_barang`. Laravel membaca hasil dari view atau memanggil prosedur. Tidak ada function penghitung stok yang harus dipanggil dari Laravel.

### 2. CUD master barang dipisah

Di [StaffController](../app/Http/Controllers/StaffController.php), `storeProduct()` menambah barang, `updateProduct()` memperbarui kolom yang berubah, dan `destroyProduct()` menghapus barang. Ketiganya memakai `vw_data_barang`, view satu tabel yang dapat ditulis di [06_web.sql](../database/sql/06_web.sql). Daftar produk dibaca dari `vw_master_barang` di [07_panel.sql](../database/sql/07_panel.sql).

[Form Ubah harga](../resources/views/staff/products.blade.php) mengirim `PATCH`. Hanya `harga` yang dapat diubah melalui form ini. Nilai dan ID diikat sebagai parameter pada perintah berikut.

```sql
UPDATE vw_data_barang SET harga = ? WHERE idbarang = ? AND idtoko = 1
```

Form **Edit** memakai `PUT` untuk perubahan lain. Server memeriksa revisi dari form agar perubahan pengguna lain tidak tertimpa. Harga yang sama tidak menghasilkan perintah pembaruan. Produk yang sudah dipakai transaksi dapat dinonaktifkan agar riwayatnya tetap utuh.

### 3. Stored procedure menyimpan dokumen dan rincian

| Operasi | Prosedur yang dipanggil aplikasi | Data yang disimpan bersama |
|---|---|---|
| Pengadaan | `sp_simpan_pengadaan` | `pengadaan` dan `detail_pengadaan` |
| Draf penerimaan | `sp_simpan_penerimaan` | `penerimaan` dan `detail_penerimaan` |
| Retur pemasok | `sp_simpan_retur` | `retur` dan `detail_retur` |
| Nota langsung | `sp_nota_manual` → `sp_catat_penjualan` | `penjualan` dan `detail_penjualan`, disertai alokasi akses |
| Checkout web | `sp_buat_pesanan_web` | `pesanan` dan `item_pesanan` |
| Bayar pesanan web | `sp_bayar_pesanan` → `sp_catat_penjualan` | Nota dan detail, alokasi akses, serta perubahan status pesanan menjadi lunas |

Tunjukkan `sp_simpan_pengadaan` di [03_objek_sql.sql](../database/sql/03_objek_sql.sql). Prosedur menyimpan induk, mengambil ID baru, lalu mengaitkan detail ke ID itu. Bila salah satu rincian gagal, transaksi dibatalkan. Pengadaan, penerimaan, dan retur mengelola transaksi di prosedur. Untuk nota manual dan pesanan web, [TradeService](../app/Services/TradeService.php) membuka transaksi InnoDB yang membungkus pemanggilan prosedur di [06_web.sql](../database/sql/06_web.sql).

### 4. Kasir hanya mengurus penjualan

Rasentra memiliki satu toko dan satu pengelola. Kasir adalah petugas penjualan internal. Pemasok dicatat sebagai `vendor` tanpa login toko.

- [EnsureStaff](../app/Http/Middleware/EnsureStaff.php) membaca `vw_akun_panel` setiap permintaan. Peran kasir (`idrole = 4`) hanya boleh membuka daftar penjualan, menyimpan nota, dan melihat rincian nota sendiri.
- [StaffController](../app/Http/Controllers/StaffController.php) menyaring nota berdasarkan ID kasir dan `idpesanan IS NULL`. Nota web dan nota petugas lain tidak muncul. Akses langsung ke detail yang tidak berhak dilihat menghasilkan HTTP 404.
- Kasir mengirim barang dan jumlah. Laravel menolak perubahan margin dari kasir. `sp_catat_penjualan` juga memeriksa peran dan menolak tarif khusus dari kasir. Pengelola (`idrole = 1`) mengatur margin bawaan dan dapat menyesuaikan transaksi tertentu.

## Pertanyaan yang mungkin diajukan dosen

**Bagaimana membuktikan satu pemanggilan menyimpan dua tabel?**

Buka satu pengadaan dan cocokkan `idpengadaan` pada dokumen dan detail. Tunjukkan satu `CALL sp_simpan_pengadaan` di controller, lalu kedua perintah `INSERT` di prosedur.

**Mengapa saldo masih nol setelah membuat pengadaan?**

Pengadaan menyatakan barang yang dipesan. Barang baru diakui masuk saat penerimaan disahkan. Draf bisa diperiksa sebelum mengubah persediaan.

**Apa bedanya stok kartu dan stok yang siap dijual?**

Kartu stok menyimpan saldo administrasi. Akses digital adalah unit yang bisa dikirim. [vw_etalase](../database/sql/05_toko_web.sql) mengambil jumlah terkecil dari keduanya agar toko tidak menawarkan akses melebihi persediaan.

**Bagaimana jika dua orang membeli unit terakhir?**

Trigger mengunci barang dan membaca saldo terbaru. Prosedur mengalokasikan akses yang belum terpakai. Bila saldo atau akses kurang, transaksi gagal dan perubahan nota, detail, mutasi, serta alokasi dibatalkan bersama.

**Kapan pesanan web masuk ke penjualan?**

Saat checkout, pesanan berstatus `menunggu` dan belum mengurangi stok. Saat simulasi pembayaran berhasil, `sp_bayar_pesanan` menghubungkan pesanan ke nota. Prosedur mengunci pesanan dan melewati pesanan yang sudah lunas untuk mencegah nota ganda. Kasir membuat nota langsung tanpa tahap checkout web.

**Apa bedanya margin bawaan, margin nonaktif, dan margin khusus?**

Parameter `NULL` meminta tarif bawaan toko. Nilai aktif `0` menonaktifkan tambahan harga untuk transaksi itu. Pengelola dapat memilih tarif khusus pada nota baru atau pesanan web yang belum lunas. Tarif dan harga tersimpan pada transaksi sehingga nota lama tetap sama.

**Apakah tambahan 10% berarti laba bersih 10%?**

Itu *markup* atas harga dasar. Rp90.000 ditambah 10% menjadi Rp99.000. Selisih Rp9.000 setara sekitar 9,09% dari harga jual. Untuk menghitung laba bersih, masih diperlukan harga pokok aktual dan biaya lain.

**Apa perbedaan view MySQL dan Blade?**

View MySQL menyediakan data untuk aplikasi. Misalnya, `vw_kartu_stok` menggabungkan mutasi dan nama barang. Blade menyusun HTML yang dilihat pengguna. Aplikasi memakai SQL berparameter untuk mengakses view dan menjalankan `CALL` tanpa Query Builder.

**Bagaimana tamu memperoleh struk dan menyimpan riwayat?**

Tamu dapat membuka dan mencetak struk melalui tautan privat. Untuk menyimpan satu transaksi, pembeli masuk dari struk dengan email yang sesuai. Setelah tertaut, akses memerlukan sesi pemilik akun.

**Bagian mana yang masih simulasi?**

Pembayaran belum terhubung ke penyedia pembayaran nyata. WhatsApp membuka draf pesan untuk konsultasi. Verifikasi kepemilikan email dan pengiriman email otomatis belum tersedia.

## Bukti pendukung

Siapkan nomor pengadaan, penerimaan, nota, dan retur dari sesi demo. Sertakan hasil uji yang benar-benar dijalankan serta logbook mingguan HEBAT sesuai modul. Hindari menampilkan `.env`, token struk, atau kredensial asli.
