# UC-23: Laporan penghasilan bersih pemilik

**Tahap:** 1  
**Pelaku:** Pemilik lahan  
**Prasyarat:** [UC-18](UC-18-periksa-laporan-dan-uang.md), [UC-22](UC-22-biaya-kebun.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pemilik melihat pemasukan, pengeluaran, dan penghasilan bersih tiap kebun per bulan dan per tahun.

## Keadaan awal

- Ada penjualan atau biaya yang tercatat.

## Alur utama

1. Pemilik membuka Laporan dan memilih kebun, atau semua kebun.
2. Pemilik memilih tahun.
3. Aplikasi menampilkan pemasukan, pengeluaran, bersih, dan "sudah di tangan".
4. Grafik 12 bulan menampilkan pemasukan, pengeluaran, dan bersih.
5. Pemilik mengetuk satu bulan untuk melihat rincian sampai ke nota.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Bulan rugi | Tampilkan angka minus. |
| Ada nota menunggu harga | Tidak dihitung. Sebutkan jumlah dan kg-nya. |
| Ada laporan yang belum terverifikasi | Tetap dihitung. Sebutkan rupiahnya di bawah total. |
| Nota dikoreksi | Bulan asalnya berubah dan diberi tanda "diperbarui". |
| Ada investasi | Tampilkan di baris terpisah, di luar bersih. |

## Aturan

- Bersih mengikuti R9 dan "sudah di tangan" mengikuti R10.
- Pemasukan masuk ke bulan `tanggal` nota. Pengeluaran bawaan masuk ke bulan `tanggal_bayar`.
- Pilihan "beban merata" hanya mengubah cara pengeluaran dibagi per bulan.
- Pada tahap 1 laporan tampil di aplikasi. PDF ada di UC-30.
- Laporan semua kebun menjumlahkan rupiah. Kg karet dan sawit tetap dipisah.
- Lahan yang sudah berhenti tetap ikut di tahun saat masih menghasilkan atau berbiaya.
- Semua kebun diurutkan menurut bersih per hektare.

## Data dan layar

- **Tabel:** `nota_lahan`, `biaya_kebun`, `setoran`
- **Layar:** Laporan bersih; Rincian bulan; Perbandingan kebun

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | penjualan setahun Rp55.440.000, bagi dua, biaya pemilik Rp5.050.000 | membuka laporan tahun itu | bersih Rp22.670.000 |
| K2 | penjualan Rp10.000.000, bagi dua, biaya Rp1.000.000 dipotong sebelum dibagi | membuka laporan | bersih Rp4.500.000 |
| K3 | bagian Rp665.000 belum diterima | membuka laporan | masuk ke bersih, tetapi tidak ke "sudah di tangan" |
| K4 | pemilik punya tiga kebun | memilih semua kebun | pemasukan, pengeluaran, dan bersih sama dengan jumlah ketiga laporan kebun |

## Tasklist

- [x] **UC-23-T1** Buat `HitungBersih` untuk R9 dan R10.
    - Tempat: `lib/fitur/laporan_pemilik/domain/`
    - Selesai bila: `R9_penghasilan_bersih` lulus.
- [x] **UC-23-T2** Buat kueri per bulan dan per kebun.
    - Tempat: `lib/fitur/laporan_pemilik/data/`
    - Selesai bila: jumlah 12 bulan sama dengan total setahun; jumlah per kebun sama dengan laporan semua kebun.
- [x] **UC-23-T3** Buat layar ringkasan dan grafik bulanan.
    - Tempat: `lib/fitur/laporan_pemilik/ui/`
    - Selesai bila: bulan minus tampil di bawah garis nol.
- [x] **UC-23-T4** Buat rincian sampai ke nota dan biaya.
    - Tempat: `lib/fitur/laporan_pemilik/ui/`
    - Selesai bila: setiap angka bisa ditelusuri.
- [x] **UC-23-T5** Buat pilihan beban merata dan perbandingan kebun.
    - Tempat: `lib/fitur/laporan_pemilik/`
    - Selesai bila: jumlah setahun pada dua tampilan dijelaskan bila berbeda karena stok.
- [x] **UC-23-T6** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
