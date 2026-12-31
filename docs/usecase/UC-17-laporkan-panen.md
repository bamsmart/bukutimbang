# UC-17: Laporkan panen dan penjualan

**Tahap:** 1  
**Pelaku:** Penggarap  
**Prasyarat:** [UC-15](UC-15-daftarkan-lahan.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Penggarap mencatat panen dan penjualan ke pengepul mana pun, disertai bukti.

## Keadaan awal

- Garapan aktif.

## Alur utama

1. Bila menggarap lebih dari satu kebun, penggarap memilih kebunnya dulu.
2. Penggarap menekan Panen dan memotret hasil dari kamera aplikasi. Waktu dan lokasi tersimpan.
3. Penggarap mengisi berat kebun bila ada timbangan.
4. Setelah dijual, penggarap menekan Jual dan memotret nota.
5. Penggarap mengisi pengepul, tanggal, kg, potongan, harga, dan total di nota.
6. Aplikasi menghitung ulang dan menandai bila berbeda.
7. Penggarap memilih panen mana yang terjual, lalu menekan Kirim.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Foto buram | Minta ulang sebelum dikirim. Boleh tetap dikirim dengan tanda. |
| Tidak ada nota | Boleh dikirim tanpa foto. Status menjadi Perlu diperiksa. |
| Harga belum keluar | Kosongkan harga. Nilai tampil "menunggu harga". |
| Dijual bertahap atau digabung | Hubungkan panen dan nota banyak ke banyak. Sisa kg tetap tampil. |
| Panen ditahan atau hilang | Ubah keadaan panen, dengan foto dan catatan. |
| Hasil hilang, dirampas, atau dibawa orang yang mengangkut | Isi kg, waktu, nama yang mengangkut, dan foto atau surat laporan. Panen tetap dihitung sebagai hasil yang hilang, dan pemilik mendapat kabar hari itu juga. |
| Brondolan sawit dijual terpisah | Catat sebagai penjualan sendiri dengan catatan "brondolan". |
| Pengepul menolak atau memotong harga karena getah basah atau tercampur | Pilih alasannya di nota: basah, tercampur tanah atau kayu, atau lainnya. Pemilik melihat alasan dan foto getahnya. |
| Buah sawit mentah dikembalikan atau dipotong harganya | Pilih alasan "mentah" di nota. Foto panen memperlihatkan tandannya, dan pemilik melihat keduanya. |
| Satu nota memuat hasil beberapa kebun yang ia garap | Pilih semua kebunnya, lalu isi kg tiap kebun. Jumlahnya harus sama dengan netto di nota. |
| Satu nota juga memuat hasil kebun di luar aplikasi | Isi kg kebun yang tercatat saja. Sisanya ditandai "kebun lain". |
| Salah pilih kebun | Batalkan catatan dengan alasan, lalu catat ulang di kebun yang benar. Baris `buku_kas` memakai pembalik. |
| Lokasi mati | Tandai "lokasi tidak tersedia". Tidak otomatis merah. |
| Pemilik yang mencatat | Simpan nama pencatat. Penggarap yang punya akun diminta menyetujui. |
| Kamera rusak atau HP mati saat panen | Catat belakangan dengan tanggal kejadian dan alasan. Panen diberi label "tanpa foto", dan jumlahnya masuk Ringkasan 3 bulan. |
| Hasil beberapa kebun sudah tercampur sebelum ditimbang | Aplikasi mengusulkan kg menurut berat kebun, jumlah keping atau tandan, lalu luas. Penggarap boleh mengubahnya. Catatannya diberi label "kg perkiraan". |
| Nota memuat ongkos angkut atau bonus | Isi rupiah dan keterangannya. Total dicocokkan setelah ongkos itu dihitung, supaya tidak dianggap salah hitung. |
| Pengepul sudah mencatat penjualan yang sama | Tampilkan nota dari pengepul itu dan tanyakan "Ini penjualan yang sama?". Bila ya, tidak perlu mencatat lagi. |

## Aturan

- Foto panen hanya dari kamera, bukan galeri. Foto nota boleh dari galeri, karena bisa dikirim lewat WA.
- Simpan `foto_asal` dan `foto_sha256` untuk foto nota. Foto dari galeri diberi label "dari galeri", tanpa tanda merah.
- Bila Android menyatakan lokasi berasal dari aplikasi lokasi tiruan, isi `lokasi_tiruan` = 1.
- Penggarap boleh mengisi jumlah tandan atau keping. Angka ini membantu pemilik membandingkan panen dan nota.
- Panen yang belum dijual lebih dari 7 hari ditanyakan ke penggarap: belum dijual, ditahan, atau hilang.
- Lokasi diambil sekali saat memotret, tidak pernah di latar belakang.
- Bila berat kebun diisi, tawarkan foto layar timbangan bersama hasilnya. Simpan di `foto_timbangan_path`. Tidak wajib, tetapi pemilik melihat apakah fotonya ada.
- Bila hanya ada satu garapan aktif, kebunnya terpilih otomatis. Bila lebih, tawarkan kebun terdekat menurut lokasi, tetapi penggarap tetap harus menekannya.
- Nama kebun selalu tampil besar di layar Panen dan Jual.
- Pembagian nilai ke beberapa kebun mengikuti R5, lalu bagi hasil tiap kebun mengikuti R4 dengan aturannya sendiri.
- Hitungan di nota dicocokkan memakai `netto_nota_gram` dan `total_di_nota`, bukan bagian satu kebun.
- Pemilik hanya melihat kg kebunnya dan tulisan "nota ini juga memuat kebun lain", tanpa nama kebun atau pemiliknya. Foto nota tetap menampilkan angka seluruh nota, jadi beri tahu penggarap sebelum dikirim.
- Foto panen karet menampilkan getah dari dekat, supaya tanah, kayu, atau air yang berlebihan terlihat sebelum dijual.
- Panen yang dicatat setelah hari panennya diberi keterangan "dicatat belakangan".
- Label sumber `dicatat_sendiri`.
- Potongan terakhir dari pengepul yang sama ditawarkan.
- Penjualan menulis `nota_luar`, `nota_lahan`, `panen_nota`, dan `bagian_pemilik` dalam satu transaksi.
- Cara membaca titik dan koma pada kg mengikuti UC-08.

## Data dan layar

- **Tabel:** `panen`, `nota_luar`, `nota_lahan`, `panen_nota`, `buku_kas`, `pemeriksaan`
- **Layar:** Beranda penggarap; Pilih kebun; Panen; Jual; Riwayat penggarap

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | mode pesawat | penggarap melapor panen dan jual | keduanya tersimpan dengan waktu kejadian |
| K2 | netto 95 kg, harga Rp14.000, total nota Rp1.300.000 | menekan Kirim | muncul tanda "hitungan tidak cocok" |
| K3 | panen 100 kg terjual 60 kg | membuka riwayat | sisa 40 kg tampil |
| K4 | penggarap punya dua kebun | menekan Panen | belum bisa memotret sebelum memilih kebun |
| K5 | nota 95 kg senilai Rp1.330.000 dari dua kebun, 60 kg dan 35 kg | menekan Kirim | nilainya Rp840.000 dan Rp490.000, masing-masing dibagi menurut aturan kebunnya |
| K6 | kebun di K5 milik dua orang | pemilik pertama membuka laporan | hanya 60 kg yang tampil, tanpa nama kebun kedua |
| K7 | 95 kg, harga Rp14.000, ongkos angkut Rp19.000, total nota Rp1.311.000 | menekan Kirim | tidak ada tanda hitungan tidak cocok |
| K8 | kamera tidak bisa dibuka | menyimpan panen dengan alasan | panen tersimpan dengan label tanpa foto |
| K9 | harga nota dipotong karena getah tercampur | pemilik membuka laporan | alasan "tercampur" dan foto panennya tampil bersama harga |

## Tasklist

- [x] **UC-17-T1** Buat Beranda penggarap dan pemilih kebun: Panen, lalu pekerjaan berikutnya dan bagi hasil dari semua kebun dengan nama kebunnya.
    - Tempat: `lib/fitur/kebun/ui/`
    - Selesai bila: tombol Panen langsung terlihat tanpa menggulir; ada uji untuk nol, satu, dan tiga kebun.
- [x] **UC-17-T2** Buat pencatatan panen dengan kamera dan lokasi.
    - Tempat: `lib/fitur/kebun/`
    - Selesai bila: uji izin lokasi ditolak dan lokasi tiruan.
- [x] **UC-17-T3** Buat pencatatan penjualan dan hitungan ulang.
    - Tempat: `lib/fitur/kebun/domain/`
    - Selesai bila: uji cocok, tidak cocok, tanpa harga.
- [x] **UC-17-T4** Buat hubungan panen dan nota beserta sisa kg.
    - Tempat: `lib/fitur/kebun/domain/`
    - Selesai bila: uji satu ke banyak dan banyak ke satu.
- [x] **UC-17-T5** Buat pembagian satu nota ke beberapa kebun.
    - Tempat: `lib/fitur/kebun/domain/`, `lib/fitur/kebun/ui/`
    - Selesai bila: `R5_dua_lahan` lulus; jumlah kg yang tidak sama ditolak; semua baris ditulis dalam satu transaksi.
- [x] **UC-17-T6** Buat Riwayat penggarap dengan saringan per kebun.
    - Tempat: `lib/fitur/kebun/ui/`
    - Selesai bila: laporan yang belum terkirim ditandai.
- [x] **UC-17-T7** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: penggarap lama tidak menerima catatan setelah tanggal berhentinya; pemilik tidak menerima baris kebun lain dari kelompok nota yang sama.
- [x] **UC-17-T8** Tambahkan panen tanpa foto, kg perkiraan, dan ongkos di nota.
    - Tempat: `lib/fitur/kebun/`
    - Selesai bila: uji ketiga cara mengusulkan kg; tanpa alasan, panen tanpa foto tidak bisa disimpan.
- [x] **UC-17-T9** Tambahkan hasil yang hilang di jalan, brondolan, dan alasan mutu getah.
    - Tempat: `lib/fitur/kebun/`
    - Selesai bila: uji ketiganya; panen yang hilang tidak bisa disimpan tanpa foto atau catatan.
- [x] **UC-17-T10** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

- [x] **UC-17-T11** Tambahkan alasan mutu "mentah" dan foto layar timbangan.
    - Tempat: `lib/fitur/kebun/`, `supabase/migrations/`
    - Selesai bila: uji keduanya; panen tetap bisa disimpan tanpa foto timbangan.

## Catatan pengerjaan

- `UC-17-T11`: pilihan "Buah mentah" tampil untuk kebun sawit, dan foto layar timbangan bisa diambil setelah beratnya diisi. Fotonya tidak wajib.
- Riwayat penggarap punya tombol untuk panen yang ditahan, dijual lagi, atau hilang. Foto panen lama tidak pernah diganti, dan pemilik mendapat kabar saat panen hilang.
- Pemilik bisa mencatat penjualan dari rincian lahan. Penggarap mendapat kabar dan menyetujuinya di Riwayat.

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
