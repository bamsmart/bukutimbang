# BukuTimbang: rancangan aplikasi pengepul karet/sawit

28 Desember 2026 · Bams

## Ringkasan

BukuTimbang layak dibangun, dengan syarat dimulai dari karet dan dari pencatatan yang rapi, bukan dari pasar harga. Rilis pertamanya memuat dua mode: Mode Pengepul dan Mode Kebun.

- **Peluang:** aplikasi untuk toke sawit sudah banyak, sedangkan pencatatan timbang karet hampir belum ada.
- **Kelemahan utama:** spreadsheet awal belum mengenal potongan berat, bayar sebagian, potong utang, dan kerja tanpa sinyal. Rancangan ini menambahkannya.
- **Pembeda:** anggota bisa memeriksa notanya sendiri, dan utang terpotong otomatis dari hasil timbang.
- **Pemilik lahan di luar kota:** memantau hasil dan penghasilan bersih kebun lewat aplikasi yang sama, termasuk saat penggarap menjual ke pengepul lain.
- **Teknologi:** Flutter, SQLite di HP, dan Supabase. Biaya layanan US$0 saat uji coba, sekitar US$74 per bulan setelah dipakai rutin.
- **Langkah pertama:** bangun inti bersama, dengan potongan yang bisa diatur sendiri oleh pengepul.

## Ide besar

**Setiap kilogram yang dijual tercatat sekali, dengan angka yang sama bagi pengepul, penggarap, dan pemilik lahan.** Fitur yang tidak menguatkan salah satu dari lima janji berikut ditunda.

| Janji | Yang mewujudkannya | Tandanya berhasil |
| --- | --- | --- |
| Angkanya sama untuk semua pihak | Nota terkunci, foto, tombol cocok atau sanggah | Total nota sama dengan buku tulis selama empat minggu |
| Utang tidak lupa dan tidak memotong hak orang lain | Buku kas, batas potong utang | Saldo tiap anggota sama dengan bukunya |
| Pemilik yang jauh tahu hasil kebunnya | Riwayat lahan, hasil wajar dan realita, pengingat jadwal kosong | Setiap penjualan punya bukti, dan yang kosong langsung terlihat |
| Pemilik tahu penghasilan bersihnya | Bagi hasil, biaya tahunan, grafik bulanan | Angka bersih bisa ditelusuri sampai ke nota |
| Tetap berguna tanpa sinyal dan tanpa pihak lain | Data di HP, Mode Pengepul dan Mode Kebun yang bisa berdiri sendiri | Satu hari kerja selesai tanpa internet |

## Nama aplikasi

Nama aplikasinya **BukuTimbang**, dipilih pada 28 Desember 2026. Nama ini langsung menjelaskan fungsinya: pengganti buku tulis untuk catatan timbangan, baik milik pengepul maupun kebun. Usulan judul di toko aplikasi: "BukuTimbang: Karet & Sawit".

Sebelum rilis, periksa ketersediaan nama di pangkalan data merek DJKI, Play Store, dan domain. Pencarian web 28 Desember 2026 tidak menemukan aplikasi pengepul bernama sama, tetapi itu bukan pemeriksaan merek.

ID aplikasi Android: `com.yubana.bukutimbang`. ID ini tidak bisa diganti setelah aplikasi terbit di Play Store.

## Ide awal di spreadsheet

