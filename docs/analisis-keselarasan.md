# BukuTimbang: analisis keselarasan

Arah rancangan sudah sesuai dengan ide besarnya, tetapi ada 16 bagian yang bertentangan atau kosong. Semuanya sudah diperbaiki di [rancangan-aplikasi.md](rancangan-aplikasi.md) dan [edge-cases.md](edge-cases.md). Empat hal lain baru bisa dipastikan di lapangan.

Ukurannya adalah ide besar ini: **setiap kilogram yang dijual tercatat sekali, dengan angka yang sama bagi pengepul, penggarap, dan pemilik lahan.** Yang dibandingkan adalah spreadsheet Daftar Aplikasi, rancangan, daftar edge case, dan permintaan selama diskusi, per 28 Desember 2026.

## Empat temuan yang paling penting

1. **Potong utang bisa memakan uang pemilik lahan.** Batasnya dulu nilai seluruh nota. Pada nota Rp1.330.000 dengan bagi dua, utang Rp1.000.000 bisa terpotong penuh, padahal hak penggarap hanya Rp665.000. Sekarang batasnya bagian penggarap.
2. **Pembeda utama belum ada di rilis pertama.** Memeriksa nota sendiri disebut sebagai pembeda, tetapi baru direncanakan di tahap 2. Halaman nota dengan tombol cocok atau sanggah sekarang masuk tahap 1.
3. **Penggarap bisa membenarkan notanya sendiri.** Tautan pembenaran untuk pengepul dulu dikirim oleh penggarap. Sekarang pemilik yang mengirimnya, ke nomor yang sudah ia hubungi.
4. **Utang pribadi penggarap bisa bocor ke pemilik.** Nota memuat kg dan potongan utang sekaligus. Sekarang nota dibagi dua, dan pemilik hanya menerima bagian hasil timbang.

## Semua temuan

| No. | Yang tidak selaras | Perbaikan |
| --- | --- | --- |
| 1 | Batas potong utang memakai nilai nota | Batasnya bagian penggarap, juga saat tanpa sinyal |
| 2 | Halaman nota untuk anggota ada di tahap 2 | Pindah ke tahap 1 |
| 3 | Tautan pembenaran dikirim penggarap | Dikirim pemilik lahan |
| 4 | Pemilik lahan menerima nota beserta potongan utang | Nota dibagi menjadi hasil timbang dan pembayaran |
| 5 | Buku kas hanya untuk pengepul, padahal Mode Kebun butuh mencatat bagian pemilik, penggantian biaya, dan pinjaman | Satu buku kas untuk dua pasangan pihak |
| 6 | Satu nota hanya bisa menunjuk satu lahan, padahal edge case memintanya dibagi | Tabel nota\_lahan |
| 7 | Potongan disimpan per nota, padahal tiap kualitas bisa berbeda | Potongan disimpan per timbangan |
| 8 | Penggarap tidak ada di tabel peran dan daftar layar | Peran dan tiga layarnya ditambahkan |
| 9 | Pemilik yang menggarap sendiri tidak punya tempat | Mode Kebun tanpa bagi hasil |
| 10 | Cicilan utang tunai tidak punya alur, padahal ada di spreadsheet | Alur dan jenis di buku kas ditambahkan |
| 11 | Rekap anggota, daftar sesi, dan ubah nama bisnis tidak tercantum di tahap mana pun | Masuk tahap 1 |
| 12 | Nota digital dari pengepul tidak memenuhi syarat "foto nota", sehingga bukti terkuat bisa berstatus merah | Nota digital diterima sebagai bukti |
| 13 | Penghasilan bersih memuat uang yang belum diterima, dan biaya bersama bisa terpotong dua kali | Ada angka "sudah di tangan", dan rumusnya diperjelas |
| 14 | Pupuk di gudang dihitung dengan dua cara yang berbeda | Aturannya dibedakan per tampilan |
| 15 | Kabar ke pemilik dijanjikan tanpa teknologi pengirimnya | Pemberitahuan HP masuk tahap 1, tanpa biaya |
| 16 | Hak akses hanya dijaga di server, tidak di data yang turun ke HP | Aturan akses dipasang dan diuji di dua tempat |

## Isi spreadsheet dan tempatnya di rancangan

Semua 15 fitur di spreadsheet punya tempat: sembilan di tahap 1, lima di tahap 2, dan satu di tahap 3.

| Fitur di spreadsheet | Tahap | Catatan |
| --- | --- | --- |
| Masuk dengan Google | 1 | |
| Buat bisnis dan undang anggota | 1 | Anggota tanpa akun tetap bisa ditimbang |
| Ubah nama dan isi bisnis | 1 | Baru dimasukkan sekarang |
| Rencana harga hari ini atau minimal 7 hari | 1 | |
| Catat hasil timbang | 1 | |
| Rekap perolehan anggota | 1 | Baru dimasukkan sekarang |
| Daftar sesi timbang, tempat dan tanggal | 1 | Baru dimasukkan sekarang |
| Grafik kg dan harga | 1 | Maju dari tahap 2 |
| Anggota yang belum dibayar | 1 | |
| Keaktifan anggota setahun | 2 | |
| Anggota: hasil timbang yang sedang berlangsung | 2 | Hanya langsung bila HP pengepul bersinyal |
| Anggota: riwayat dan grafik per tengkulak | 2 | |
| Anggota: utang yang dibayar, kabar tiap pembayaran | 2 | |
| Anggota: utang yang akan jatuh tempo | 2 | |
| Anggota: harga tengkulak sekitar | 3 | Hanya pengepul yang setuju tampil |

Mode Anggota tetap yang paling belakang. Di tahap 1 anggota baru bisa memeriksa dan menyanggah nota, sedangkan riwayat dan utangnya menyusul.

## Permintaan selama diskusi

| Permintaan | Tahap | Keadaan |
| --- | --- | --- |
| Pemilik di luar kota memantau hasil timbang | 1 | Lengkap |
| Penggarap menjual ke tempat lain | 1 | Foto nota di tahap 1; pembenaran oleh pengepul luar di tahap 2 |
| Hasil wajar dan realita per kebun | 1 | Lengkap |
| Dipakai tanpa pengepul | 1 | Lengkap |
| Lahan berhenti dan penggarap diberhentikan | 1 | Lengkap |
| Kedua mode siap di fase awal | 1 | Lengkap, printer digeser dulu bila waktu mepet |
| Pengingat pemupukan dan penyiangan, biaya tahunan | 1 | Lengkap |
| Laporan detail, penghasilan bersih, grafik bulanan | 1 | Lengkap; kiriman PDF di tahap 2 |

## Yang belum bisa dipastikan dari meja

- **Bagi hasil yang lazim.** Persentasenya bisa diatur, tetapi angkanya masih contoh. Potongan berat tidak lagi menunggu kepastian, karena diatur sendiri oleh pengepul.
- **Siapa yang mengirim bagian pemilik.** Bawaan sementara: penggarap menerima semua uang, lalu mengirimkannya.
- **Batas penilaian 85%, 65%, dan 10%.** Ketiganya usulan saya dan perlu dicoba saat uji lapangan.
- **HP yang dipakai pemilik lahan.** Bila banyak yang memakai iPhone, akses iPhone perlu maju ke tahap 1.
