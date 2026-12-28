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

## Aturan

- Porsi mengikuti R8.
- Untuk pupuk dan obat, isi jumlah yang dibeli. Stok = jumlah dibeli − jumlah ditebar. Sisa yang tidak dijelaskan lebih dari 30 hari ditanyakan.
- Tandai biaya bila foto notanya sama dengan biaya lain, atau harga per satuannya lebih dari 20% di atas pembelian sebelumnya.
- Tampilan uang keluar memakai `tanggal_bayar`. Tampilan beban memakai tahun `tanggal_pakai`, dibagi 12 bulan.
- Biaya menulis `buku_kas` hanya setelah disetujui. Biaya yang dicatat pemilik langsung disetujui.
- Dibayar pemilik: tulis `biaya_ditanggung_penggarap` sebesar jumlah − porsi pemilik. Dibayar penggarap: tulis `penggantian` sebesar porsi pemilik. Lewati bila nol.
- Realisasi yang lebih kecil ditampilkan bersama jumlah pekerjaan yang selesai.

## Data dan layar

- **Tabel:** `biaya_kebun`, `anggaran_kebun`, `buku_kas`
- **Layar:** Biaya kebun; Tambah biaya; Anggaran dan realisasi; Bayar penggantian

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | biaya Rp1.000.000 dibagi dua dan dibayar penggarap | disetujui | penggantian Rp500.000 |
| K2 | anggaran Rp5.200.000 dan realisasi Rp5.050.000 | membuka anggaran | selisih −Rp150.000 |
| K3 | biaya belum disetujui | membuka laporan bersih | biaya itu tidak dihitung |
| K4 | dibeli 10 karung pupuk dan ditebar 7 | 30 hari setelah pemupukan | muncul pertanyaan tentang 3 karung sisanya |
| K5 | satu foto nota belanja dipakai untuk dua biaya | biaya kedua dicatat | keduanya ditandai |

## Tasklist

- [ ] **UC-22-T1** Buat `HitungBiaya` untuk R8 dan pembagian per luas.
    - Tempat: `lib/fitur/biaya/domain/`
    - Selesai bila: uji empat cara tanggung dan sisa pembagian.
- [ ] **UC-22-T2** Buat repository, persetujuan, dan baris buku kas.
    - Tempat: `lib/fitur/biaya/data/`
    - Selesai bila: uji kedua pembayar.
- [ ] **UC-22-T3** Buat layar biaya dan persetujuan.
    - Tempat: `lib/fitur/biaya/ui/`
    - Selesai bila: penggarap tidak bisa menyetujui biayanya sendiri.
- [ ] **UC-22-T4** Buat anggaran, realisasi, dan stok.
    - Tempat: `lib/fitur/biaya/ui/`
    - Selesai bila: biaya per hektare dan per kg cocok dengan contoh: Rp2.525.000 untuk 2 ha.
- [ ] **UC-22-T5** Buat pembayaran penggantian.
    - Tempat: `lib/fitur/biaya/`
    - Selesai bila: saldo `efek_ganti` benar. Kasbon dikerjakan di UC-33.
- [ ] **UC-22-T6** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: persetujuan dijaga di server.
- [ ] **UC-22-T7** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
