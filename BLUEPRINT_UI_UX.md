# Blueprint UI/UX: Pengepul Kaduara Barat

**Proyek 2:** sistem cerdas untuk manajemen rantai pasok kelautan, terintegrasi dengan tabungan nelayan dan WhatsApp Gateway.
Dokumen ini mengikuti konsep di `../konsep_terpadu_tabungan_nelayan_modul_ekspedisi.md` dan formatnya sama dengan blueprint Proyek 1 (aplikasi diagnosa penyakit daun). Arah desainnya diambil dari skill `ui-ux-pro-max` (folder `SISTEM CERDAS/.claude/skills`).

---

## 1. Target Pengguna

| Aspek | Proyek 1 (Daun) | Proyek 2 (Pengepul) |
|---|---|---|
| Pengguna | Pelajar/mahasiswa, *digital native* | Pengepul (operator) di pinggir pantai |
| Konteks | Lapangan atau lab, santai | Saat perahu sandar: cepat, tangan basah, layar kena matahari |
| Fokus UX | Kamera kurang dari 2 klik | Input berat cepat dan **anti salah ketik**, uang tercatat rapi |

Akibatnya pada desain:
- tombol dibuat besar (minimal 48dp, numpad 58dp);
- angka berukuran besar dan memakai *tabular figures*;
- kontras tinggi;
- alur dipandu langkah bernomor.

## 2. Style Guide (revisi "kekinian", gaya aplikasi fintech/e-wallet)

- **Gaya:** kartu membulat besar (radius 22–26) tanpa bayangan berat, kartu utama bergradasi biru laut dengan ornamen lingkaran, kotak kaca transparan untuk statistik, menu cepat ikon berwarna ala e-wallet, dan navigasi bawah bersudut membulat. Mendukung **Dark Mode**.
- **Palet "Ocean blue":**
  - Primary **Biru laut `#1D4ED8`** (mode gelap `#8AB4FF`).
  - Gradasi kartu utama dari `#1E3A8A` ke `#0E7490`.
  - Sukses/Tabungan **Hijau `#15803D`**, dengan kartu tabungan bergradasi `#15803D` → `#0F766E`.
  - Peringatan anomali **Amber `#B45309`**.
  - Kritis/Rugi **Merah `#DC2626`**.
  - Latar `#F3F6FB` (terang) / `#0A0F1C` (gelap).
  - Kontras teks ≥ 4.5:1 diatur terpisah untuk tiap mode (`lib/theme.dart`, `StatusColors`).
- **Tipografi:** **Plus Jakarta Sans** (font buatan Indonesia, lisensi OFL), di-*bundle* di `assets/fonts` sehingga tetap tampil saat offline. Judul tebal (w800) dengan *letter spacing* sedikit rapat, dan nominal uang memakai angka tabular. Isi nota tetap memakai Kalam (tulisan tangan).
- **Avatar nelayan:** kotak membulat bergradasi dengan warna tetap per nama, sehingga mudah dikenali.
- **Ikon:** Material *Rounded*, satu keluarga dan satu gaya (garis untuk tab tidak aktif, terisi untuk tab aktif). Tidak memakai emoji sebagai ikon.

## 3. Arsitektur Informasi

Navigasi bawah terdiri dari 5 menu, sesuai batas maksimal yang disarankan:

1. **Beranda**: ringkasan hari ini, stok gudang, dan tabungan.
2. **Timbang**: alur *Inbound* (hulu).
3. **Kirim**: alur *Outbound* (hilir).
4. **Nelayan**: daftar nelayan, saldo, mutasi tabungan, dan penarikan.
5. **Riwayat**: transaksi Masuk dan Keluar, termasuk pesan WA yang pernah dikirim.

## 4. Struktur Layar

### Layar 1: Beranda
- Sapaan dinamis disertai tanggal, serta tombol mode terang/gelap.
- **Kartu hero navy:** total pembelian hari ini, jumlah nota, kg masuk, margin hari ini, dan uang yang masuk tabungan.
- **Dua aksi utama:** *Timbang Setoran* dan *Kirim ke Pabrik*. Keduanya bisa dicapai dengan 1 ketukan.
- Stok gudang per komoditas (*progress bar*), tabungan nelayan (3 saldo teratas), dan aktivitas terbaru.

