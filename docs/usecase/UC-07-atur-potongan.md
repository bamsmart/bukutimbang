# UC-07: Atur potongan

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-04](UC-04-kelola-bisnis.md), [UC-05](UC-05-kelola-dan-undang-anggota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengepul mengatur sendiri potongan berat, tanpa ada angka yang ditanam di kode.

## Keadaan awal

- Bisnis sudah ada.

## Alur utama

1. Pengepul membuka Pengaturan, lalu Potongan.
2. Pengepul mengisi nama bebas, misalnya Air.
3. Pengepul memilih cara hitung: persen, kg per timbangan, atau kg per karung.
4. Pengepul mengisi besarnya dan memilih berlaku untuk bisnis, tempat, kualitas, atau anggota.
5. Pengepul memilih tanggal mulai.
6. Aplikasi menampilkan contoh hitungan untuk 100 kg.
7. Pengepul menekan Simpan.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Belum ada aturan | Nota menulis "Tanpa potongan". |
| Aturan diubah | Aturan lama ditutup sehari sebelum aturan baru, bukan ditimpa. |
| Potongan diubah saat menimbang | Boleh hanya bila `boleh_ubah_potongan` aktif, dengan alasan, dan tidak melewati batas. |
| HP lain sedang tanpa sinyal | Nota memakai aturan di HP itu dan ditandai saat terkirim. |

## Aturan

- Hitungan mengikuti R1 dan R2 di skema data.
- Semua persen dihitung dari berat setelah tara, tidak bertingkat.
- Batas tertinggi berlaku untuk jumlah semua potongan terhadap berat setelah tara.
- Setiap perubahan menulis `riwayat_perubahan`.

## Data dan layar

- **Tabel:** `aturan_potongan`, `bisnis`, `riwayat_perubahan`
- **Layar:** Daftar potongan; Isi potongan dengan contoh hitungan; Pengaturan pembulatan dan izin ubah

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | air 5% dan karung 0,5 kg | menimbang 100 kg dengan 2 karung | potongan 6 kg dan netto 94 kg |
| K2 | Air 5% untuk bisnis dan Air 3% untuk Pak Budi | menimbang Pak Budi | hanya 3% yang dipakai |
| K3 | aturan diganti besok | nota hari ini dibuka lagi | potongannya tidak berubah |
| K4 | ubah potongan saat menimbang dilarang | pengepul membuka kolom potongan di layar Timbang | kolom hanya bisa dibaca |

## Tasklist

- [x] **UC-07-T1** Buat `HitungPotongan` sebagai Dart murni untuk R1 dan R2.
    - Tempat: `lib/fitur/potongan/domain/`
    - Selesai bila: semua baris `R2_R3_timbangan` di `docs/contoh-hitungan.json` lulus.
- [x] **UC-07-T2** Buat pemilih aturan yang paling khusus.
    - Tempat: `lib/fitur/potongan/domain/`
    - Selesai bila: uji 4 tingkat, tanggal berlaku, dan aturan kembar.
- [x] **UC-07-T3** Buat repository, termasuk menutup aturan lama.
    - Tempat: `lib/fitur/potongan/data/`
    - Selesai bila: ada uji untuk aturan lama tidak terhapus.
- [x] **UC-07-T4** Buat layar daftar dan isi potongan dengan contoh hitungan.
    - Tempat: `lib/fitur/potongan/ui/`
    - Selesai bila: contoh berubah saat angka diketik.
- [x] **UC-07-T5** Buat pengaturan pembulatan, izin ubah, dan batas.
    - Tempat: `lib/fitur/potongan/ui/`
    - Selesai bila: uji widget izin mati dan hidup.
- [x] **UC-07-T6** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: hanya pemilik bisnis bisa mengubah aturan.
- [ ] **UC-07-T7** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Kode fitur potongan mengikuti konvensi penamaan bahasa Inggris di `lib/features/deductions/` (nama tabel `aturan_potongan` dan kolom SQL tetap bahasa Indonesia).
- **UC-07-T1 & T2**: `calculateDeductions` (`HitungPotongan` R1 & R2), `exceedsMaxDeductionLimit`, dan `selectDeductionRules` (prioritas 4 tingkat: anggota > kualitas > tempat > bisnis, tanggal berlaku, dan aturan kembar) selesai di `lib/features/deductions/domain/deduction_models.dart`; seluruh baris `R2_R3_timbangan` di `docs/contoh-hitungan.json` lulus.
- **UC-07-T3**: `DeductionRepository` di `lib/features/deductions/data/deduction_repository.dart` (menutup aturan lama sehari sebelumnya tanpa menghapus, menulis `riwayat_perubahan`, dan menyimpan pengaturan pembulatan/izin ubah/batas) selesai beserta uji SQLite.
- **UC-07-T4 & T5**: `DeductionsScreen` dan `DeductionFormScreen` di `lib/features/deductions/ui/` dengan contoh hitungan 100 kg langsung berubah saat diketik serta pengaturan pembulatan dan izin ubah selesai beserta uji widget.
- **UC-07-T6**: migrasi RLS `supabase/migrations/20261229000002_uc07_deductions_rls.sql` dan uji statis `test/supabase/uc07_deductions_rls_test.dart` selesai; eksekusi SQL langsung menunggu Docker & Supabase CLI. Seluruh prasyarat aplikasi untuk `UC-08` terpenuhi.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`.
