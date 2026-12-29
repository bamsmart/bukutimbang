# UC-14: Rekap, belum dibayar, dan grafik

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-11](UC-11-bayar-nota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengepul melihat perolehan anggota, siapa yang belum dibayar, dan naik turunnya kg serta harga.

## Keadaan awal

- Ada minimal satu nota terkunci.

## Alur utama

1. Pengepul membuka Laporan.
2. Pengepul memilih sesi, bulan, atau rentang tanggal.
3. Aplikasi menampilkan total kg, rupiah, sudah dibayar, dan belum dibayar, lalu rincian per anggota.
4. Pengepul membuka Belum dibayar, urut dari yang terlama.
5. Pengepul membuka Grafik untuk kg dan harga rata-rata per bulan.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Belum ada data | Tampilkan penjelasan singkat dan tombol Timbang. |
| Ada nota menunggu harga | Sebutkan jumlah nota dan kg-nya di bawah total. |
| Ada nota dibatalkan | Tidak dihitung, tetapi bisa ditampilkan lewat pilihan. |

## Aturan

- Harga rata-rata = jumlah nilai timbangan dibagi total netto, bukan rata-rata harga. Penyesuaian rupiah tidak ikut dihitung.
- Hanya nota terkunci yang masuk total rupiah.
- Setiap angka bisa diketuk sampai ke notanya.
- Kg dan harga memakai dua grafik terpisah, bukan dua sumbu dalam satu grafik.

## Data dan layar

- **Tabel:** `nota`, `timbangan`, `buku_kas`
- **Layar:** Laporan; Belum dibayar; Grafik

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | 3 nota, satu dibatalkan | membuka rekap | hanya 2 nota yang dihitung |
| K2 | nota tertua belum lunas | membuka Belum dibayar | nota itu paling atas |
| K3 | 95 kg senilai Rp1.330.000 | membuka grafik | harga rata-rata Rp14.000 |

## Tasklist

- [x] **UC-14-T1** Buat kueri rekap per sesi, anggota, dan rentang.
    - Tempat: `lib/fitur/laporan_pengepul/data/`
    - Selesai bila: uji dengan nota batal, sebagian bayar, dan menunggu harga.
- [x] **UC-14-T2** Buat layar rekap dan Belum dibayar.
    - Tempat: `lib/fitur/laporan_pengepul/ui/`
    - Selesai bila: ketukan membuka nota yang benar.
- [x] **UC-14-T3** Buat grafik kg dan harga per bulan.
    - Tempat: `lib/fitur/laporan_pengepul/ui/`
    - Selesai bila: bulan kosong tampil kosong, bukan disambung.
- [x] **UC-14-T4** Sambungkan angka hari ini di beranda.
    - Tempat: `lib/fitur/beranda_pengepul/`
    - Selesai bila: ada uji untuk berubah begitu nota dikunci.
- [x] **UC-14-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Selesai diimplementasikan di `lib/features/collector_reports/` dan `lib/features/collector_home/` (`flutter analyze` & `flutter test` bersih).
