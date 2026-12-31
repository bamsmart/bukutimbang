# UC-08: Catat timbang

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-05](UC-05-kelola-dan-undang-anggota.md), [UC-06](UC-06-rencana-harga.md), [UC-07](UC-07-atur-potongan.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Satu setoran tercatat cepat dan benar, termasuk beberapa timbangan dan beberapa kualitas.

## Keadaan awal

- Ada bisnis, tempat, kualitas, dan minimal satu anggota.

## Alur utama

1. Pengepul menekan Timbang. Sesi hari ini di tempat itu dibuka atau dilanjutkan.
2. Pengepul memilih anggota.
3. Pengepul memilih kualitas dan mengetik kg di papan angka besar.
4. Tara, jumlah karung, dan foto diisi bila perlu.
5. Aplikasi menampilkan potongan, netto, harga, dan nilai.
6. Pengepul menekan Tambah timbangan untuk mengulang.
7. Total kg dan rupiah tampil terus di bawah layar.
8. Pengepul menekan Selesai dan masuk ke pemeriksaan nota (UC-09).

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Angka lebih dari 3 kali kebiasaan anggota | Minta konfirmasi. Kebiasaan = nilai tengah 10 timbangan terakhir; lewati bila datanya kurang dari 3. |
| Tara melebihi bruto | Tolak dan sorot kolom tara. |
| Aplikasi tertutup di tengah jalan | Draf tersimpan setiap timbangan, lalu ditawarkan untuk dilanjutkan. |
| Berat melewati batas wajib foto | Tombol Selesai mati sampai foto diambil. |
| Panen diantar orang lain | Isi nama pengantar. Nota tetap atas nama anggota. |
| Sesi ditutup padahal ada draf | Tampilkan drafnya dan minta diselesaikan atau dibuang. |
| Harga khusus untuk satu orang | Harga boleh diubah di nota itu dengan alasan singkat. Nota diberi label "harga khusus". Daftar harga tidak berubah. |
| Ada ongkos angkut atau bonus dalam rupiah | Isi sebagai penyesuaian dengan keterangan. Barisnya tampil terpisah di nota, bukan disembunyikan dalam harga. |
| Tombol tersentuh dua kali, atau berat yang sama masuk dua kali berturut-turut | Tombol mati setelah ditekan. Bila berat yang sama masuk lagi dalam 1 menit, tanyakan "Ini karung yang berbeda?". |
| Setoran yang sama dicatat dari dua HP | Bila anggota, tanggal, dan netto sama persis dari dua `kode_hp`, tandai "mungkin tercatat dua kali". Pengepul memilih: memang dua setoran, atau batalkan salah satu lewat UC-13. |
| HP mati, lalu nota kertas disalin belakangan | Pilih tanggal kejadian, paling lama 30 hari ke belakang. Harga dan potongan memakai yang berlaku pada tanggal itu, dan nota diberi label "dicatat belakangan". |
| Sesi melewati tengah malam atau lupa ditutup | Sesi tetap memakai tanggal saat dibuka. Saat menekan Timbang di hari berikutnya, tanyakan: lanjutkan sesi kemarin atau buka sesi baru. |

## Aturan

- Hitungan mengikuti R1 sampai R3.
- Harga dan rincian potongan disalin ke `timbangan` dan `potongan_timbangan`.
- Harga satu nota terkunci sejak timbangan pertamanya untuk kualitas itu.
- Koma selalu tanda desimal. Titik yang diikuti tepat 3 angka adalah tanda ribuan, jadi `1.250` = 1.250 kg. Titik yang diikuti 1 atau 2 angka dianggap desimal, jadi `52.4` = 52,4 kg. Ubah ke gram tanpa `double`.
- Hasilnya selalu ditulis ulang di layar, misalnya "1.250 kg", sebelum disimpan.
- Draf boleh diubah dan dibuang.

## Data dan layar

- **Tabel:** `sesi_timbang`, `nota`, `timbangan`, `potongan_timbangan`
- **Layar:** Timbang; Pilih anggota; Daftar sesi

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | harga Rp14.000 dan air 5% | menimbang 52,4 kg dan 47,6 kg | netto 95 kg dan total Rp1.330.000 |
| K2 | dua kualitas dalam satu setoran | keduanya ditimbang | harga dan potongan masing-masing benar |
| K3 | aplikasi dimatikan setelah timbangan kedua | dibuka lagi | draf berisi 2 timbangan ditawarkan |
| K4 | biasanya 50 kg | mengetik 524 | peringatan muncul |
| K5 | kolom kg | mengetik 1.250 | terbaca 1.250 kg, bukan 1,25 kg |
| K6 | 95 kg senilai Rp1.330.000 dan ongkos angkut Rp19.000 | memeriksa nota | total Rp1.311.000 dan ongkosnya tampil di baris sendiri |
| K7 | dua HP mencatat Darto 95 kg pada tanggal yang sama | keduanya terkirim | keduanya ditandai dan tidak ada yang dihapus otomatis |
| K8 | nota kertas tanggal 20 disalin tanggal 22 | memilih tanggal 20 | harga tanggal 20 yang dipakai |

## Tasklist

- [x] **UC-08-T1** Buat pengubah teks kg ke gram dan format sebaliknya.
    - Tempat: `lib/inti/berat/`
    - Selesai bila: ada uji untuk 52,4; 52.4; 0,05; 1.250; 1.250,5; kosong; huruf.
- [x] **UC-08-T2** Buat `HitungNota` untuk R3.
    - Tempat: `lib/fitur/timbang/domain/`
    - Selesai bila: uji `R3_total_nota` dan `R2_R3_timbangan` lulus.
- [x] **UC-08-T3** Buat repository sesi, nota draf, dan timbangan.
    - Tempat: `lib/fitur/timbang/data/`
    - Selesai bila: satu timbangan beserta potongannya tersimpan dalam satu transaksi.
- [x] **UC-08-T4** Buat papan angka dan layar Timbang.
    - Tempat: `lib/fitur/timbang/ui/`
    - Selesai bila: bisa dipakai satu tangan; tombol minimal 56 dp; uji widget contoh Rp1.330.000.
- [x] **UC-08-T5** Tambahkan foto, tara, karung, dan pengantar.
    - Tempat: `lib/fitur/timbang/ui/`
    - Selesai bila: foto tersimpan di HP dalam mode pesawat.
- [x] **UC-08-T6** Buat peringatan angka janggal dan pemulihan draf.
    - Tempat: `lib/fitur/timbang/domain/`
    - Selesai bila: uji 3 kali kebiasaan dan data kurang dari 3.
- [x] **UC-08-T7** Buat Daftar sesi: tempat dan tanggal.
    - Tempat: `lib/fitur/timbang/ui/`
    - Selesai bila: uji urutan dan total per sesi.
- [x] **UC-08-T8** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: bisnis lain tidak terbaca.
- [x] **UC-08-T9** Tambahkan harga khusus dan penyesuaian rupiah.
    - Tempat: `lib/fitur/timbang/`
    - Selesai bila: `R3_total_nota` lulus, termasuk yang memakai penyesuaian; tanpa keterangan tidak bisa disimpan.
- [x] **UC-08-T10** Tambahkan tanggal kejadian, sesi kemarin, dan penanda setoran ganda.
    - Tempat: `lib/fitur/timbang/`, `supabase/migrations/`
    - Selesai bila: uji harga tanggal lama, sesi lewat tengah malam, dan dua `kode_hp`.
- [ ] **UC-08-T11** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Kode fitur timbang mengikuti konvensi penamaan bahasa Inggris di `lib/features/weighing/` dan pengubah berat di `lib/core/weight/weight.dart`.
- **UC-08-T1**: `parseKgToGram` tanpa `double` di `lib/core/weight/weight.dart` (mendukung `52,4`, `52.4`, `0,05`, `1.250` sebagai ribuan K5, `1.250,5`, serta menolak kosong/huruf/negatif).
- **UC-08-T2, T6, T9, T10 (domain)**: `calculateWeighing`, `calculateReceiptTotals` (`R2_R3_timbangan` & `R3_total_nota` lulus termasuk penyesuaian wajib keterangan), `isUnusualWeight` (> 3x median 10 timbangan terakhir K4), `isDuplicateRapidWeighing`, `isValidBackdatedEventDate` (maks 30 hari K8), dan `findDuplicateDeviceReceiptIds` (deteksi dua `kode_hp` tanpa hapus otomatis K7).
- **UC-08-T3, T5, T7**: `WeighingRepository` (simpan `timbangan` + `potongan_timbangan` + `antrean_foto` + total `nota` dalam satu transaksi, pemulihan draf K3, sesi kemarin, daftar sesi dengan total) dan layar `WeighingScreen` (papan angka ≥ 56 dp, K1 Rp1.330.000, K4 izin ubah potongan) + `SessionsListScreen`.
- **UC-08-T8**: migrasi RLS `supabase/migrations/20261229000003_uc08_weighing_rls.sql` dan uji statis `test/supabase/uc08_weighing_rls_test.dart` selesai; eksekusi SQL langsung menunggu Docker & Supabase CLI. Prasyarat aplikasi untuk `UC-09` terpenuhi.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`.