### Layar 2: Timbang Setoran (Inbound)
Alurnya dipandu dengan 4 langkah bernomor:
1. **Pilih nelayan** (bottom sheet dengan pencarian).
2. **Pilih komoditas**, lalu halaman **Sesi Timbang** terbuka. Alurnya mengikuti kebiasaan di lapangan: **harga bisa berbeda tiap timbangan** sesuai kualitas ikan (mis. timbangan ke-1 `36 kg × 21.000`, ikan berikutnya beda → timbangan ke-2 `21 kg × 20.000`).
   - **Harga timbangan ke-n** diisi sendiri (numpad Rupiah) tepat di atas input berat. Harga terakhir diingat, dan salah ketik harga (kelebihan/kekurangan nol) dicegah.
   - Setelah *Simpan timbangan*, muncul pertanyaan **"Ada timbangan lagi?"** dengan 3 pilihan: **Ya, harga sama**, **Ya, harga beda** (langsung membuka input harga baru), atau **Tidak, selesai**.
   - Daftar timbangan menampilkan `berat × harga = subtotal` per timbangan. Ketuk satu timbangan untuk mengoreksi harganya, atau ikon × untuk menghapusnya.
   - **Rekap per harga** menjumlahkan timbangan yang harganya sama, ditambah total keseluruhan.
3. **Nota**: timbangan dikelompokkan per harga, jadi satu komoditas bisa punya beberapa baris. Tiap baris menampilkan rincian `3x timbang: 8,5 + 6 + 7,2 kg` dan `21,7 kg × Rp 95.000`. Di bawahnya semua dijumlah menjadi satu: **Jumlah timbangan**, **Total berat**, **Jumlah harga**. Ketuk komoditas yang sudah ada di nota untuk menambah timbangan berikutnya.
4. **Tabungan**: *toggle* "Sisihkan ke tabungan" dengan chip Rp 50 rb, Rp 100 rb, 10%, 20%, atau nominal bebas. Tersedia pratinjau saldo setelah setor.
- Bilah bawah selalu terlihat dan berisi Total nota − Tabungan = **Tunai diterima**. Tombol simpan nonaktif dan disertai alasan yang jelas ("Pilih nelayan terlebih dahulu").

### Layar 2b: Nota (gambar + chat)
Setelah *Simpan*, halaman **Nota** terbuka. Halaman yang sama bisa dibuka lagi dari Riwayat lewat tombol "Lihat & kirim nota".
- Isian nota memakai **font tulisan tangan (Kalam, lisensi SIL OFL)** agar terlihat seperti nota yang ditulis manual.
- Nota digambar di atas **template asli MASABI Warehouse** (`assets/nota_template.jpg`, 1414×2000 px), jadi hasilnya sama seperti nota kertas.
- **Hari/Tgl** terisi otomatis dari tanggal transaksi. **Kepada Yth** berisi nama nelayan, nama perahu, dan nomor HP/WA. **Nota No.** berisi nomor transaksi.
- Isi tabel (seperti contoh nota kertas):
  - Baris judul berisi **NO** (nomor urut barang) dan **Nama Barang**.
  - Di bawahnya satu baris rincian per harga: daftar timbangan + jumlah kali timbang (mis. `29 + 30 (2x)`), **Berat** (total kg), **Harga Satuan**, dan **Total** (berat × harga).
  - Barang yang sama dengan harga berbeda tampil sebagai baris rincian terpisah di bawah judul yang sama.
- **Jumlah** berisi total nota. Jika ada potongan tabungan, keterangan "Masuk tabungan" dan "Tunai diterima" ditulis kecil di bawahnya.
- Lebih dari 10 baris otomatis dibagi menjadi beberapa lembar.
- Tombol **Kirim gambar** membuka menu bagikan HP (pilih WhatsApp) dan mengirim gambar PNG nota beserta teks chat. Tombol **Chat WA** membuka chat WhatsApp nelayan (wa.me) dengan teks nota sudah terisi.

### Layar 3: Kirim ke Pabrik (Outbound)
- Setiap komoditas di gudang punya *switch* "ikut kirim", isian **Berat dikirim**, dan **Harga pabrik/kg**. Isian yang belum diisi diberi warna amber.
- **Margin dihitung otomatis** di bilah bawah sesuai rumus konsep: Total uang dari pabrik hari ini − Total uang dibayar ke nelayan hari ini = **Margin hari ini**. Rumusnya juga ditulis di layar.
- Tiap baris komoditas menampilkan selisih harga pabrik terhadap harga beli per kg (Pill hijau "+Rp …/kg" atau merah "Di bawah harga beli") sebagai indikator saja.
- Sopir dan tujuan dipilih dengan *chip*, lalu ditutup dengan tombol **Buat surat jalan & kirim WA**.

