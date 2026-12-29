# UC-30: Ekspor PDF dan Excel

**Tahap:** 2  
**Pelaku:** Pengepul, pemilik lahan  
**Prasyarat:** [UC-14](UC-14-rekap-dan-grafik.md), [UC-23](UC-23-laporan-penghasilan-bersih.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Laporan bisa disimpan atau dibagikan di luar aplikasi.

## Keadaan awal

- Ada data laporan.

## Alur utama

1. Pengguna membuka laporan dan menekan Bagikan.
2. Pengguna memilih PDF atau Excel.
3. File dibuat di HP dan menu berbagi terbuka.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Data sangat banyak | Tampilkan kemajuan dan sediakan tombol batal. |
| Tanpa sinyal | Tetap berhasil dari data di HP. Foto yang belum ada ditulis "foto belum diunduh". |

## Aturan

- Angka di file sama persis dengan layar, karena memakai fungsi hitung yang sama.
- File memuat tanggal dibuat dan jumlah laporan yang belum terverifikasi.
- Di Excel, uang dan kg berupa angka, bukan teks.

## Data dan layar

- **Tabel:** Sama dengan laporan asal
- **Layar:** Pilih format

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | laporan bersih Rp22.670.000 | diekspor | angka di PDF dan Excel sama |

## Tasklist

- [x] **UC-30-T1** Buat ekspor PDF.
    - Tempat: `lib/features/export/`
    - Selesai bila: uji isi: total sama dengan `HitungBersih`.
- [x] **UC-30-T2** Buat ekspor Excel.
    - Tempat: `lib/features/export/`
    - Selesai bila: sel angka bertipe angka.
- [x] **UC-30-T3** Pasang tombol di dua laporan.
    - Tempat: `lib/features/collector_reports/ui/`, `lib/features/owner_reports/ui/`
    - Selesai bila: jalan dalam mode pesawat.
- [x] **UC-30-T4** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Ekspor PDF (`PdfReportExporter`) dan Excel OOXML `.xlsx` (`ExcelReportExporter`) ditulis dengan Dart murni tanpa menambah paket eksternal, menghasilkan file langsung di penyimpanan lokal HP sehingga tetap bekerja 100% dalam mode pesawat.
- Data ekspor diambil langsung dari hasil `OwnerAnnualReport` (`HitungBersih` / `calculateOwnerNetIncomeR9`) dan `CollectorRecapSummary` sehingga seluruh angka identik dengan layar (teruji K1: Rp22.670.000).
- Sel uang (Rupiah) dan berat (kg, dikonversi dari `int` gram tanpa `double`) di Excel ditulis sebagai sel bertipe angka (`t="n"`), lengkap dengan tanggal dibuat, jumlah laporan belum terverifikasi, catatan `"foto belum diunduh"` saat foto belum tersedia luring, serta dukungan kemajuan dan tombol batal untuk data besar.
