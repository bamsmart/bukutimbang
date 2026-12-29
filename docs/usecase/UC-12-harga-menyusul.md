# UC-12: Harga menyusul

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-09](UC-09-kunci-dan-bagikan-nota.md), [UC-10](UC-10-utang-dan-cicilan.md), [UC-11](UC-11-bayar-nota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Kg dikunci sekarang, sedangkan harga diisi setelah harga pabrik keluar.

## Keadaan awal

- Nota draf dengan harga yang belum ada.

## Alur utama

1. Pengepul memilih "Harga menyusul" saat memeriksa nota.
2. Kg dan potongan terkunci. Total tertulis "menunggu harga".
3. Bila perlu, pengepul memberi uang muka.
4. Setelah harga keluar, pengepul membuka daftar Harga menyusul.
5. Pengepul mengisi harga per kualitas untuk satu atau banyak nota.
6. Total dihitung, nota terkunci penuh, dan kabar bisa dibagikan ulang.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Uang muka melebihi total | Tampilkan lebih bayar, lalu pilih titipan atau utang seperti UC-11. |
| Harga salah setelah diisi | Gunakan koreksi nota (UC-13). |
| Hanya satu kualitas yang belum punya harga | Seluruh nota tetap menunggu harga. |

## Aturan

- Kg, potongan, dan foto tidak bisa berubah pada status `harga_menyusul`.
- `nilai_panen` baru ditulis saat harga lengkap.
- Uang muka memakai jenis `uang_muka`, bukan utang.
- Nota menunggu harga tidak dihitung sebagai Rp0 di rekap, tetapi disebut jumlahnya.

## Data dan layar

- **Tabel:** `nota`, `timbangan`, `buku_kas`
- **Layar:** Daftar Harga menyusul; Isi harga sekaligus

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | nota 95 kg menunggu harga dengan uang muka Rp500.000 | harga Rp14.000 diisi | total Rp1.330.000 dan sisa Rp830.000 |
| K2 | uang muka Rp1.500.000 | harga yang sama diisi | lebih bayar Rp170.000 |

## Tasklist

- [x] **UC-12-T1** Buat aksi kunci tanpa harga dan isi harga.
    - Tempat: `lib/fitur/nota/domain/`
    - Selesai bila: uji kedua perpindahan status.
- [x] **UC-12-T2** Buat layar daftar dan isi harga banyak nota.
    - Tempat: `lib/fitur/nota/ui/`
    - Selesai bila: uji 3 nota dengan 2 kualitas.
- [x] **UC-12-T3** Sesuaikan trigger server supaya hanya harga, nilai, dan status yang boleh berubah.
    - Tempat: `supabase/migrations/`
    - Selesai bila: uji SQL: kg tetap ditolak.
- [x] **UC-12-T4** Tampilkan "menunggu harga" di nota, halaman web, dan rekap.
    - Tempat: `lib/fitur/nota/ui/`, `web_nota/`
    - Selesai bila: tidak ada layar yang menulis Rp0.
- [x] **UC-12-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Selesai diimplementasikan di `lib/features/receipts/`, `supabase/migrations/20261229000006_uc12_price_pending_triggers.sql`, `web_nota/nota.html`, dan rekap (`flutter analyze` & `flutter test` bersih).
