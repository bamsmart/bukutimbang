# UC-15: Daftarkan lahan dan undang penggarap

**Tahap:** 1  
**Pelaku:** Pemilik lahan, penggarap  
**Prasyarat:** [UC-01](UC-01-masuk-dan-pilih-peran.md), [UC-02](UC-02-kerja-tanpa-sinyal.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pemilik mendaftarkan kebunnya, menyepakati bagi hasil, dan memberi penggarap akses.

## Keadaan awal

- Pengguna memilih "Saya punya lahan".

## Alur utama

1. Pemilik mengisi nama kebun, komoditas, luas, dan tahun tanam.
2. Pemilik menandai apakah kebun sudah menghasilkan.
3. Pemilik mengisi batas hari kosong. Nilai awal yang disarankan 14 hari dan bisa diubah.
4. Pemilik mengisi batas hari setor. Nilai awal yang disarankan 3 hari dan bisa diubah.
5. Pemilik mengisi nama penggarap, persentase bagi hasil, dan cara bayar.
6. Pemilik mengirim undangan lewat WA.
7. Penggarap masuk, membaca aturan bagi hasil dan pemantauan, lalu menekan Setuju.
8. Garapan menjadi aktif dan kode lahan terbit.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Pemilik menambah lahan berikutnya | Tekan Tambah lahan. Penggarap yang sudah dikenal bisa dipilih dari daftar, tetapi bagi hasil tetap diisi dan disetujui untuk lahan baru. |
| Pemilik juga menggarap lahan orang lain | Akun yang sama memegang dua peran. Lahan milik sendiri dan lahan garapan tampil di daftar terpisah. |
| Pemilik menggarap sendiri | Pilih "Saya garap sendiri". Bagian pemilik 100%, tanpa undangan. |
| Penggarap tidak punya smartphone | Garapan aktif tanpa akun penggarap. Pemilik mencatat, dan nama pencatat ditampilkan. |
| Penggarap menolak | Garapan tetap menunggu dan pemilik mendapat kabar. |
| Bagi hasil diubah | Buat `aturan_bagi` baru. Aturan lama berlaku sampai kedua pihak menyetujui yang baru. |
| Penggarap sudah menggarap kebun lain | Undangan baru menambah kebun di akun yang sama. Garapan lama tidak berubah, dan pemilik baru tidak diberi tahu tentang kebun lain itu. |
| Beberapa penggarap dalam satu lahan | Buat satu garapan dan satu kode untuk masing-masing. |
| Penggarap diberi upah, bukan bagi hasil | Pilih "Upah". Bagian pemilik 100%, dan upahnya dicatat sebagai biaya kebun lewat UC-22. Penggarap tetap melaporkan panen dan penjualan. |
| Undangan dibuka orang yang salah, atau penggarap berganti akun | Pemilik menekan Lepaskan akun, lalu mengundang ulang. Garapan dan riwayatnya tetap sama. |
| Penggarap yang tadinya tanpa HP kemudian punya akun | Undang dari garapan yang sudah ada, bukan membuat garapan baru. |
| Penggarap tanpa akun menyetujui bagi hasil | Foto perjanjian kertas yang ditandatangani. Persetujuannya diberi label "di kertas". |
| Hasil dikumpulkan atau ditimbang jauh dari kebun | Tambah titik tempat kumpul. Foto di sekitar titik itu tidak ditandai jauh. |
| Luas diubah karena salah isi, ditambah, atau dijual sebagian | Luas baru berlaku mulai bulan berjalan. Hasil wajar bulan yang sudah lewat tidak berubah, dan perubahannya masuk riwayat. |

## Aturan

- Luas diisi dalam hektare, lalu disimpan dalam m².
- Persentase 0 sampai 100, boleh dua angka desimal. Sediakan juga pilihan "bagi dua" (1/2), "bagi tiga" (1/3), "bagi empat" (1/4), dan "bagi lima" (2/5) untuk bagian pemilik. Istilah dan angkanya ditemukan di [penelitian Kampar](https://ejournal.uin-suska.ac.id/index.php/al-iqtishad/article/viewFile/6810/3908), dan bisa berbeda di daerah lain.
- Bagi tiga disimpan sebagai 3333 dan dihitung tepat 1/3, menurut R4.
- Pemantauan dan pengambilan lokasi saat memotret dijelaskan sebelum penggarap menyetujui.
- Satu akun pemilik boleh punya banyak lahan. Setiap lahan punya komoditas, luas, penggarap, bagi hasil, dan kode sendiri. Jangan membatasi jumlahnya.
- Satu akun penggarap boleh punya banyak garapan aktif, dengan pemilik dan bagi hasil yang berbeda.
- Layar persetujuan juga menyebut batas hari setor, pemeriksaan otomatis, dan kemungkinan cek acak, supaya penggarap tahu sejak awal.
- Tidak ada persentase bagi hasil bawaan. Pemilik wajib mengisinya.
- Foto perjanjian bertulis boleh dilampirkan walaupun kedua pihak menyetujui lewat aplikasi. Simpan di `foto_persetujuan_path`. Tidak wajib.

## Data dan layar

- **Tabel:** `lahan`, `garapan`, `aturan_bagi`, `kode_lahan`, `undangan`
- **Layar:** Daftar lahan; Isi lahan; Undang penggarap; Persetujuan penggarap

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | lahan 2 ha | disimpan | `luas_m2` berisi 20000 |
| K2 | penggarap belum setuju | kode lahan dicari | kode belum terbit |
| K3 | bagi hasil diganti dari 50% ke 60% dan baru pemilik yang setuju | nota baru masuk | tetap memakai 50% |
| K4 | pemilik menggarap sendiri | nota bernilai Rp700.000 masuk | bagian pemilik Rp700.000 |
| K5 | penggarap sudah menggarap Kebun Sungai milik orang lain | menyetujui undangan Kebun Simpang | kedua garapan aktif, dan tiap pemilik hanya melihat kebunnya |
| K6 | pemilik punya Kebun Simpang (karet) dan menambah Kebun Bukit (sawit) dengan penggarap yang sama | disimpan | ada dua lahan, dua garapan, dan dua kode yang berbeda |
| K7 | bagi tiga dan nilai Rp1.330.000 | nota masuk | bagian pemilik Rp443.333 dan penggarap Rp886.667 |
| K8 | penggarap dibayar dengan upah | nota Rp1.330.000 masuk | bagian pemilik Rp1.330.000, dan upahnya hanya tampil sebagai biaya |
| K9 | luas 2 ha diubah menjadi 3 ha pada bulan Juni | membuka bulan Mei | hasil wajar Mei tidak berubah |

## Tasklist

- [x] **UC-15-T1** Buat model dan validasi lahan, garapan, dan aturan bagi.
    - Tempat: `lib/fitur/lahan/domain/`
    - Selesai bila: ada uji untuk `R4_bagi_hasil` lulus; pemilih aturan menurut tanggal dan persetujuan benar.
- [x] **UC-15-T2** Buat repository dan transaksi pendaftaran.
    - Tempat: `lib/fitur/lahan/data/`
    - Selesai bila: uji ketiga jenis: digarap orang, digarap sendiri, tanpa akun; ada uji untuk satu pemilik dengan tiga lahan.
- [x] **UC-15-T3** Buat layar isi lahan, undang, dan setuju.
    - Tempat: `lib/fitur/lahan/ui/`
    - Selesai bila: uji widget: tanpa persentase tidak bisa lanjut.
- [x] **UC-15-T4** Perluas `terima-undangan` untuk penggarap.
    - Tempat: `supabase/functions/terima-undangan/`
    - Selesai bila: undangan untuk orang lain ditolak; undangan kedua menambah garapan tanpa mengubah yang pertama.
- [x] **UC-15-T5** Buat kode lahan setelah disetujui.
    - Tempat: `lib/fitur/lahan/domain/`
    - Selesai bila: kode acak, tidak berisi nama atau alamat.
- [x] **UC-15-T6** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: penggarap dengan dua kebun menerima keduanya; pemilik kebun pertama tidak menerima data kebun kedua.
- [x] **UC-15-T7** Tambahkan pilihan upah, bagi tiga, titik kumpul, ganti luas, Lepaskan akun, dan persetujuan kertas.
    - Tempat: `lib/fitur/lahan/`, `supabase/functions/terima-undangan/`
    - Selesai bila: semua baris `R4_bagi_hasil` lulus; garapan tidak bertambah saat akun diganti.
- [x] **UC-15-T8** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Selesai diimplementasikan di `lib/features/plots/`, `supabase/functions/terima-undangan/index.ts`, `supabase/migrations/20261229000008_uc15_plots_rls.sql`, dan `powersync/sync-rules.yaml` (`flutter analyze` & `flutter test` bersih).

- Layar "Atur kebun" menyambungkan ubah luas, usulan bagi hasil, ganti akun, dan penggarap kedua. Titik kumpul belum punya tombol karena aplikasi belum memakai layanan lokasi.