Spreadsheet [Daftar Aplikasi](https://docs.google.com/spreadsheets/d/19obIOwhr4vqOZb98JUe7HtfTnhSm-OYSJiieYjVmkOg/edit) sudah menangkap inti usaha: menimbang, menghitung uang, dan mengingat utang. Kolom Flow/Alur masih kosong, dan contoh datanya baru karet (“Timbangan Karet”, “Rumah Yu Sri”).

| Bagian | Yang sudah tertulis | Yang belum terjawab |
| --- | --- | --- |
| Pengepul (10 fitur) | Login Google, bisnis dan anggota, rencana harga, catat timbangan, rekap, grafik, keaktifan, daftar belum dibayar | Penjualan ke pabrik, potongan berat, biaya, laba |
| Anggota (5 fitur) | Hasil timbang langsung, riwayat per tengkulak, harga tengkulak sekitar, utang dan jatuh tempo | Siapa yang mengizinkan harga ditampilkan, cara menyanggah catatan yang salah |
| Undang anggota | Pilih nomor WA dari kontak, kirim link, anggota konfirmasi, status AKTIF | Anggota tanpa smartphone atau tanpa akun Google |
| Catat timbang | Tempat, tanggal, harga, anggota, foto, kg, total, status bayar | Beberapa kali timbang dalam satu nota, kualitas, koreksi, bayar sebagian |
| Utang | Jumlah, tempo, foto, pembayaran | Potong utang langsung dari hasil timbang |

## Kelebihan dan kelemahan

Idenya kuat karena berangkat dari kebiasaan nyata di lapangan. Kelemahan terbesarnya ada di hitungan uang: spreadsheet awal belum bisa menghasilkan nota yang sama dengan nota kertas pengepul.

### Kelebihan

- **Masalahnya nyata.** Pinjaman membuat petani terikat pada pembeli. Dalam [studi di Muaro Jambi](https://media.neliti.com/media/publications/43745-ID-faktor-faktor-yang-mempengaruhi-perbandingan-harga-petani-karet-dalam-menjual-ka.pdf) (data 2013), toke memberi pinjaman di depan, sedangkan pasar lelang tidak.
- **Dua sisi dalam satu catatan.** Anggota ikut melihat hasil timbang, jadi selisih bisa ketahuan hari itu juga.
- **Karet masih jarang digarap.** Aplikasi pengepul yang saya temukan hampir semuanya khusus sawit.
- **Undangan lewat WA** cocok dengan cara pengepul dan petani sudah berkomunikasi.
- **Foto timbangan** memberi bukti saat ada selisih.

### Kelemahan

| Kelemahan | Akibatnya | Perbaikan |
| --- | --- | --- |
| Total hanya kg × harga | Potongan air, tara, dan sortasi dihitung di luar aplikasi, nota tidak cocok | Rumus per komoditas: bruto, tara, potongan, netto |
| Status hanya BELUM DIBAYAR atau LUNAS | Bayar sebagian dan potong utang tidak bisa dicatat | Buku kas per anggota, status dihitung dari saldo |
| Tidak ada mode tanpa sinyal | Aplikasi berhenti dipakai di kebun | Simpan di HP dulu, kirim saat ada sinyal |
| Anggota wajib daftar | Anggota tanpa smartphone tidak tercatat | Pengepul bisa mencatat anggota tanpa akun |
| Tidak ada koreksi dan jejak perubahan | Angka bisa diubah diam-diam, kepercayaan hilang | Nota terkunci, koreksi lewat nota pembatalan |
| Tidak ada penjualan dan biaya | Pengepul tidak tahu labanya | Catat jual ke pabrik, susut, dan biaya |
| Harga tengkulak sekitar terbuka untuk anggota | Pengepul enggan memakai aplikasi yang membuka harganya ke pesaing | Harga hanya tampil bila pengepul mengizinkan |
| Peran “ketua cabang” muncul tanpa penjelasan | Hak akses tidak jelas | Tetapkan lima peran: pemilik bisnis, petugas timbang, anggota, penggarap, pemilik lahan |

## Aplikasi sejenis

Pasar sawit sudah terisi, sedangkan untuk karet saya hanya menemukan satu aplikasi pengepul, itu pun aplikasi info harga dari penelitian kampus. Pencarian ini lewat web dan toko aplikasi, jadi aplikasi kecil bisa saja terlewat.

| Aplikasi | Untuk siapa | Yang menonjol | Celah dibanding ide ini |
| --- | --- | --- | --- |
| [TokeSawit (Inti PHP)](https://play.google.com/store/apps/details?id=com.intiphp.tokesawit) | Toke sawit | Bruto, tara, potongan, brondolan, mode offline, struk thermal, timbangan Bluetooth, multi cabang. 100+ unduhan | Khusus sawit; mode anggota tidak disebut |
| [TokeSawit (tokesawit.com)](https://tokesawit.com/) | Toke sawit | Utang dan cicilan, laporan, notifikasi WA. Rp200.000 per bulan atau Rp1.250.000 per tahun | Khusus sawit; mode offline dan akses petani tidak disebut |
| [TOKEsawit dan RAMsawit](https://tokesawitpro.com/) | Toke dan pemilik RAM | Harga harian, laba rugi, gaji karyawan | Fitur pemilik butuh internet; utang petani tidak disebut |
| [SawitApp](https://play.google.com/store/apps/details?id=id.nusaapps.sawitapp) | Pengepul sawit | Pemasok, sopir, beli dan jual ke pabrik, pinjaman, struk. 50+ unduhan | Berisi iklan; mode anggota tidak disebut |
| [AgenPRO](https://apps.apple.com/sb/app/agenpro/id6504548403) | Agen pemasok SawitPRO | Harga per pabrik, truk, peta petani, poin hadiah | Terikat ekosistem satu perusahaan |
| [PemPem](https://play.google.com/store/apps/details?id=com.pemPem) | Petani dan pembeli sawit | Pasar digital, jemput buah, bayar nontunai. 50 ribu+ unduhan | Menghubungkan petani ke pembeli, bukan buku catatan pengepul |
| [KoltiTrace](https://www.koltiva.com/post/empowering-farmers-enabling-markets-koltiva-s-cross-commodity-traceability-system) | Perusahaan dan rantai pasok | Ketelusuran sawit, karet, kopi, kakao, kelapa | Dirancang untuk perusahaan, terlalu berat untuk pengepul desa |
| [Pegaret OKU](https://journal.unmaha.ac.id/index.php/jsim/article/download/116/104/504) | Penjual getah karet | Info harga dan daftar pengepul (penelitian 2022) | Tidak mencatat timbangan atau utang |
| [BukuWarung](https://teknologi.bisnis.com/read/20260127/84/1947604/bukuwarung-cetak-60-juta-transaksi-pada-2025-punya-8-juta-pengguna) | UMKM umum | Pembayaran digital dan pinjaman modal, 8 juta pengguna, 250 ribu aktif | Tidak mengenal timbangan dan potongan |

Tiga produk sawit memakai nama “TokeSawit”, jadi hindari nama yang mirip. Pembeda yang layak dikejar: **karet lebih dulu, anggota bisa memeriksa notanya sendiri, dan utang terpotong otomatis dari hasil timbang.** Ketiganya belum saya temukan dalam satu aplikasi.

## Fitur yang seharusnya ada

Rilis pertama memuat **Mode Pengepul dan Mode Kebun sekaligus**, dalam satu aplikasi. Keduanya memakai inti yang sama, jadi lahan, nota, dan perhitungannya cukup dibuat sekali. Tanda (baru) berarti belum ada di spreadsheet.

### Tahap 1: rilis pertama, dua mode

**Inti bersama, dibangun paling dulu**

- Masuk dengan Google, lalu pilih peran: pengepul, pemilik lahan, atau penggarap; anggota masuk lewat tautan undangan
- Jalan penuh tanpa sinyal (baru)
- Nota: bruto, tara, potongan, netto, harga, dan foto (baru, foto sudah ada di spreadsheet)
- Data lahan, kode lahan, dan bagi hasil (baru)
- Koreksi nota dengan jejak perubahan (baru)
- Persetujuan data pribadi dan hapus akun (baru)
- Pemberitahuan di HP untuk pemilik lahan dan penggarap (baru)

**Mode Pengepul**

- Bisnis dan tempat timbang, nama dan isinya bisa diubah
- Daftar anggota, termasuk yang tidak punya akun (baru)
- Harga per hari atau per periode, bisa berbeda per kualitas
- Pengaturan potongan: nama, cara hitung, dan berlaku untuk siapa (baru)
- Sesi timbang dengan beberapa kali timbang per anggota (baru)
- Daftar sesi timbang, dan rekap kg serta rupiah per anggota
- Utang, cicilan tunai, bayar sebagian, dan potong utang dari hasil timbang (baru)
- Daftar anggota yang belum dibayar
- Halaman nota dari tautan WA: anggota memeriksa kg dan foto, lalu menekan cocok atau sanggah (baru)
- Grafik kg dan harga per bulan
- Nota lewat WA; printer thermal Bluetooth bila waktunya cukup (baru)

**Mode Kebun**

- Laporan panen: foto hasil, foto nota, kg, potongan, harga (baru)
- Status bukti dan konfirmasi "uang diterima" dari pemilik (baru)
- Beranda pemilik: hasil wajar dan realita per kebun, bagi hasil, nota terakhir (baru)
- Pengingat jadwal kosong (baru)
- Kalender kebun: pengingat pemupukan, penyiangan, dan perawatan lain (baru)
- Biaya operasional tahunan per lahan, anggaran dan realisasi, dengan foto nota (baru)
- Izin belanja, bayar toko langsung, serah terima barang, dan tarif upah (baru)
- Status lahan, penggarap diganti atau diberhentikan, dan penyelesaian akhir (baru)
- Laporan penghasilan bersih per kebun, dengan grafik pemasukan dan pengeluaran per bulan (baru)
- Kasbon penggarap ke pemilik lahan: diajukan, dijawab, diterima, lalu dicicil, dengan foto kesepakatan bila ada (baru)
- Kabar mingguan, poin rajin, dan bonus penggarap (baru)

**Penghubung dua mode:** saat pengepul memindai kode lahan, notanya langsung masuk ke Mode Kebun.

Di tahap 1, Mode Pengepul memakai rumus karet. Mode Kebun sudah menerima karet dan sawit, karena angkanya disalin dari nota pengepul.

Bila waktunya mepet, yang digeser lebih dulu adalah printer, lalu grafik Mode Pengepul. Nota, buku kas, bukti, dan laporan bersih tidak digeser.

### Tahap 2: anggota dan laba

- Halaman anggota lengkap: riwayat dan grafik per pengepul, sisa utang dan cicilan, hasil timbang yang sedang berlangsung selama HP pengepul bersinyal
- Petugas timbang dengan hak terbatas, dan pengingat tera timbangan (baru)
- Penjualan ke pabrik, susut berat, biaya angkut, laba per sesi (baru)
- Keaktifan anggota setahun, misalnya 12 dari 15 kali timbang
- Anggota mengajukan kasbon ke pengepul dari halaman anggota (baru)
- Pengingat jatuh tempo utang, dan kabar WA setiap ada pembayaran
- Pembenaran nota lewat WA oleh pengepul yang tidak memakai aplikasi, tautannya dikirim pemilik lahan (baru)
- Akses pemilik lahan dari iPhone (baru)
- Laporan bulanan PDF dan ekspor Excel (baru)
- Foto titik kebun yang dipilih acak, setiap bulan dan setelah pekerjaan kebun (baru)

### Tahap 3: setelah dipakai rutin

- Mode sawit lengkap: brondolan, jumlah tandan, sortasi, data truk (baru)
- Harga tengkulak sekitar, hanya dari pengepul yang setuju tampil
- Beberapa cabang dan peran ketua cabang
- Timbangan digital Bluetooth (baru)
- Lokasi dan legalitas kebun untuk ketelusuran (baru)
- Patokan hasil dari kebun sekitar yang setuju berbagi data (baru)
- Peta kehijauan kebun dari satelit (baru)

**Tunda dulu:** pembayaran digital di dalam aplikasi, pinjaman berbunga, dan pasar jual beli. Ketiganya menambah urusan izin dan risiko uang sebelum pencatatan dasarnya terbukti dipakai.

## Rancangan aplikasi

Semua angka uang berasal dari tiga catatan yang tidak bisa dihapus: nota timbang, buku kas antara dua pihak, dan biaya kebun.

```mermaid
flowchart LR
    A["Buka sesi<br/>tempat dan harga"] --> B["Timbang<br/>kg, potongan, foto"]
    B --> C["Nota terkunci<br/>dikirim lewat WA"]
    C --> D{"Angka cocok?"}
    D -- "tidak: buat nota koreksi" --> C
    D -- ya --> E["Bayar<br/>tunai, potong utang"]
    E --> F["Jual ke pabrik<br/>kg jual dan susut"]
    F --> G["Laba sesi<br/>jual, beli, biaya"]
```

Nota yang salah tidak diedit. Pengepul membuat nota koreksi, dan keduanya tetap terlihat. Penjualan ke pabrik dan laba masuk tahap 2.

Nota punya dua bagian: hasil timbang (kg, potongan, harga, nilai) dan pembayaran (potong utang, tunai). Gambar nota untuk anggota memuat keduanya. Tautan nota dan pemilik lahan hanya mendapat bagian hasil timbang, supaya utang pribadi tidak terbuka.

### Peran

| Peran | Bisa | Tidak bisa |
| --- | --- | --- |
| Pemilik bisnis | Semua hal di bisnisnya, termasuk harga, laba, dan anggota | Menghapus nota yang sudah terkunci |
| Petugas timbang | Menimbang dan membuat nota | Mengubah harga, melihat laba |
| Anggota | Melihat nota, riwayat, dan utangnya sendiri; menyanggah angka | Melihat data anggota lain |
| Penggarap | Mencatat panen, nota, pekerjaan, dan biaya di lahan yang digarapnya; melihat bagi hasilnya | Mengonfirmasi uang atas nama pemilik, mengubah laporan terkirim tanpa koreksi |
| Pemilik lahan | Melihat nota, foto, dan bagi hasil dari lahannya; mengatur penggarap; mengisi angka dari foto nota | Mengubah nota pengepul, melihat utang pribadi penggarap |

Satu akun boleh punya beberapa peran. Penggarap yang menjual ke pengepul BukuTimbang juga tercatat sebagai anggota di bisnis itu. Pemilik yang menggarap kebunnya sendiri memakai Mode Kebun tanpa bagi hasil.

### Cara menghitung nota

Karet dan sawit memakai rumus berbeda, jadi komoditas dipilih saat membuat bisnis. Angka di bawah hanya contoh.

| Langkah | Karet | Sawit |
| --- | --- | --- |
| Berat awal | Timbang 52,4 + 47,6 = 100 kg | Bruto 1.850 − tara 650 = 1.200 kg |
| Potongan | 5% air = 5 kg | 5% sortasi = 60 kg |
| Netto | 95 kg | 1.140 kg |
| Harga | Rp14.000 per kg | Rp2.600 per kg |
| Nilai | Rp1.330.000 | Rp2.964.000 |
| Potong utang | Rp300.000 | Rp500.000 |
| Dibayar tunai | **Rp1.030.000** | **Rp2.464.000** |

Besar potongan diatur di pengaturan bisnis dan selalu tercetak di nota. Untuk sawit, asosiasi petani pernah melaporkan [potongan pabrik 7–15%](https://ekonomi.bisnis.com/read/20220610/12/1542176/sadis-harga-tbs-sawit-petani-ditekan-timbangan-dipotong) pada 2022. Untuk karet, [kadar karet kering dan mutu](https://sumsel.idntimes.com/news/sumatra-selatan/posisi-tawar-petani-karet-di-sumsel-lemah-ini-solusinya-00-pbgds-d3c7db) ikut menentukan harga, jadi sediakan harga per kualitas.

Bila nota terhubung ke lahan bagi hasil, potong utang dibatasi sampai bagian penggarap, bukan sampai nilai nota. Persentase bagi hasil ikut tersimpan di kode lahan, sehingga batas ini jalan tanpa sinyal, lalu diperiksa ulang saat tersambung.

### Pengaturan potongan

Potongan diatur sendiri oleh pemilik bisnis dan bisa diubah kapan saja, tanpa memperbarui aplikasi. Tidak ada angka potongan yang ditanam di dalam kode.

| Pengaturan | Pilihan |
| --- | --- |
| Nama potongan | Bebas, misalnya Air, Kotoran, Karung, Sortasi; boleh lebih dari satu |
| Cara hitung | Persen dari berat, kg tetap per timbangan, atau kg per karung |
| Berlaku untuk | Seluruh bisnis, satu tempat, satu kualitas, atau satu anggota |
| Mulai berlaku | Hari ini atau tanggal tertentu |
| Pembulatan kg | Tanpa pembulatan, 0,1 kg, atau 1 kg terdekat |
| Ubah saat menimbang | Dilarang, atau boleh dengan alasan dan batas tertinggi |

Contoh ilustrasi: berat setelah tara 100 kg, air 5%, dan 2 karung masing-masing 0,5 kg. Potongannya 5 + 1 = 6 kg, jadi netto 94 kg.

- Semua persen dihitung dari berat setelah tara, lalu dijumlahkan dengan potongan kg. Persen tidak dihitung bertingkat.
- Bila satu nama potongan punya beberapa aturan, yang paling khusus dipakai: anggota, lalu kualitas, lalu tempat, lalu bisnis.
- Bisnis baru mulai tanpa potongan. Nota menulis "tanpa potongan" sampai aturannya diisi.
- Nota menampilkan nama, besar aturan, dan kg tiap potongan, supaya anggota bisa memeriksanya.
- Aturan baru hanya berlaku untuk timbangan berikutnya. Nota yang sudah terkunci tidak berubah.
- Setiap perubahan aturan menyimpan siapa yang mengubah, kapan, serta nilai lama dan barunya.
- Di Mode Kebun, penggarap mengisi potongan sesuai nota pengepul. Aplikasi menawarkan potongan terakhir dari pengepul yang sama.

### Alur tiap fitur

Tabel ini bisa disalin ke kolom Flow/Alur di spreadsheet.

| Fitur | Alur |
| --- | --- |
| Masuk | Buka aplikasi → Masuk dengan Google → belum punya bisnis: buat bisnis, sudah punya: beranda |
| Buat bisnis | Nama bisnis → komoditas → tempat timbang pertama → potongan bawaan → selesai; nama dan tempat bisa diubah kapan saja |
| Undang anggota | Pilih satu kontak → anggota langsung bisa ditimbang → kirim tautan WA → anggota konfirmasi → AKTIF |
| Atur potongan | Pengaturan → Potongan → nama → cara hitung dan besarnya → berlaku untuk siapa → tanggal mulai → lihat contoh hitungan → simpan |
| Rencana harga | Pilih hari ini atau rentang minimal 7 hari → isi harga per kualitas → simpan → terisi otomatis saat menimbang |
| Catat timbang | Buka sesi → pilih anggota → isi kg, ulangi bila perlu → foto → periksa netto dan total → kunci nota |
| Bayar | Buka nota → aplikasi menampilkan sisa utang → isi potongan utang → isi tunai → status berubah sendiri |
| Tambah utang | Pilih anggota → jumlah → jatuh tempo → foto bila ada → simpan → saldo utang naik |
| Bayar utang tunai | Pilih anggota → jumlah → foto bila ada → simpan → saldo utang turun |
| Belum dibayar | Beranda → Belum dibayar → urut dari yang terlama → bayar atau kirim kabar WA |
| Rekap | Laporan → pilih sesi atau anggota → total kg, rupiah, sudah dan belum dibayar |
| Anggota melihat nota | Buka tautan WA → lihat kg, foto, potongan, total → cocok atau sanggah |

### Layar utama

1. **Beranda:** total kg dan rupiah hari ini, tombol besar Timbang, jumlah belum dibayar, status sinkron
2. **Timbang:** papan angka besar, total berjalan, tombol foto; harus nyaman dipakai satu tangan di bawah matahari
3. **Nota:** rincian, bagikan ke WA, cetak, buat koreksi
4. **Anggota:** cari nama, saldo utang, riwayat, keaktifan
5. **Laporan:** rekap, grafik kg dan harga; laba dan ekspor di tahap 2

Lima layar di atas milik pengepul. Penggarap cukup tiga: **Beranda** dengan tombol Panen, pekerjaan berikutnya, dan bagi hasil; **Panen** untuk foto dan nota; **Riwayat**. Layar pemilik lahan ada di bagian Pemantauan lahan.

### Data inti

| Tabel | Isi penting |
| --- | --- |
| akun | Akun Google, nomor WA, kontak pemulihan |
| bisnis, tempat, peran\_pengguna | Komoditas, lokasi timbang, siapa boleh apa |
| anggota | Nama, nomor WA, akun (boleh kosong), status undangan |
| harga | Tempat, kualitas, berlaku dari dan sampai, harga per kg |
| aturan\_potongan | Bisnis, tempat, kualitas, atau anggota; nama, cara hitung, besar, berlaku dari dan sampai, pengubah |
| sesi\_timbang | Tempat, tanggal, petugas, status buka atau tutup |
| nota | Sesi, anggota, total, status (draf, harga menyusul, terkunci, dibatalkan), cocok atau disanggah, nota yang dikoreksi |
| timbangan | Nota, bruto, tara, potongan, netto, kualitas, harga saat itu, foto |
| potongan\_timbangan | Timbangan, nama potongan, cara hitung, besar, kg hasil hitungan, alasan bila diubah |
| nota\_luar | Foto nota kertas, pengepul, tanggal, kg, potongan, harga, pencatat, nomor yang membenarkan |
| nota\_lahan | Nota atau nota luar, lahan, kg, nilai, label sumber, status bukti |
| buku\_kas | Dua pihak (pengepul dan anggota, atau penggarap dan pemilik lahan), jenis, jumlah, nota terkait |
| setoran | Garapan, jumlah, bukti, status dikirim, diterima, atau berselisih |
| penjualan, biaya | Pabrik, kg diterima, harga jual, ongkos |
| lahan | Nama kebun, komoditas, luas, tahun tanam, pemilik, kode, batas hari kosong, status |
| garapan | Lahan, penggarap, aturan bagi hasil, cara bayar bagian pemilik, berlaku dari dan sampai, status |
| panen, panen\_nota | Lahan, foto hasil, berat kebun, waktu, lokasi, status (dijual, ditahan, hilang), kg per nota |
| patokan\_hasil | Lahan, bulan, kg wajar, asal patokan, alasan bila realita di bawahnya |
| jadwal\_kebun | Lahan, pekerjaan, jarak ulang, tanggal berikutnya, perkiraan biaya, status |
| biaya\_kebun | Lahan, pekerjaan, jumlah, penanggung, tanggal bayar, tanggal pakai, operasional atau investasi, foto nota |
| barang\_kebun | Lahan, nama barang, pemegang, sudah kembali atau belum |
| penyelesaian | Garapan, sisa bagian, penggantian biaya, pinjaman, persetujuan kedua pihak |

Tabel ini hanya ringkasan. Nama kolom dan rumus yang pasti ada di [skema-data.md](skema-data.md), sedangkan tugas pengerjaannya ada di [daftar use case](usecase/README.md).

Jenis utama di buku kas: nilai panen, utang baru, potong utang, cicilan tunai, bayar tunai, uang muka, titipan, bagian pemilik, penggantian biaya, pinjaman, pembulatan, dan pembalik.

Tiga aturan yang tidak boleh dilanggar:

- Harga dan potongan disalin ke tiap timbangan, sehingga perubahan besok tidak mengubah nota lama.
- Uang disimpan sebagai rupiah bulat dan berat sebagai gram, supaya tidak ada selisih pembulatan.
- Setiap catatan mendapat nomor unik di HP, supaya data yang terkirim dua kali tidak tercatat ganda. Jam HP, jam server, dan kode HP ikut disimpan.

Daftar 110 kasus khusus beserta solusinya ada di [edge-cases.md](edge-cases.md).

## Pemantauan lahan jarak jauh

Pemilik lahan di luar kota memantau hasil lewat BukuTimbang yang sama, bukan aplikasi terpisah. Riwayat melekat pada **lahan**, sehingga tetap utuh walau penggarap menjual ke beberapa pengepul.

```mermaid
flowchart LR
    A["Pengepul BukuTimbang<br/>pindai kode, nota otomatis"] --> D["Riwayat lahan<br/>kg, harga, label sumber"]
    B["Pengepul tanpa aplikasi<br/>foto nota, dibenarkan lewat WA"] --> D
    C["Tidak ada nota<br/>jadwal kosong memicu pertanyaan"] --> D
    D --> E["Pemilik lahan<br/>kabar, rekap, bagi hasil"]
```

Aplikasi tidak bisa mencegah penjualan diam-diam. Yang bisa dilakukan adalah membuat penjualan resmi mudah dicatat dan kekosongan cepat terlihat.

### Tiga sumber catatan

Setiap nota di riwayat lahan membawa label asalnya, supaya pemilik tahu seberapa kuat buktinya.

| Label | Asal | Kekuatan bukti |
| --- | --- | --- |
| Dari pengepul | Pengepul memindai kode lahan saat menimbang di BukuTimbang | Paling kuat: nota terkunci dan berfoto |
| Dibenarkan pengepul | Penggarap memotret nota kertas, pengepul membenarkan angkanya lewat tautan WA dari pemilik | Sedang: dua pihak menyetujui angka yang sama |
| Dicatat sendiri | Penggarap memotret nota kertas, belum ada pembenaran | Lemah: pemilik perlu memeriksa fotonya |

Pembenaran lewat WA masuk tahap 2, jadi sampai saat itu nota kertas berlabel "Dicatat sendiri" beserta nama pencatatnya. Tautannya dikirim pemilik, bukan penggarap, supaya penggarap tidak bisa membenarkan notanya sendiri. Pemilik perlu menelepon nomor pengepul itu sekali sebelum memakainya.

### Alur

| Fitur | Alur |
| --- | --- |
| Daftarkan lahan | Pemilik masuk → nama kebun, komoditas, luas, umur tanaman → aturan bagi hasil → undang penggarap lewat WA → penggarap setuju → kode lahan terbit |
| Jual ke pengepul BukuTimbang | Penggarap menunjukkan kode → pengepul memindai → timbang seperti biasa → nota dikunci → pemilik mendapat kabar |
| Jual ke pengepul lain | Penggarap memotret nota kertas → isi kg, potongan, dan harga → kirim → pemilik menyetujui atau bertanya |
| Pembenaran lewat WA (tahap 2) | Pemilik mengirim tautan ke nomor pengepul yang sudah ia hubungi → pengepul melihat angka dan foto → benar atau salah → label berubah |
| Jadwal kosong | Tidak ada nota melewati batas hari yang dipilih → penggarap ditanya dulu → belum dijawab dua hari → pemilik diberi tahu |
| Ganti penggarap | Pemilik mengisi tanggal berhenti → akses ditutup dan kode lama mati → penyelesaian akhir → riwayat tetap di lahan → undang penggarap baru |

### Hasil wajar dan realita per kebun

Halaman pertama pemilik lahan langsung menunjukkan kebun mana yang hasilnya di bawah wajar. Tiap kebun dibandingkan dengan patokannya sendiri, karena luas, umur tanaman, dan musimnya berbeda.

Contoh tampilan untuk kebun karet, berat basah setelah potongan. Angkanya ilustrasi, bukan kebun nyata.

| Kebun | Wajar | Realita | Capaian | Status |
| --- | --- | --- | --- | --- |
| Kebun Simpang, 2 ha | 330 kg | 318 kg | 96% | 🟢 Sesuai |
| Kebun Sungai, 1,5 ha | 248 kg | 195 kg | 79% | 🟡 Perlu ditanya |
| Kebun Bukit, 2 ha | 330 kg | 149 kg | 45% | 🔴 Jauh di bawah |

Di Kebun Bukit ada selisih 181 kg. Dengan harga contoh Rp14.000 per kg, nilainya sekitar Rp2.534.000 dalam satu bulan.

**Dari mana angka wajar berasal**

| Umur data | Patokan yang dipakai |
| --- | --- |
| Baru mulai | Luas × patokan per hektare, disesuaikan umur tanaman dan boleh dikoreksi pemilik |
| Setelah 3 bulan | Nilai tengah hasil 3 bulan terakhir kebun itu |
| Setelah 1 tahun | Hasil bulan yang sama tahun lalu, supaya musim ikut terhitung |

Patokan awal yang bisa dipakai:

- **Karet:** kebun rakyat rata-rata menghasilkan [987 kg karet kering per hektare per tahun](https://satudata.pertanian.go.id/assets/docs/publikasi/OUTLOOK_KARET_2025_sign.pdf) pada 2021–2025. Dengan asumsi kadar kering 50%, itu sekitar 165 kg basah per hektare per bulan.
- **Sawit:** survei kebun rakyat di Lampung tahun 2012 mencatat [14,98 ton TBS per hektare per tahun](https://media.neliti.com/media/publications/130938-ID-peluang-peningkatan-produktivitas-kelapa.pdf), sekitar 1.250 kg per hektare per bulan. Umur tanaman rata-ratanya 7,7 tahun.

**Aturan penilaian**

- Sesuai bila capaian 85% ke atas, perlu ditanya bila 65–84%, dan jauh di bawah bila kurang dari 65%. Batas ini usulan awal dan bisa diubah pemilik.
- Capaian di atas 130% juga ditandai, karena bisa berarti hasil kebun lain ikut tercatat.
- Bulan berjalan dibandingkan dengan jumlah hari yang sama, supaya awal bulan tidak selalu merah.
- Patokan per hektare selalu tampil di samping rata-rata kebun. Tanpa itu, hasil yang kurang dilaporkan sejak awal akan terlihat "wajar".
- Bulan berstatus merah tidak ikut membentuk patokan baru, kecuali pemilik menerima penjelasannya.
- Penggarap bisa mengisi alasan: hujan, gugur daun, sakit, pemupukan, atau peremajaan. Di [kebun percobaan Sembawa, Sumatera Selatan](https://media.neliti.com/media/publications/125005-ID-dinamika-gugur-daun-dan-produksi-berbaga.pdf), hasil karet pada 2011 terendah pada September, setelah gugur daun.

Alurnya: pemilik membuka aplikasi → kebun merah tampil paling atas → ketuk untuk melihat grafik bulanan dan nota → tanya penggarap lewat WA → alasan tersimpan di riwayat kebun.

### Mode Kebun: tanpa pengepul

BukuTimbang tetap berguna bila hanya dipakai penggarap dan pemilik lahan. Laporannya bisa dipercaya selama tiap penjualan disertai bukti, karena angka dari penggarap saja belum cukup.

Saat pertama masuk, pengguna memilih "Saya pengepul", "Saya punya lahan", atau "Saya menggarap lahan". Dua pilihan terakhir membuka Mode Kebun, tanpa menu pembelian milik pengepul.

**Alur satu kali panen**

1. Penggarap menekan Panen, lalu memotret hasil langsung dari kamera aplikasi. Waktu dan lokasi tersimpan otomatis.
2. Bila ada timbangan di kebun, penggarap mengisi berat awal.
3. Setelah dijual, penggarap memotret nota pengepul, lalu mengisi kg, potongan, dan harga.
4. Aplikasi menghitung total dan memberi tanda bila tidak sama dengan nota.
5. Penggarap mengirim bagian pemilik dan melampirkan bukti transfer, atau menandai tunai.
6. Pemilik memeriksa, lalu memilih "uang diterima" atau "tanyakan".

Semua langkah penggarap bisa dikerjakan tanpa sinyal dan terkirim belakangan. Laporan yang terlambat menampilkan waktu kejadian dan waktu kirim.

**Apa yang membuat laporan bisa dipercaya**

| Pemeriksaan | Yang diperiksa | Kecurangan atau kesalahan yang tertangkap |
| --- | --- | --- |
| Foto hasil di kebun | Diambil dari kamera aplikasi, bukan galeri; lokasi dekat kebun | Foto lama atau foto kebun lain |
| Foto nota | Kg, harga, dan tanggal terbaca | Angka yang diketik berbeda dari nota |
| Hitungan | Netto × harga = total | Salah ketik atau total yang diubah |
| Berat kebun dan nota | Selisih di atas 10% dari berat sebelum potongan ditandai | Sebagian hasil dijual terpisah |
| Harga | Dibandingkan dengan nota sebelumnya dan harga acuan yang diisi pemilik | Harga dilaporkan lebih rendah |
| Potongan | Dibandingkan dengan potongan nota sebelumnya di lahan itu | Potongan dibesarkan untuk menutupi hasil yang hilang |
| Uang diterima | Dikonfirmasi oleh pemilik, bukan penggarap | Bagian pemilik belum atau kurang dikirim |
| Hasil wajar | Realita bulan itu dibandingkan patokan kebun | Penjualan yang tidak dilaporkan |

**Status tiap laporan**

| Status | Syarat |
| --- | --- |
| 🟢 Terverifikasi | Ada nota dari pengepul BukuTimbang, atau foto nota dengan hitungan cocok; dan pemilik mengonfirmasi uang diterima |
| 🟡 Cukup bukti | Bukti nota ada dan hitungan cocok, uang belum dikonfirmasi |
| 🔴 Perlu diperiksa | Bukti nota tidak ada, hitungan tidak cocok, atau ada tanda dari pemeriksaan lain yang belum dijelaskan |

Status ini melengkapi label sumber. Di Mode Kebun labelnya tetap "Dicatat sendiri" sampai pengepul membenarkan angkanya.

Tanda "perlu diperiksa" mengalahkan status lain. Nota yang dikoreksi setelah uang dikonfirmasi kembali ke "cukup bukti" dan selisihnya ditampilkan. Bila harga belum keluar, kg tetap dilaporkan dan nilainya tampil "menunggu harga", bukan nol.

Di layar, status bukti tampil dengan kata dan ikon, sedangkan capaian hasil kebun tampil dengan persentase, supaya dua tanda merah itu tidak tertukar.

**Laporan bulanan untuk pemilik**

- Jumlah panen, total kg, harga rata-rata, dan nilai penjualan
- Hasil wajar dan realita, dengan alasan dari penggarap
- Biaya kebun beserta foto notanya: pupuk, upah, angkut
- Bagian pemilik: seharusnya, sudah diterima, dan sisanya
- Persentase laporan yang terverifikasi; kiriman PDF menyusul di tahap 2

**Mencegah kecurangan**

Selain pemeriksaan di atas, ada tujuh alat tambahan:

- **Batas hari setor.** Bagian pemilik yang belum dikirim setelah batas itu ditandai terlambat.
- **Acuan harga.** Pemilik mengisi harga pasaran, dan penggarap tidak melihat angkanya.
- **Cek acak.** Tiap bulan aplikasi memilih satu nota untuk ditelepon ke pengepulnya, dan dua nota setelah ada hasil yang beda.
- **Stok pupuk.** Jumlah yang dibeli dibandingkan dengan yang ditebar.
- **Kabar mingguan.** Penggarap mencatat panen atau menjawab "tidak panen" beserta alasannya.
- **Poin rajin.** Laporan yang tepat waktu diberi nilai 0 sampai 100 tiap bulan, dan pemilik boleh memasang bonus. Kg dan harga tidak dinilai, dan poin tidak membuktikan semua hasil sudah dilaporkan.
- **Kasbon terbuka.** Penggarap mengajukan, pemilik menjawab, dan sisa kasbon sama di HP keduanya. Tidak ada bunga atau potongan otomatis.

Daftar 41 modus, penanganannya, dan yang tetap bisa lolos ada di [kecurangan-penggarap.md](kecurangan-penggarap.md). Alat yang perlu dibeli hanya menjadi saran di [alat-pemantauan.md](alat-pemantauan.md).

**Batas Mode Kebun**

- Nota palsu, lokasi palsu, atau kerja sama dengan pengepul masih mungkin lolos. Status hijau berarti buktinya lengkap, bukan jaminan mutlak.
- Pemeriksaan acak tetap perlu: hubungi pengepul di nota sesekali, atau minta keluarga menengok kebun.
- Lokasi hanya diambil saat memotret, bukan melacak penggarap sepanjang hari, dan harus disetujui sejak awal.
- Penggarap yang kesulitan memakai aplikasi cukup memotret nota. Pemilik mengisi angkanya dari foto itu, lalu penggarap menyetujuinya. Foto juga boleh dikirim lewat WA bila penggarap tidak punya smartphone sendiri.

Mode ini juga memudahkan uji coba, karena cukup satu pemilik dan satu penggarap. Bila pengepulnya kelak ikut memakai BukuTimbang, kode lahan yang sama langsung bisa dipakai dan notanya masuk otomatis.

### Kalender kebun dan biaya tahunan

Kalender kebun mengingatkan pekerjaan rawat, lalu biaya setiap pekerjaan yang disetujui pemilik masuk ke biaya operasional tahunan lahan itu. Pemilik jadi melihat penghasilan bersih, bukan hanya hasil penjualan.

**Pengingat bawaan**

Jadwal terisi otomatis menurut komoditas, dan pemilik bebas mengubahnya.

| Pekerjaan | Karet | Sawit |
| --- | --- | --- |
| Pemupukan | [2 kali setahun, sekitar Januari/Februari dan Juli/Agustus](https://repository.pertanian.go.id/server/api/core/bitstreams/52b178e3-5c3c-41cf-8b98-55f4a28963ca/content) | [2–3 kali setahun](https://repository.pertanian.go.id/bitstreams/5cda6e76-e1fe-4a10-b6f3-6d33e9936575/download), lebih sering di tanah pasir dan gambut |
| Penyiangan | Tiap 3 bulan (usulan saya, belum ada sumber) | [Piringan tiap 1–3 bulan, gawangan tiap 3 bulan](https://peraturan.bpk.go.id/Download/152995/Lamp.%20Permentan%20Nomor%20131%20Tahun%202013.pdf) |
| Pangkas pelepah | Tidak ada | [Tiap 8 bulan](https://repository.pertanian.go.id/bitstreams/b4c7f039-a86f-428b-9de0-9917092f3487/download) |
| Periksa hama dan penyakit | Tiap bulan, terutama jamur akar putih (usulan saya) | Tiap bulan (usulan saya) |
| Alat, jalan, dan parit | Setahun sekali (usulan saya) | Setahun sekali (usulan saya) |

Dosis pupuk tidak diisi otomatis, karena bergantung pada tanah dan umur tanaman. Pemilik mengisinya dari anjuran penyuluh atau hasil uji daun dan tanah.

**Alur pengingat**

1. Dua minggu sebelum jadwal, pemilik mendapat kabar beserta perkiraan biaya, lalu menyetujui atau menunda.
2. Tiga hari sebelum jadwal, penggarap mendapat pengingat di HP, walau sedang tanpa sinyal.
3. Setelah selesai, penggarap mengirim foto pekerjaan dan foto nota belanja.
4. Pemilik menyetujui biayanya, lalu angkanya masuk ke biaya tahunan.
5. Bila lewat 7 hari tanpa kabar, pekerjaan ditandai terlambat dan penggarap ditanya alasannya.

Menunda karena hujan atau kemarau cukup sekali ketuk. Jadwal berikutnya dihitung dari tanggal pekerjaan yang sebenarnya.

**Biaya operasional tahunan**

Contoh kebun karet 2 ha selama setahun. Semua angka ilustrasi.

| Pekerjaan | Anggaran | Realisasi | Selisih |
| --- | --- | --- | --- |
| Pemupukan, 2 kali | Rp3.000.000 | Rp3.300.000 | +Rp300.000 |
| Penyiangan, 3 dari 4 kali | Rp1.600.000 | Rp1.200.000 | −Rp400.000 |
| Obat penyakit | Rp300.000 | Rp300.000 | Rp0 |
| Alat sadap | Rp300.000 | Rp250.000 | −Rp50.000 |
| **Total** | **Rp5.200.000** | **Rp5.050.000** | **−Rp150.000** |

| Penghasilan pemilik setahun | Jumlah |
| --- | --- |
| Penjualan 3.960 kg × Rp14.000 | Rp55.440.000 |
| Bagian pemilik, bagi dua | Rp27.720.000 |
| Biaya operasional, ditanggung pemilik | −Rp5.050.000 |
| **Penghasilan bersih** | **Rp22.670.000** |

Aplikasi juga menampilkan biaya per hektare (Rp2.525.000) dan per kg (sekitar Rp1.275), supaya kebun yang boros terlihat. Realisasi yang lebih kecil belum tentu hemat: di contoh ini satu penyiangan terlewat, jadi ditampilkan berdampingan dengan jumlah pekerjaan yang selesai.

**Aturan biaya**

- Penanggung diatur per jenis biaya: pemilik, penggarap, atau dibagi. Biaya yang dibagi bisa dipotong sebelum bagi hasil.
- Uang yang ditalangi penggarap tercatat sebagai penggantian yang harus dibayar pemilik.
- Ada dua tampilan: uang keluar menurut tanggal bayar, dan beban per bulan yang membagi biaya tahunan menjadi 12. Tampilan kedua membuat bulan pemupukan tidak terlihat rugi.
- Pupuk yang dibeli tetapi belum dipakai dicatat sebagai stok. Di tampilan uang keluar, biayanya muncul saat dibayar; di tampilan beban, pada tahun pupuk itu ditebar.
- Peremajaan, pembelian lahan, dan alat mahal dipisahkan sebagai investasi, bukan biaya tahunan.
- Satu nota belanja untuk beberapa kebun dibagi menurut luas, dan pembagiannya bisa diubah.
- Lahan berstatus Istirahat hanya mengirim pengingat yang dipilih pemilik. Lahan Berhenti tidak mengirim pengingat sama sekali.
- Hasil wajar dan realita menampilkan tanggal pemupukan, supaya pemilik bisa melihat apakah hasil berubah sesudahnya.

### Laporan penghasilan bersih pemilik

Pemilik langsung melihat berapa uang bersih dari tiap kebun, per bulan dan per tahun. Rumusnya: **bagian pemilik dari penjualan − biaya yang ditanggung pemilik = penghasilan bersih**. Biaya yang dipotong sebelum bagi hasil sudah mengecilkan bagian pemilik, jadi tidak dikurangkan lagi.

![Contoh grafik pemasukan, pengeluaran, dan penghasilan bersih per bulan, angka ilustrasi](img/laporan-bersih-bulanan.png)

Grafik memakai uang keluar menurut tanggal bayar. Karena itu Januari dan Juli terlihat rendah, padahal hasil panennya normal. Pemilik bisa beralih ke tampilan beban merata per bulan.

**Isi laporan detail**

| Bagian | Yang ditampilkan |
| --- | --- |
| Ringkasan | Pemasukan, pengeluaran, bersih, dan perbandingan dengan bulan serta tahun lalu |
| Penjualan | Tanggal, pengepul, kg, potongan, harga, nilai, foto nota, status bukti |
| Bagi hasil | Bagian pemilik, bagian penggarap, potongan sebelum dibagi |
| Pengeluaran | Pemupukan, penyiangan, obat, alat, dan lainnya, dengan foto nota |
| Uang | Sudah diterima, belum diterima, dan yang harus diganti ke penggarap |
| Kinerja kebun | Bersih per hektare, bersih per kg, hasil wajar dan realita |

**Aturan laporan**

- Tiap angka bisa diketuk sampai ke nota aslinya.
- Penghasilan bersih adalah hak pemilik. Di bawahnya tampil "sudah di tangan": uang yang dikonfirmasi diterima dikurangi biaya yang sudah dibayar.
- Laporan yang belum terverifikasi tetap dihitung, tetapi jumlah rupiahnya disebut di bawah total.
- Pemilik beberapa kebun melihat total gabungan dan urutan kebun menurut bersih per hektare.
- Bulan dengan pengeluaran lebih besar dari pemasukan ditampilkan minus, bukan nol.
- Investasi seperti peremajaan ditampilkan di baris sendiri, di luar penghasilan bersih tahunan.
- Nota koreksi mengubah bulan asalnya, dan laporan memberi tanda bahwa angkanya diperbarui.

### Bagi hasil

Contoh memakai nota karet Rp1.330.000 dari bagian Cara menghitung nota, dengan bagi dua dan utang penggarap Rp300.000. Angka ini ilustrasi.

| Langkah | Pemilik lahan | Penggarap |
| --- | --- | --- |
| Bagian dari nota | Rp665.000 | Rp665.000 |
| Potong utang pribadi | Rp0 | Rp300.000 |
| Diterima | **Rp665.000** | **Rp365.000** |

- Persentase bisa diatur per lahan, begitu juga apakah pupuk dan upah panen dipotong sebelum dibagi.
- Utang pribadi penggarap tidak pernah mengurangi bagian pemilik, jadi potongannya paling besar sejumlah bagian penggarap.
- Cara bayar dipilih per penggarap: penggarap menerima semua uang lalu mengirim bagian pemilik, atau pengepul membayar keduanya terpisah. Bawaan sementara adalah cara pertama, sampai kebiasaan di lapangan dipastikan.
- Perubahan aturan bagi hasil hanya berlaku untuk nota berikutnya dan harus disetujui kedua pihak.
- Bagian pemilik ditandai "dikirim" oleh pembayar dan "diterima" oleh pemilik. Aplikasi hanya mencatat, uangnya tetap lewat transfer atau tunai.

### Banyak kebun dalam satu akun

Satu pemilik bisa punya banyak lahan, dan satu penggarap bisa menggarap beberapa kebun milik orang yang berbeda. Satu orang juga bisa menjadi pemilik di satu kebun dan penggarap di kebun lain.

**Untuk pemilik**

- Setiap lahan punya komoditas, penggarap, bagi hasil, dan kode sendiri.
- Beranda menampilkan total rupiah semua lahan. Kg karet dan sawit dipisah, karena tidak bisa dijumlahkan.
- Laporan bersih bisa dibuka per lahan atau gabungan.

**Untuk penggarap**

- Kebun dipilih sebelum mencatat panen, penjualan, atau biaya. Bila kebunnya hanya satu, langsung terpilih.
- Satu nota bisa dibagi ke beberapa kebun menurut kg, lalu tiap bagian memakai bagi hasil kebunnya sendiri.
- Bagian pemilik dikelompokkan per pemilik, jadi penggarap tahu harus mengirim berapa kepada siapa.
- Tiap pemilik hanya melihat kebunnya. Bila nota kertas memuat kebun lain, fotonya tetap menampilkan angka seluruh nota.
- Nota yang dilaporkan penuh di dua kebun ditandai sebagai kemungkinan ganda.
- Berhenti dari satu kebun tidak memengaruhi kebun lain.

### Yang dilihat pemilik lahan

1. **Beranda lahan:** kebun merah paling atas, kg dan rupiah bulan ini, bagian pemilik, nota terakhir, berapa hari sejak timbangan terakhir
2. **Riwayat nota:** tanggal, pengepul, kg, potongan, harga, foto, label sumber
3. **Perbandingan:** hasil wajar dan realita per kebun, serta harga antar pengepul yang pernah dipakai
4. **Bagi hasil:** bagian yang sudah dan belum diterima
5. **Kalender dan biaya:** pekerjaan berikutnya, yang terlambat, anggaran, realisasi, dan penghasilan bersih setahun
6. **Penggarap:** status akses, kode lahan, catatan kegiatan kebun

### Aturan akses

- Pengepul hanya bisa menambah nota ke lahan, tidak bisa melihat penjualan lahan itu ke pengepul lain.
- Pengepul tidak melihat aturan bagi hasil secara rinci, hanya batas potong utang untuk nota itu.
- Penggarap bisa menolak nota otomatis yang bukan dari panennya. Nota itu tidak dihitung sampai pengepul menjelaskannya.
- Komoditas lahan harus sama dengan komoditas nota.
- Pemilik lahan hanya melihat hasil timbang dari lahannya. Utang pribadi penggarap dan kebun lain yang ia garap tidak tampil.
- Penggarap menyetujui pemantauan sejak awal dan melihat riwayat yang sama dengan pemilik.
- Kode yang dipindai tanpa sinyal disimpan dulu di HP, lalu diperiksa server saat tersambung.
- Nota kertas yang sama persis tanggal, kg, dan harganya dengan nota lain ditandai sebagai kemungkinan ganda.

### Lahan berhenti dan penggarap diganti

Lahan dan penggarap punya status masing-masing. Mengubah status menutup akses dan menghentikan pengingat, tetapi tidak pernah menghapus nota, utang, atau riwayat.

**Status lahan**

| Status | Kapan dipakai | Yang terjadi di aplikasi |
| --- | --- | --- |
| Aktif | Panen berjalan | Semua fitur jalan |
| Istirahat | Peremajaan, gugur daun berat, banjir, kebakaran | Pengingat dan penilaian merah berhenti sampai tanggal yang diisi pemilik |
| Berhenti | Tidak digarap lagi atau alih fungsi | Kode lahan mati, nota baru ditolak, riwayat tetap bisa dibaca |
| Pindah pemilik | Dijual atau diwariskan | Pemilik baru memulai catatan sendiri; riwayat lama hanya ikut bila pemilik lama atau ahli warisnya setuju |

Lahan yang aktif kembali memakai kode baru. Setelah peremajaan, patokan hasil dihitung ulang dari umur tanaman baru.

**Status penggarap**

| Keadaan | Yang dilakukan pemilik | Akibatnya |
| --- | --- | --- |
| Libur atau sakit | Tunjuk pengganti sampai tanggal tertentu | Pengganti mencatat atas namanya sendiri, lalu aksesnya berakhir otomatis |
| Mengundurkan diri | Terima tanggal terakhir | Masuk ke penyelesaian akhir |
| Diberhentikan | Isi tanggal berhenti, alasan boleh dikosongkan | Akses mencatat langsung ditutup, lalu masuk ke penyelesaian akhir |
| Meninggal dunia | Tutup akses, isi nama ahli waris | Sisa bagian hasil dicatat untuk ahli waris |

Bila satu lahan digarap beberapa orang, hanya orang yang berhenti yang ditutup aksesnya.

**Penyelesaian akhir**

1. Aplikasi mengumpulkan nota yang belum dibagi, hasil panen yang belum dijual, dan biaya yang belum diganti.
2. Bagian penggarap dihitung sampai tanggal berhenti, memakai aturan bagi hasil yang berlaku saat itu.
3. Pinjaman penggarap kepada pemilik lahan ditampilkan terpisah, lalu disepakati apakah dipotong atau dicicil.
4. Barang milik kebun dicentang satu per satu: alat sadap, egrek, pupuk, kunci.
5. Kedua pihak menyetujui ringkasannya, uang dibayar, lalu status menjadi Selesai.

Contoh ilustrasi: sisa bagian penggarap Rp665.000, penggantian pupuk Rp150.000, dan pinjaman kepada pemilik Rp200.000. Pemilik membayar Rp615.000.

Bila angkanya tidak disepakati, statusnya "Belum sepakat" dan keberatan kedua pihak tersimpan. Aplikasi mencatat, tidak memutuskan siapa yang benar.

**Aturan yang menjaga kedua pihak**

- Penggarap yang berhenti tetap bisa membaca catatan selama masa kerjanya, tetapi tidak bisa melihat catatan sesudahnya.
- Utang penggarap kepada pengepul tetap urusan keduanya. Utang itu tidak pindah ke pemilik lahan atau penggarap baru.
- Laporan yang tertahan di HP penggarap tetap diterima bila kejadiannya sebelum tanggal berhenti, dengan tanda "terkirim setelah berhenti". Kejadian sesudahnya ditolak.
- Koreksi atau laporan yang datang setelah status Selesai tidak membuka ulang penyelesaian. Selisihnya dicatat sebagai tambahan yang disetujui kedua pihak.
- Pengepul mendapat kabar bahwa kode lahan sudah berganti, tanpa alasan pemberhentiannya.
- Penggarap baru mulai dengan catatan bersih. Pemilik memilih apakah riwayat hasil kebun boleh dilihatnya.
- Hasil per kebun menampilkan garis pergantian penggarap, supaya perubahan sebelum dan sesudahnya terbaca.

**Pengepul dan pemilik yang berhenti memakai aplikasi**

- Pengepul berhenti: anggota dan pemilik lahan tetap bisa membuka nota lama. Utang yang tersisa tetap bisa dibuka sebagai bukti.
- Pemilik kehilangan HP atau akun: masuk lagi dengan akun Google, atau lewat kontak pemulihan yang sudah didaftarkan.
- Permintaan hapus akun: nama dan nomor dihapus dari profil, sedangkan nota yang menjadi bukti pihak lain disimpan tanpa nomor telepon. Lama penyimpanannya perlu diperiksa terhadap aturan data pribadi sebelum rilis.

### Batas yang perlu diakui

- Penjualan yang sengaja disembunyikan tetap tidak tercatat. Pemilik hanya mendapat tanda dari jadwal kosong atau hasil yang turun.
- Hasil turun bukan bukti kecurangan. Hujan, gugur daun karet, dan masa buah sedikit juga menyebabkannya, jadi pesannya berupa pertanyaan, bukan tuduhan.
- Kesepakatan di luar aplikasi tetap menentukan: sepakati bahwa penjualan tanpa nota tidak masuk hitungan bonus, dan beri penggarap manfaat untuk laporan lengkap.

## Tech stack dan biaya

Pilihan saya Flutter, SQLite, dan Supabase, karena kerja tanpa sinyal dan hitungan utang adalah dua syarat terberat aplikasi ini.

```mermaid
flowchart LR
    A["Aplikasi BukuTimbang<br/>Mode Pengepul dan Mode Kebun<br/>Flutter, SQLite di HP, antrean kirim"] <-- PowerSync --> B["Supabase<br/>Auth, Postgres, Storage, Edge Functions, Realtime"]
    B -- "kabar ke HP" --> A
    A -- bagikan nota --> C["WhatsApp"]
    C -- anggota buka tautan --> D["Halaman nota dan anggota (web)"]
    B -- hanya datanya sendiri --> D
```

| Bagian | Pilihan | Alasan | Alternatif |
| --- | --- | --- | --- |
| Aplikasi | Flutter | Satu kode untuk Android dan iOS | Kotlin bila hanya Android |
| Data di HP | SQLite | Semua layar tetap jalan tanpa sinyal | Penyimpanan offline Firestore |
| Sinkron | [PowerSync](https://powersync.com/blog/bringing-offline-first-to-supabase) | Antrean kirim sudah tersedia | Buat antrean sendiri: gratis, lebih banyak kerja dan uji |
| Server | Supabase (Postgres) | Nota, utang, dan laporan saling terkait, cocok untuk basis data relasional | Firebase: lebih cepat dimulai, laporan dan saldo lebih rumit |
| Halaman nota dan anggota | Web ringan di Firebase Hosting, paket tanpa biaya | Petani tidak perlu memasang aplikasi | Aplikasi anggota di tahap berikutnya |
| Kirim nota | Bagikan ke WA dari HP pengepul | Tanpa biaya per pesan | WhatsApp Business API untuk pengingat otomatis |
| Pemberitahuan | [Firebase Cloud Messaging](https://firebase.google.com/pricing.md) untuk kabar, pengingat lokal di HP untuk jadwal | Tanpa biaya; pengingat lokal jalan tanpa sinyal | Kabar WA yang dikirim sendiri |

Hak akses harus dipasang di dua tempat. Aturan baris di Supabase menjaga data yang dikirim dari HP, sedangkan [aturan sinkron PowerSync](https://docs.powersync.com/integrations/supabase/rls-and-sync-streams.md) menentukan data yang turun ke HP. Bila hanya satu yang dipasang, utang pribadi penggarap bisa ikut turun ke HP pemilik lahan. Kasus ini wajib diuji sebelum rilis.

### Biaya layanan

| Layanan | Masa uji coba | Setelah dipakai rutin |
| --- | --- | --- |
| [Supabase](https://supabase.com/pricing.md) | US$0: 500 MB data, 1 GB foto | Mulai US$25 per bulan |
| [PowerSync](https://powersync.com/pricing.md) | US$0: 50 perangkat tersambung bersamaan | Mulai US$49 per bulan, atau pasang sendiri |
| [Google Play](https://support.google.com/googleplay/android-developer/answer/6112435?hl=en) | US$25 sekali bayar | Tidak ada |
| [Apple Developer](https://developer.apple.com/support/enrollment/) | Tidak dipakai | US$99 per tahun, hanya bila aplikasi iPhone dibuat |
| [WhatsApp API](https://ramadigital.id/en/blog/daftar-harga-whatsapp-api-oktober-2026) | Tidak dipakai | Rp356,65 per pesan pengingat |

Paket gratis Supabase berhenti sementara setelah seminggu tidak dipakai dan tidak menyertakan cadangan harian. Pindah ke paket berbayar sebelum data uang sungguhan masuk. Foto perlu dikecilkan di HP agar 1 GB tidak cepat habis.

Akun Play pribadi yang dibuat setelah 13 November 2023 wajib [uji tertutup dengan 12 penguji selama 14 hari berturut-turut](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) sebelum rilis. Pengepul dan anggota uji coba bisa sekaligus menjadi pengujinya.

## Risiko, pendapatan, dan langkah berikutnya

Risiko terbesar bukan teknis, melainkan orang yang enggan transparan: pengepul soal potongan, penggarap soal penjualan. Karena itu keduanya harus mendapat manfaat lebih dulu: utang pengepul tidak lupa, dan penggarap punya bukti kerjanya.

### Risiko

| Risiko | Cara menguranginya |
| --- | --- |
| Pengepul takut harga dan potongannya terbuka | Harga publik mati secara bawaan; anggota hanya melihat notanya sendiri |
| Petugas memanipulasi tonase, harga, atau [membuat nota ganda](https://www.kasitau.com/kasir-toke-sawit) | Nota bernomor dan terkunci, foto wajib di atas berat tertentu, laporan koreksi untuk pemilik |
| Penggarap merasa diawasi lalu berhenti mencatat | Penggarap melihat riwayat yang sama, lokasi hanya diambil saat memotret, dan bukti melindunginya dari tuduhan |
| Tahap 1 terlalu besar karena memuat dua mode | Inti dibangun dan diuji sekali untuk keduanya; printer dan grafik Mode Pengepul digeser lebih dulu |
| HP hilang sebelum data terkirim | Tampilkan jumlah catatan yang belum terkirim, ingatkan setiap hari |
| Data pribadi anggota | Ambil satu kontak yang dipilih, bukan seluruh buku telepon; sediakan persetujuan, hapus akun, dan prosedur kebocoran. [PP 33/2026](https://siplawfirm.id/resources/pp-33-2026-pelindungan-data-pribadi) berlaku 16 Januari 2027 |
| Timbangan tidak bertera sah | Simpan tanggal tera dan beri pengingat. [UU 2/1981](https://peraturan.go.id/files/uu2-1981.pdf) melarang pemakaian timbangan tanpa tanda tera yang berlaku di tempat usaha |
| Pembeli ekspor meminta asal barang | Sediakan kolom lokasi kebun di tahap 3. Aturan antideforestasi Uni Eropa [mulai 30 Desember 2026](https://polygon-one.com/en/eudr-current-status) untuk usaha besar dan menengah, 30 Juni 2027 untuk usaha mikro dan kecil |

### Pendapatan

Mulai gratis untuk pengepul dengan sedikit anggota, lalu langganan untuk laporan laba, petugas tambahan, dan cabang. Anggota selalu gratis. Pemilik lahan di luar kota bisa menjadi pelanggan kedua, tetapi minat bayarnya belum diuji. Pembanding di pasar adalah Rp200.000 per bulan dari tokesawit.com.

Sebagai gambaran, biaya layanan rutin US$74 per bulan tertutup oleh 13 pengepul yang membayar Rp100.000. Hitungan ini memakai asumsi Rp17.000 per dolar dan belum termasuk waktu Anda, pajak, atau promosi. Harga Rp100.000 masih dugaan yang perlu diuji.

### Langkah berikutnya

- [ ] Isi aturan potongan satu pengepul, lalu cocokkan hasilnya dengan hitungan di buku tulisnya
- [ ] Ikut satu hari timbang dan catat berapa lama tiap anggota dilayani
- [ ] Tanyakan aturan bagi hasil dan cara melapor yang dipakai sekarang ke 2–3 pasangan pemilik lahan dan penggarap
- [ ] Uji gambar layar Timbang dan Nota ke pengepul, serta Panen dan Beranda pemilik ke pasangan tadi
- [ ] Bangun inti bersama, lalu kedua mode di atasnya
- [ ] Uji lapangan bersamaan: satu pengepul dan satu pasangan pemilik lahan dengan penggarap, berdampingan dengan buku tulis
- [ ] Rilis tahap 1 setelah total di aplikasi dan buku sama selama empat minggu di kedua mode

### Yang perlu diputuskan

- Apakah karet lebih dulu? Saran saya ya, karena contoh data Anda karet dan pesaingnya paling sedikit.
- Apa tugas “ketua cabang”: pemilik, petugas, atau penghubung anggota?
- Berapa bagi hasil yang lazim, dan apakah dihitung sebelum atau sesudah biaya pupuk dan panen?
- Siapa yang mengirim bagian pemilik lahan: pengepul langsung, atau penggarap?
- Siapa yang menanggung pupuk dan penyiangan: pemilik, penggarap, atau dibagi?
- Apakah pemilik lahan yang Anda kenal memakai iPhone? Bila banyak, akses iPhone perlu maju ke tahap 1.
