# UC-26: Petugas timbang dan tera

**Tahap:** 2  
**Pelaku:** Pengepul, petugas  
**Prasyarat:** [UC-08](UC-08-catat-timbang.md), [UC-11](UC-11-bayar-nota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Orang lain bisa menimbang tanpa bisa mengubah harga atau melihat laba.

## Keadaan awal

- Bisnis sudah berjalan.

## Alur utama

1. Pengepul mengundang petugas lewat WA.
2. Petugas masuk dan hanya melihat menu Timbang, Nota, dan Anggota.
3. Setiap nota menampilkan nama petugas.
4. Pengepul melihat laporan koreksi per petugas.
5. Pengepul mengisi tanggal tera timbangan dan mendapat pengingat sebelum habis.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Petugas berhenti | Akses ditutup saat HP tersambung. HP wajib tersambung minimal sekali dalam 7 hari. |
| Satu HP dipakai bergantian | PIN per pengguna. |

## Aturan

- Batas dijaga di server, bukan hanya dengan menyembunyikan menu.
- Petugas mengubah potongan hanya bila diizinkan pada UC-07.
- Masa berlaku tera diisi pengepul. Jangan mengarang lamanya.

## Data dan layar

- **Tabel:** `peran_pengguna`, `perangkat`, `bisnis`
- **Layar:** Petugas; PIN; Tera timbangan

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | petugas | menulis tabel `harga` lewat API | ditolak |
| K2 | HP petugas 8 hari tanpa tersambung | membuka Timbang | diminta tersambung dulu |

## Tasklist

- [x] **UC-26-T1** Tulis aturan akses petugas.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: uji baca dan tulis setiap tabel.
- [x] **UC-26-T2** Buat undangan dan daftar petugas.
    - Tempat: `lib/fitur/petugas/`
    - Selesai bila: petugas yang dihentikan kehilangan akses.
- [x] **UC-26-T3** Buat PIN dan batas 7 hari.
    - Tempat: `lib/fitur/petugas/`
    - Selesai bila: uji hari ke-7 dan ke-8.
- [x] **UC-26-T4** Buat laporan koreksi dan pengingat tera.
    - Tempat: `lib/fitur/petugas/ui/`
    - Selesai bila: uji hitungan per petugas.
- [x] **UC-26-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Implementasi aplikasi berada di `lib/features/staff/` (mengikuti struktur `lib/features/` proyek).
- Aturan akses petugas (`petugas`) ditegakkan di `supabase/migrations/20261229000017_uc26_staff_rls.sql` (`harga` dan `aturan_potongan` strictly SELECT-only; ubah potongan hanya jika `bisnis.boleh_ubah_potongan = 1`; batas 7 hari dicek lewat `perangkat_petugas_masih_segar()`) dan `powersync/sync-rules.yaml` (`business_staff`).
- PIN per pengguna pada HP bergantian disimpan lokal di perangkat sebagai hash SHA-256 + salt (tidak pernah disinkronkan ke server).
- Tanggal tera dan masa berlaku tera disimpan di `riwayat_perubahan` (`tabel = 'bisnis'`, `kolom = 'tera_timbangan'`); masa berlaku selalu diisi oleh pengepul.