### Layar 4: Nelayan & Tabungan
- Total tabungan semua nelayan, pencarian, daftar nelayan beserta saldo, dan tombol FAB "Tambah nelayan".
- **Detail nelayan:** saldo, tombol *Tarik tabungan* (tidak bisa melebihi saldo), mutasi tabungan, dan riwayat setoran.

### Layar 5: Riwayat
- *Segmented button* Masuk (nelayan) / Keluar (pabrik), dikelompokkan per hari.
- Kartu dapat dibuka untuk melihat rincian. Tersedia tombol "Lihat & kirim nota" / "Lihat surat jalan", dan baris yang ditandai anomali diberi ikon peringatan.
- Tombol ikon tabel di kanan atas: **Ekspor laporan Excel** (Hari ini / 7 hari / Bulan ini / Semua data). File `.xlsx` dibagikan lewat menu bagikan (WA, Drive, email).

### Layar 6: Keuangan (dari Beranda)

Dibuka lewat menu cepat **Keuangan** atau tombol "Lihat keuangan" di kartu utama Beranda.

- Pilihan periode **Hari / Bulan / Tahun**, dengan tombol ◀ ▶ untuk berpindah periode.
- Kartu utama menampilkan **Margin** (uang pabrik − bayar nelayan) beserta perbandingan naik/turun dari periode sebelumnya, lalu rincian uang dari pabrik dan uang yang dibayar ke nelayan.
- **Grafik progres**: 7 hari terakhir (mode Hari), per hari (mode Bulan), atau per bulan (mode Tahun). Ukuran yang ditampilkan bisa dipilih: Margin, Pembelian, Pendapatan, atau Berat. Ketuk batang untuk membaca nilainya. Margin negatif digambar ke bawah garis nol dengan warna oranye.
- Ringkasan: berat masuk dan dikirim, jumlah nota dan kali timbang, rata-rata harga beli, serta tabungan masuk dan ditarik.
- Pembelian per komoditas dan 5 nelayan dengan setoran terbesar.
- Perhitungan ada di `lib/data/finance.dart` (`FinanceCalculator`). Data contoh berisi ±5 bulan ke belakang agar grafik langsung terisi.

### Komponen bersama: Pemilih Hari Kerja

Tampil di Beranda, Timbang, dan Kirim (`lib/widgets/day_bar.dart`), supaya transaksi yang terlewat tetap bisa dicatat ke tanggal yang benar.

- Tombol ◀ ▶ berpindah satu hari. Ketuk tanggal untuk membuka kalender berbahasa Indonesia.
- Transaksi baru masuk ke hari yang dipilih, dan ringkasan pembelian serta margin dihitung untuk hari itu.
- Jika yang dipilih bukan hari ini, bilah berubah menjadi amber, muncul keterangan "Bukan hari ini — nota baru bertanggal …", dan tersedia tombol **Ke hari ini**.
- Hari kerja tidak disimpan ke database, jadi selalu kembali ke hari ini setiap aplikasi dibuka.

## 5. Komponen "Sistem Cerdas"

| Fitur | Cara kerja | Tampilan di UI |
|---|---|---|
| **Deteksi anomali berat** | Skor-z terhadap riwayat setoran per komoditas, ditambah batas fisik (mis. rajungan maks 30 kg) | Banner amber (z ≥ 2) atau merah (z ≥ 3 / melebihi batas) muncul **langsung saat mengetik** |
| **Cek salah ketik harga** | Rasio harga input terhadap harga acuan (harga terakhir); ≥3× atau ≤⅓ dianggap salah nol | Input dicegah dan diberi usulan "Maksudnya Rp 95.000?" |
| **Koreksi titik desimal** | Jika `berat ÷ 10` (atau `× 10`) masuk rentang normal | Tombol "Maksudnya 8,5 kg?" yang memperbaiki angka dengan 1 ketukan |
| **Pencegahan data tidak wajar** | Hasil kritis **mencegah** penyimpanan, sesuai konsep | Tombol simpan nonaktif dengan pesan "Angka tidak wajar — perbaiki dulu untuk melanjutkan". Hasil peringatan (amber) tetap boleh disimpan dan barisnya diberi tanda "Ditandai anomali" |
| **Hitung margin otomatis** | Total uang dari pabrik − total uang dibayar ke nelayan pada hari yang sama (rumus konsep) | Margin hari ini di layar Kirim & Beranda, margin hari itu di Riwayat. Peringatan bila harga pabrik di bawah harga beli |
| **Pesan WhatsApp** | Teks nota & surat jalan dibuat otomatis dari template. Belum tersambung ke API WA Gateway | **Nota:** halaman Nota dengan tombol "Kirim gambar" (menu bagikan) dan "Chat WA" (wa.me dengan teks terisi); operator tetap menekan kirim. **Surat jalan:** pratinjau bubble WhatsApp (mode simulasi) |

