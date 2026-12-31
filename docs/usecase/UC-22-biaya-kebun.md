# UC-22: Catat biaya kebun dan anggaran tahunan

**Tahap:** 1  
**Pelaku:** Pemilik lahan, penggarap  
**Prasyarat:** [UC-15](UC-15-daftarkan-lahan.md), [UC-21](UC-21-kalender-kebun.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Semua biaya operasional tercatat dengan bukti dan jelas siapa yang menanggungnya.

## Keadaan awal

- Lahan aktif.

## Alur utama

1. Penggarap atau pemilik menekan Tambah biaya.
2. Ia mengisi jenis, jumlah, tanggal bayar, siapa yang membayar, dan foto nota.
3. Penanggung terisi dari aturan lahan dan bisa diubah pemilik.
4. Pemilik menyetujui biaya yang dicatat penggarap.
5. Biaya masuk ke realisasi tahun itu dan ke laporan bersih.
6. Pemilik membandingkan anggaran dan realisasi.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Penggarap menalangi | Porsi pemilik menjadi penggantian yang harus dibayar. |
| Biaya ditolak | Tidak dihitung. Alasannya tampil ke penggarap. |
| Satu nota untuk beberapa kebun | Bagi menurut luas, lalu boleh diubah. Jumlahnya harus tepat sama. Tiap pemilik hanya melihat dan menyetujui bagian kebunnya. |
| Pupuk belum dipakai | Kosongkan `tanggal_pakai`. Tampil sebagai stok. |
| Peremajaan atau alat mahal | Pilih golongan investasi. |
| Salah catat setelah disetujui | Batalkan dengan pembalik dan catat ulang. |
| Penggarap diberi upah | Catat jenis "Upah" untuk masa kerja atau kg tertentu. Porsi pemilik 100%, tanpa dipotong lagi dari bagi hasil. |
| Pemilik memberi bonus rajin | UC-32 mencatat jenis "Bonus" dengan porsi pemilik 100%. |
| Pemilik membayar toko langsung | Pemilik mencatat biaya dan foto bukti bayar. Penggarap memotret barang yang datang, dengan merek dan jumlah karung terlihat, lalu menekan Barang diterima. |
| Barang yang datang kurang atau mereknya berbeda | Penggarap menekan Tidak sesuai dan mengisi jumlah yang datang. Pemilik mendapat kabar, dan stok memakai jumlah yang datang. |
| Belanja di atas batas | Penggarap menekan Minta izin dan mengisi perkiraan biaya serta foto keadaannya. Setelah dibayar, ia melengkapi tanggal bayar dan foto nota, lalu pemilik menyetujui. |
| Belanja mendesak tanpa izin | Tetap bisa dicatat dengan alasan. Diberi label "tanpa izin dulu", dan pemilik yang memutuskan. |
| Upah borongan, misalnya semprot atau tebas | Isi luas, kg, atau jumlah pokok. Aplikasi mengalikannya dengan tarif yang disepakati. |
| Upah harian | Isi nama dan hari kerja tiap orang, dan lampirkan foto saat bekerja. |
| Ongkos panen atau angkut sudah dipotong di nota | Tampilkan nota itu dan tanyakan "Ongkos ini sudah dipotong di nota?". |
| Alat rusak, hilang, atau diganti | Ubah keadaan alat dengan foto. Biaya alat pengganti menunjuk ke alat lama. |

## Aturan

- Porsi mengikuti R8.
- Untuk pupuk dan obat, isi jumlah yang dibeli. Stok = jumlah dibeli − jumlah ditebar. Sisa yang tidak dijelaskan lebih dari 30 hari ditanyakan.
- Tandai biaya bila foto notanya sama dengan biaya lain, atau harga per satuannya lebih dari 20% di atas pembelian sebelumnya.
- Tampilan uang keluar memakai `tanggal_bayar`. Tampilan beban memakai tahun `tanggal_pakai`, dibagi 12 bulan.
- Biaya menulis `buku_kas` hanya setelah disetujui. Biaya yang dicatat pemilik langsung disetujui.
- Dibayar pemilik: tulis `biaya_ditanggung_penggarap` sebesar jumlah − porsi pemilik. Dibayar penggarap: tulis `penggantian` sebesar porsi pemilik. Lewati bila nol.
- Realisasi yang lebih kecil ditampilkan bersama jumlah pekerjaan yang selesai.
- Layar Tambah biaya milik pemilik menawarkan "Saya bayar toko langsung" sebagai pilihan pertama untuk pupuk, obat, dan alat.
- `batas_belanja_tanpa_izin` diisi pemilik per garapan dan ditampilkan ke penggarap. Tidak ada angka bawaan. Bila kosong, semua belanja boleh tanpa izin dulu tetapi tetap perlu disetujui.
- Izin bukan persetujuan biaya. Biaya baru dihitung setelah dibayar, dilengkapi nota, dan disetujui.
- Upah mengikuti R18 dan `tarif_kerja`. Tarif diisi pemilik setelah menanyakan harga setempat; aplikasi tidak memberi angka bawaan.
- Biaya jenis panen atau angkut ditanyakan bila ada `nota_lahan` dengan `penyesuaian` minus dalam 3 hari sebelum atau sesudah tanggalnya.
- Alat dicek tiap enam bulan: penggarap memotret alat yang ada di daftar.
- Setiap tanda berupa pertanyaan di `pemeriksaan` dengan `biaya_kebun_id`. Pemilik tetap bisa menyetujui biaya yang ditandai.
- Hanya nama pekerja yang disimpan. Jangan meminta KTP.

## Data dan layar

- **Tabel:** `biaya_kebun`, `anggaran_kebun`, `buku_kas`, `tarif_kerja`, `pekerja_biaya`, `barang_kebun`, `pemeriksaan`
- **Layar:** Biaya kebun; Tambah biaya; Minta izin belanja; Barang diterima; Tarif kerja; Daftar alat; Anggaran dan realisasi; Bayar penggantian

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | biaya Rp1.000.000 dibagi dua dan dibayar penggarap | disetujui | penggantian Rp500.000 |
| K2 | anggaran Rp5.200.000 dan realisasi Rp5.050.000 | membuka anggaran | selisih −Rp150.000 |
| K3 | biaya belum disetujui | membuka laporan bersih | biaya itu tidak dihitung |
| K4 | dibeli 10 karung pupuk dan ditebar 7 | 30 hari setelah pemupukan | muncul pertanyaan tentang 3 karung sisanya |
| K5 | satu foto nota belanja dipakai untuk dua biaya | biaya kedua dicatat | keduanya ditandai |
| K6 | luas kebun 2 ha dan semprot ditagih 3 ha | biaya dikirim | ditandai "luas kerja lebih besar dari luas kebun" |
| K7 | tarif panen Rp250 per kg, 1.250 kg, ditagih Rp400.000 | biaya dikirim | hitungan Rp312.500 tampil di samping tagihan, dan biayanya ditandai |
| K8 | batas belanja Rp300.000 dan perkiraan Rp800.000 | penggarap meminta izin | pemilik mendapat kabar, dan jumlah itu belum masuk laporan bersih atau saldo |
| K9 | nota 10 Juni memotong ongkos angkut Rp150.000 | biaya angkut tanggal 11 Juni dicatat | muncul pertanyaan apakah ongkos itu sudah dipotong |
| K10 | pemilik membayar 10 karung dan yang datang 8 | penggarap menekan Tidak sesuai | stok bertambah 8 dan pemilik mendapat kabar |
| K11 | upah harian 6 hari kerja, tetapi nama yang diisi hanya berjumlah 4 hari | menekan Kirim | tidak bisa dikirim sampai jumlahnya sama |

## Tasklist

- [x] **UC-22-T1** Buat `HitungBiaya` untuk R8 dan pembagian per luas.
    - Tempat: `lib/fitur/biaya/domain/`
    - Selesai bila: uji empat cara tanggung dan sisa pembagian.
- [x] **UC-22-T2** Buat repository, persetujuan, dan baris buku kas.
    - Tempat: `lib/fitur/biaya/data/`
    - Selesai bila: uji kedua pembayar.
- [x] **UC-22-T3** Buat layar biaya dan persetujuan.
    - Tempat: `lib/fitur/biaya/ui/`
    - Selesai bila: penggarap tidak bisa menyetujui biayanya sendiri.
- [x] **UC-22-T4** Buat anggaran, realisasi, dan stok.
    - Tempat: `lib/fitur/biaya/ui/`
    - Selesai bila: biaya per hektare dan per kg cocok dengan contoh: Rp2.525.000 untuk 2 ha.
- [x] **UC-22-T5** Buat pembayaran penggantian.
    - Tempat: `lib/fitur/biaya/`
    - Selesai bila: saldo `efek_ganti` benar. Kasbon dikerjakan di UC-33.
- [x] **UC-22-T6** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: persetujuan dijaga di server.
- [ ] **UC-22-T7** Buat tarif kerja, upah borongan dan harian, serta tandanya.
    - Tempat: `lib/fitur/biaya/`
    - Selesai bila: semua baris `R18_upah_kerja` lulus; uji nama pekerja yang jumlah harinya tidak sama, dan ongkos yang sudah dipotong di nota.
- [ ] **UC-22-T8** Buat izin belanja, bayar toko langsung, dan serah terima barang.
    - Tempat: `lib/fitur/biaya/`, `supabase/migrations/`
    - Selesai bila: penggarap tidak bisa mengisi `izin_pada`; biaya tanpa `tanggal_bayar` tidak bisa disetujui dan tidak masuk laporan; stok memakai jumlah yang datang.
- [ ] **UC-22-T9** Buat daftar alat dan cek enam bulanan.
    - Tempat: `lib/fitur/biaya/`
    - Selesai bila: uji alat ada, rusak, hilang, dan diganti; alat pengganti menunjuk ke alat lama.
- [ ] **UC-22-T10** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tugas T7 sampai T9 ditambahkan 31 Desember 2026 untuk menekan kecurangan biaya. Tugas pemeriksaan yang dulu bernomor T7 sekarang T10.

Semua tugas memakai kamera HP, SQLite, dan server yang sudah ada. Jangan menambah layanan berbayar, misalnya pembaca nota otomatis atau pembayaran digital. Izin, foto, dan serah terima tetap bisa dicatat tanpa sinyal, lalu terkirim belakangan.

Hasil membaca kode `main` (`84a4c1a`), 31 Desember 2026. Tugasnya bertanda selesai, tetapi bagian ini belum bisa dipakai dari layar:

- Isi anggaran tahunan: `saveAnnualBudget` ada, tetapi belum ada layar yang memanggilnya (T4).
- Batalkan biaya yang sudah disetujui: `cancelApprovedExpense` ada, tetapi belum ada tombolnya (T3).
- Bagi satu nota ke beberapa kebun: `splitExpenseByPlotArea` ada, tetapi belum dipakai layar (T3).
- Foto nota: tombolnya mengisi path palsu dan `foto_sha256` tidak pernah dikirim, sehingga tanda foto ganda (K5) tidak muncul. Ditangani di branch `perbaikan-kesiapan-uat-2`.

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.

Keadaan T7 sampai T9 di branch `lengkapi-biaya-kebun`: hitungan, penyimpanan, aturan server, aturan sinkron, dan ujinya sudah ada. Tugasnya belum dicentang karena layarnya belum ada. Yang tersisa, menunggu branch `perbaikan-kesiapan-uat-2` digabung supaya tidak bentrok:

- Layar tarif kerja, upah, izin belanja, serah terima barang, dan daftar alat, serta layar anggaran, pembatalan biaya, dan pembagian nota ke beberapa kebun.
- `ExpenseRepository` belum mengenal biaya tanpa `tanggal_bayar`. Perbaiki pembacaannya, persetujuannya, dan stoknya sebelum layar izin belanja dibuka.
- `ExpenseRepository._insertExpenseCheck` menyimpan id biaya di `nota_lahan_id`. Pindahkan ke `biaya_kebun_id`, dan isi `garapan_id` karena server mewajibkannya.
