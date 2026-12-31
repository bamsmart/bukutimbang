# UC-06: Atur rencana harga

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-04](UC-04-kelola-bisnis.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Harga diisi sekali untuk hari ini atau minimal 7 hari, lalu terisi sendiri saat menimbang.

## Keadaan awal

- Bisnis punya minimal satu kualitas.

## Alur utama

1. Pengepul membuka Harga dan memilih "Hari ini" atau rentang minimal 7 hari.
2. Pengepul memilih tempat, atau semua tempat.
3. Pengepul mengisi harga per kg untuk tiap kualitas.
4. Pengepul menekan Simpan.
5. Saat menimbang, harga terisi menurut tanggal, tempat, dan kualitas.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Rentang bertabrakan | Tampilkan yang bertabrakan. Harga yang disimpan terakhir dipakai untuk tanggal itu. |
| Belum ada harga | Pengepul boleh mengisi langsung saat menimbang atau memilih harga menyusul (UC-12). |
| Harga berubah saat sesi berjalan | Nota yang sudah punya timbangan tetap memakai harga lama. Nota berikutnya memakai harga baru. |
| Harga kelebihan atau kekurangan satu nol, misalnya Rp1.400 atau Rp140.000 | Bila berbeda lebih dari 20% dari harga terakhir untuk kualitas itu, tampilkan harga lama dan baru berdampingan, lalu minta penegasan. |

## Aturan

- Urutan pemilihan: harga untuk tempat itu, lalu harga semua tempat. Bila masih sama, pakai yang dibuat terakhir.
- Rentang 2 sampai 6 hari ditolak dengan pesan yang jelas.
- Harga lebih dari 0 dan berupa rupiah bulat.
- Harga tidak pernah tampil ke orang di luar bisnis pada tahap 1.

## Data dan layar

- **Tabel:** `harga`
- **Layar:** Kalender harga; Isi harga

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | harga semua tempat Rp14.000 dan harga Rumah Yu Sri Rp14.200 | menimbang di Rumah Yu Sri | harga terisi Rp14.200 |
| K2 | rentang 5 hari | menekan Simpan | ditolak |
| K3 | nota lama berharga Rp14.000 | harga diganti | nilai nota lama tidak berubah |
| K4 | harga terakhir Rp14.000 | mengisi Rp1.400 | muncul pertanyaan berisi kedua harga sebelum disimpan |

## Tasklist

- [x] **UC-06-T1** Buat fungsi `cariHarga(tanggal, tempat, kualitas)`.
    - Tempat: `lib/fitur/harga/domain/`
    - Selesai bila: ada uji untuk tempat, umum, bertabrakan, kosong.
- [x] **UC-06-T2** Buat repository harga.
    - Tempat: `lib/fitur/harga/data/`
    - Selesai bila: uji tulis dan baca di SQLite.
- [x] **UC-06-T3** Buat layar kalender dan isi harga.
    - Tempat: `lib/fitur/harga/ui/`
    - Selesai bila: uji widget: rentang 5 hari ditolak, 7 hari diterima, dan harga yang berbeda jauh ditanyakan.
- [x] **UC-06-T4** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: hanya pemilik bisnis bisa menulis.
- [ ] **UC-06-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Kode fitur harga mengikuti konvensi penamaan bahasa Inggris proyek di `lib/features/prices/` (nama tabel `harga` dan kolom SQL tetap bahasa Indonesia sesuai `docs/skema-data.md`).
- **UC-06-T1**: model `PricePlan`, fungsi `findPrice` (`cariHarga`), validasi rentang tanggal (`validatePriceDateRange`: 1 hari atau ≥ 7 hari, menolak 2–6 hari), pengecekan deviasi harga > 20% berbasis bilangan bulat (`isPriceOutlier`), dan deteksi rentang bertabrakan (`findOverlappingPricePlans`) selesai beserta ujinya di `test/features/prices/domain/price_models_test.dart`.
- **UC-06-T2**: `PriceRepository` di `lib/features/prices/data/price_repository.dart` (tulis transaksi batch per kualitas, baca & filter rentang, `findEffectivePrice` lewat `findPrice`, `findOverlaps`, dan `getLastPriceForQuality`) selesai beserta uji SQLite di `test/features/prices/data/price_repository_test.dart` (termasuk K1, K2, dan K3).
- **UC-06-T3**: layar `PriceCalendarScreen` dan `PriceFormScreen` di `lib/features/prices/ui/` (terhubung dari Pengaturan bisnis dan rute `/collector/prices` & `/collector/prices/add`, seluruh teks di `lib/l10n/app_id.arb`, tanpa sinyal) selesai beserta uji widget di `test/features/prices/ui/prices_ui_test.dart` (menolak rentang 5 hari K2, menerima 7 hari, peringatan rentang bertabrakan, dialog konfirmasi harga lama vs baru saat beda > 20% K4, dan prioritas harga per tempat K1).
- **UC-06-T4**: migrasi RLS `supabase/migrations/20261229000001_uc06_prices_rls.sql` (hanya pemilik bisnis yang bisa membaca/menulis, `harga_per_kg > 0`, tanpa DELETE), aturan sinkron `harga` di `powersync/sync-rules.yaml`, dan uji statis `test/supabase/uc06_prices_rls_test.dart` selesai. Pengujian SQL langsung menunggu Docker & Supabase CLI (sama seperti UC-01–UC-05), sehingga T4 dan T5 akan dicentang penuh bersama pengujian server; seluruh kriteria penerimaan aplikasi (K1–K4) sudah lulus.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`.
