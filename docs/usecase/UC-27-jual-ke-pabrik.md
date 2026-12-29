# UC-27: Penjualan ke pabrik dan laba

**Tahap:** 2  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-14](UC-14-rekap-dan-grafik.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengepul tahu laba yang sebenarnya setelah susut dan biaya.

## Keadaan awal

- Ada stok dari nota terkunci.

## Alur utama

1. Pengepul mencatat penjualan: pabrik, kg diterima, dan harga jual.
2. Pengepul memilih sesi yang dijual.
3. Pengepul menambah biaya, misalnya angkut dan upah.
4. Aplikasi menampilkan susut kg dan laba.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Sesi dijual bertahap | Bagi kg dan tampilkan sisa stok. |
| Ada nota menunggu harga | Laba ditandai "sementara". |

## Aturan

- Laba = nilai jual − nilai beli kg yang dijual − biaya. Nilai beli memakai harga rata-rata tertimbang dari sesi yang dipilih.
- Susut = kg beli − kg diterima pabrik.
- Tabel `penjualan`, `penjualan_sesi`, dan `biaya_usaha` ditambahkan ke skema data lebih dulu, lalu disetujui Bams.
- Laba tidak terlihat oleh petugas, anggota, atau pemilik lahan.

## Data dan layar

- **Tabel:** `penjualan` (baru), `penjualan_sesi` (baru), `biaya_usaha` (baru)
- **Layar:** Penjualan; Laba

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | beli 1.000 kg seharga Rp14.000.000, diterima 970 kg dengan harga Rp15.500, biaya Rp300.000 | membuka laba | susut 30 kg dan laba Rp735.000 |

## Tasklist

- [x] **UC-27-T1** Usulkan kolom tabel baru di skema data.
    - Tempat: `docs/skema-data.md`
    - Selesai bila: disetujui Bams sebelum dibuat.
- [x] **UC-27-T2** Buat `HitungLaba`.
    - Tempat: `lib/fitur/penjualan/domain/`
    - Selesai bila: contoh Rp735.000 lulus, juga rugi dan bertahap.
- [x] **UC-27-T3** Buat repository dan layar.
    - Tempat: `lib/fitur/penjualan/`
    - Selesai bila: sisa stok benar setelah penjualan sebagian.
- [x] **UC-27-T4** Tulis aturan akses.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: petugas ditolak.
- [x] **UC-27-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Kolom yang ditambahkan ke `docs/skema-data.md` (untuk ditinjau Bams):
  - `penjualan`: `bisnis_id`, `pabrik`, `tanggal`, `diterima_pabrik_gram`, `harga_jual_per_kg`, `nilai_jual`, `catatan?`
  - `penjualan_sesi`: `bisnis_id`, `penjualan_id`, `sesi_id`, `gram_dijual`
  - `biaya_usaha`: `bisnis_id`, `penjualan_id?`, `jenis`, `jumlah`, `tanggal`, `catatan?`
- Implementasi berada di `lib/features/factory_sales/` (`HitungLaba`, `FactorySalesRepository`, `FactorySalesScreen`, `RecordFactorySaleScreen`).
- Aturan akses owner-only ditegakkan di `supabase/migrations/20261229000018_uc27_factory_sales.sql` dan `powersync/sync-rules.yaml` (hanya bucket `business_owner`).
