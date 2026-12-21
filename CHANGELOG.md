# Changelog

Catatan perubahan terbaru ditulis paling atas. Setiap entri mencantumkan tanggal, developer, dan daftar fitur/perbaikan. Riwayat sebelum 1 November 2026 diringkas dari commit Git; nama developer mengikuti author commit.

## 2026-12-21 — versi 1.4.1 (build 6)

Developer: Achmad Yukrisna (dibantu Claude)

- **Hapus nota yang barangnya sudah diterima toko**: sebelumnya ditolak; kini Owner bisa menghapusnya dengan **alasan wajib**. Stok yang sudah masuk ke POS kopi toko ikut ditarik kembali (tidak dibuat minus bila sebagian sudah terpakai), stok distributor dikembalikan, dan pesanan di sisi toko menjadi "Dibatalkan" dengan alasan tersebut. Alasan juga dicatat di mutasi stok toko dan log audit.
- Dialog hapus nota: kolom alasan (opsional untuk nota biasa), peringatan bila barang sudah diterima toko, dan isi dialog bisa digulir di layar pendek.
- Pesan error hapus nota tidak lagi diawali "Error: Dart exception:".

## 2026-12-21 — versi 1.4.0 (build 5)

Developer: Achmad Yukrisna (dibantu Claude)

- **Versi toko (pelanggan)**: toko masuk dengan **nomor HP + password** yang dibuat Owner. Menu toko disederhanakan: Beranda (banner + katalog), Keranjang, Pesanan saya, Request barang, Nota & tagihan, Chat distributor. Di HP, bar bawah Beranda / Pesanan / Chat / Lainnya.
- **Akun toko** (Owner → Toko pelanggan): buat akun toko (nama, pemilik, nomor HP, alamat, password awal), ubah data, ganti password, nonaktifkan. Nomor HP disamakan otomatis (`+62…`/`62…`/`8…` → `08…`); login disimpan di `customer_logins/{nomor}` sebagai salt + hash SHA-256.
- **Banner toko**: promo, produk segera hadir, atau info, dengan gambar opsional dan produk terkait (diketuk → katalog menampilkan produk itu). Bisa diurutkan, disembunyikan, dan dihapus; tampil bergeser otomatis di beranda toko.
- **Request barang**: toko meminta barang yang belum ada/habis (nama, jumlah, catatan) dan bisa membatalkan selama belum dibalas. Owner membalas dengan status Diproses / Tersedia / Tidak tersedia dan catatan.
- **Chat toko ↔ distributor**: satu percakapan per toko, tanda pesan belum dibaca di daftar chat Owner.
- **Layar masuk**: akun pelanggan demo dan POS Kopi tidak lagi ditampilkan; pilihan role kini Owner, SPV, dan Toko.
- Data toko (login, banner, request, chat + pesan) ikut backup; `firestore.rules` ditambah aturan koleksi baru (berlaku saat login memakai Firebase Auth).
- **Aplikasi Android**: nama menjadi **mPOS Distributor** dengan ikon baru (etalase putih di kotak biru, adaptive icon).

## 2026-12-21 — versi 1.3.0 (build 4)

Developer: Achmad Yukrisna (dibantu Claude)

- **Toko pembeli di detail produk**: bagian baru di detail produk dan bundling yang menampilkan toko yang membeli produk itu (jumlah unit, nilai, jumlah nota, tanggal terakhir beli), terbanyak di atas. Periode 30 hari, 3 bulan, atau 12 bulan; dihitung dari nota kasir dan pesanan online, nota batal tidak dihitung.
- **SPV bisa melihat riwayat nota ke belakang**: menu "Nota hari ini" menjadi **Riwayat nota** dengan pindah bulan, rentang tanggal, dan cari toko / nomor nota. SPV tetap hanya melihat dan cetak ulang struk.
- **Loading saat masuk dengan password**: dialog password tetap terbuka dengan indikator "Menyimpan…" / "Memeriksa…" sampai selesai; password salah ditampilkan di dialog; batas waktu 20 detik bila koneksi buruk. Dialog password di Pengaturan juga memakai loading yang sama.

## 2026-12-19 — versi 1.2.0 (build 3)

Developer: Achmad Yukrisna (dibantu Claude)

- **Password masuk Owner & SPV**: di layar pilih role, Owner dan SPV wajib memasukkan password. Owner membuat passwordnya saat pertama masuk; password SPV dibuat Owner di **Pengaturan → Password masuk** (bisa diganti kapan saja). Password disimpan sebagai salt + hash SHA-256 di `settings/access` distributor. Catatan: ini kunci di aplikasi; selama rules pilot terbuka, database tetap bisa diakses langsung.
- **SPV = kasir**: menu SPV hanya Kasir, Nota hari ini (cari & cetak ulang struk), dan Printer struk. SPV selalu mencatat transaksi tanggal hari ini, tidak bisa menghapus nota atau mencatat pelunasan. Menu SPV lama (Stok masuk, Pengiriman, Pengajuan) dihapus.
- **Riwayat nota**: filter rentang tanggal (bisa lintas bulan, menggantikan pilihan bulan selama aktif) dan pencarian nama toko / nomor nota. Jumlah di chip status ikut menyesuaikan filter.

## 2026-12-19 — versi 1.1.0 (build 2)