## 6. Alur Pengguna (Skenario Konsep)

1. Perahu Pak Budi sandar. Buka **Timbang**, lalu pilih *Budi Santoso*.
2. Ketuk *Rajungan Super*, isi harga per kg (mis. Rp 95.000), lalu ketik `85`. Sistem **mencegah** penyimpanan ("Melebihi batas wajar…") dan mengusulkan **8,5 kg**. Ketuk usulan tersebut, lalu *Simpan timbangan ke-1*. Saat ditanya "Ada timbangan lagi?", pilih *Ya* untuk keranjang berikutnya, lalu *Tidak, selesai*. Nota menjumlahkan semua timbangan.
3. Nyalakan *Sisihkan ke tabungan*, pilih **Rp 100 rb**.
4. *Simpan & kirim nota WA*. Halaman Nota terbuka. Tekan *Kirim gambar* atau *Chat WA* untuk mengirim nota beserta teks: Nota / Masuk Tabungan / Tunai Diterima / Saldo (Rp 1.500.000, sesuai contoh di konsep).
5. Sore hari, buka **Kirim**, isi harga pabrik, dan margin langsung terlihat. Lalu *Buat surat jalan & kirim WA* ke Cak Rofik.

## 7. Checklist Pre-Delivery (`ui-ux-pro-max/references/pro-rules.md`)

- [x] Tidak ada emoji sebagai ikon; satu keluarga ikon (Material Rounded)
- [x] Target sentuh ≥ 48dp; tombol numpad 58dp
- [x] Ada umpan balik saat ditekan (ripple + haptic pada numpad)
- [x] Status nonaktif jelas, disertai alasannya
- [x] Kontras ≥ 4.5:1 diperiksa terpisah untuk mode terang & gelap
- [x] Label aksesibilitas pada tombol ikon, numpad, dan *live region* untuk peringatan anomali
- [x] Numpad bisa di-*scroll* di layar pendek/landscape (tidak *overflow*)
- [x] Konten tidak tertutup bilah bawah yang tetap
- [ ] Diuji di HP Android fisik dengan ukuran teks sistem terbesar

## 8. Penyimpanan Data

Pola **lokal dulu (offline-first)**: data utama disimpan di HP dengan SQLite, sedangkan Excel hanya dipakai sebagai laporan.

| Bagian | File | Isi |
|---|---|---|
| Database | `lib/data/database.dart` | Membuat tabel, menulis transaksi (dalam *transaction*), dan memuat ulang semua data |
| State | `lib/app_state.dart` | Data dipegang di memori. Setiap perubahan diantrekan ke database lewat `_persist`. Stok dan riwayat berat dihitung ulang dari transaksi saat aplikasi dibuka |
| Laporan | `lib/data/excel_export.dart` | 6 sheet: Rekap Harian (margin), Nota Setoran, Rincian Timbang, Pengiriman, Mutasi Tabungan, Saldo Nelayan |

Tabel SQLite:

- `fishers`: data nelayan dan saldo tabungan
- `inbounds` → `inbound_lines` (satu baris per harga) → `weighings` (setiap kali timbang)
- `shipments` → `shipment_lines`: harga pabrik dan harga beli rata-rata
- `savings_ledger`: mutasi setor/tarik dengan saldo setelahnya
- `settings`: tema dan harga terakhir per komoditas

Komoditas tetap didefinisikan di kode sebagai data master. Saat pertama kali dibuka, database masih kosong sehingga diisi data contoh. Di Android file database tersimpan di folder data aplikasi, sedangkan di Web tersimpan di IndexedDB (`sqflite_databases`).

## 9. Langkah Lanjut

- Backup/sinkron ke cloud (Supabase atau Firebase) agar catatan tabungan nelayan aman kalau HP rusak atau hilang.
- Sambungkan `inboundMessage` / `shipmentMessage` ke API WA Gateway (mis. Fonnte/Wablas).
- Halaman pengaturan harga beli per komoditas.