Developer: Achmad Yukrisna (dibantu Claude)

- Rilis versi **1.1.0**: berisi fitur cetak struk thermal dan menu Printer struk (lihat entri 2026-12-08).
- `flutter analyze` kini melewati folder `build/`, `android/`, `ios/`, dan `web/` agar analisis lebih cepat dan tidak memeriksa file hasil build.

## 2026-12-08

Developer: Achmad Yukrisna (dibantu Claude)

- Cetak **struk thermal** (58 / 80 mm, mis. Blueprint BP-ECO80D) dari nota Kasir, dengan pratinjau yang isinya sama persis dengan cetakan. Tombol "Struk thermal" di detail nota; setelah transaksi Kasir pratinjau struk langsung terbuka (bisa dimatikan).
- Aplikasi Android: cetak langsung ke printer Bluetooth yang sudah dipasangkan (ESC/POS). Web: lewat dialog cetak browser ke printer USB.
- Pengaturan printer (lebar kertas, printer Bluetooth) disimpan per perangkat. Struk nota tempo menampilkan sisa tagihan dan jatuh tempo.
- Menu **Printer struk**: status sambungan (Siap / Belum siap), cetak struk uji, dan pilihan cara menyambung dari web: Bluetooth langsung dari Chrome Android (printer Bluetooth LE), aplikasi RawBT (printer Bluetooth klasik), atau dialog cetak USB.

## 2026-11-02

Developer: Achmad Yukrisna (dibantu Claude)

- Perbaikan: daftar barang di keranjang Kasir tidak tampil di layar lebar (web desktop); `SectionCard` kini punya opsi `expand`.
- Hapus dokumen stok masuk khusus owner dari tab Riwayat: stok ditarik kembali, HPP rata-rata dihitung ulang, ditolak bila stok akan minus atau dokumen masih menunggu ACC koreksi.
- Menu **Backup data** (owner): backup harian otomatis seluruh data distributor mulai 00.00 WIB saat aplikasi owner terbuka, disimpan 4 hari terakhir di perangkat (folder aplikasi / IndexedDB browser) dan Google Drive owner.
- Load backup: ganti semua data atau sebagian (per kelompok data), dengan peringatan dan backup otomatis "sebelum load" agar bisa dibatalkan; backup juga bisa diunduh dan di-load dari file.
- Rules produksi: owner boleh menghapus stok masuk dan menulis ulang semua data distributornya (dibutuhkan saat load backup).

## 2026-11-01

Developer: Achmad Yukrisna (dibantu Codex)

- Pilihan tanggal transaksi kasir: hari ini atau tanggal sebelumnya, tersedia sebelum pencarian produk.
- Tanggal transaksi dipakai untuk nomor nota, tanggal nota, pembayaran awal, HPP, dan laporan; tanggal masa depan ditolak.
- Hapus transaksi khusus owner dari kartu riwayat atau detail nota, dengan dialog konfirmasi.
- Penghapusan nota dan pembayaran dilakukan bersama pengembalian stok serta pencatatan audit; stok nota yang sudah dibatalkan tidak dikembalikan dua kali.
- Penghapusan pesanan yang sudah diterima ke stok POS kopi ditolak untuk menjaga konsistensi stok pelanggan.
- Rules produksi mengizinkan owner menghapus pembayaran; mode pilot tetap memerlukan login dan rules produksi untuk pembatasan akses di server.
- Tambahan pengujian hak owner, konfirmasi penghapusan, serta penerusan dan reset tanggal saat checkout.
- Mulai dokumentasi riwayat perubahan dalam changelog ini.

## 2026-10-31

Developer: Achmad Yukrisna — commit `0d7ce34`

- Harga khusus pelanggan, ekspor produk, dan laporan persediaan.

## 2026-10-18

Developer: achmad_yukrisna — commit `eefaa86`

- HPP rata-rata, saran harga jual, dan pratinjau pada stok masuk.
- Pencegahan barcode produk duplikat.

## 2026-10-16

Developer: Achmad Yukrisna — commit `b5b49a8`

- Penerapan desain `design_ui.pen` ke seluruh halaman.
- Dukungan mode gelap.

## 2026-10-14

Developer: achmad_yukrisna — commit `db6382a`, `0b8b11f`, `5e5acc0`, `c5fbcfe`

- Bundling produk dan harga bundling per isi.
- Tabel produk, filter stok, total stok, dan nilai barang.
- Keterangan isi kemasan dan satuan jual karton/bal/sak.
- Kolom keterangan serta indikator loading pada halaman produk.

## 2026-10-12

Developer: achmad_yukrisna — commit `bf57e9a`, `98985ae`, `97bce3b`, `ef07bdc`, `1892875`, `06dedc8`, `1808775`, `cdbf260`

- POS kopi pelanggan distributor: resep, stok terintegrasi, struk thermal, dan kode premium.
- Ekspor penjualan ke Excel dengan pilihan rentang tanggal, bulan, atau tahun.
- Pengeluaran diperhitungkan dalam laba bersih laporan.
- Pembayaran tempo dengan jatuh tempo serta pemisahan transfer dan QRIS.
- Foto produk berbasis base64 dengan gambar pengganti.
- Header nota mengikuti nama toko dari pengaturan.
- Pengecualian helper BLE Windows dari hosting web agar sesuai batasan paket Spark.
