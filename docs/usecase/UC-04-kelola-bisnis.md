# UC-04: Buat dan ubah bisnis

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-01](UC-01-masuk-dan-pilih-peran.md), [UC-02](UC-02-kerja-tanpa-sinyal.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengepul membuat bisnis dan tempat timbang, dan bisa mengubahnya kapan saja.

## Keadaan awal

- Pengguna memilih "Saya pengepul".

## Alur utama

1. Pengepul mengisi nama bisnis, misalnya "Timbangan Karet".
2. Pengepul memilih komoditas.
3. Pengepul mengisi tempat timbang pertama, misalnya "Rumah Yu Sri".
4. Pengepul menambah minimal satu kualitas. Bawaannya "Umum".
5. Bisnis tersimpan dan beranda pengepul tampil.
6. Nama, tempat, dan kualitas bisa diubah lewat Pengaturan.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Nama kosong | Tombol simpan mati dan pesan tampil di kolomnya. |
| Tempat atau kualitas sudah dipakai di nota | Tidak bisa dihapus, hanya dinonaktifkan. |
| Komoditas ingin diganti setelah ada nota | Ditolak; sarankan membuat bisnis baru. |

## Aturan

- Tahap 1 memakai rumus karet. Pilihan sawit tampil dengan keterangan "menyusul" dan tidak bisa dipilih.
- Bisnis, tempat, kualitas "Umum", dan peran pemilik dibuat dalam satu transaksi.
- Beranda menampilkan total kg dan rupiah hari ini, jumlah belum dibayar, penanda sinkron, dan tombol besar Timbang.

## Data dan layar

- **Tabel:** `bisnis`, `tempat`, `kualitas`, `peran_pengguna`, `riwayat_perubahan`
- **Layar:** Buat bisnis; Beranda pengepul; Pengaturan bisnis

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | mode pesawat | pengepul membuat bisnis | bisnis langsung bisa dipakai |
| K2 | tempat sudah dipakai di nota | pengepul menekan hapus | hanya pilihan nonaktifkan yang tersedia |
| K3 | nama bisnis diganti | nota lama dibuka | nota tetap ada dan perubahan tercatat di riwayat |

## Tasklist

- [x] **UC-04-T1** Buat model, validasi, dan repository bisnis, tempat, kualitas.
    - Tempat: `lib/fitur/bisnis/{domain,data}/`
    - Selesai bila: uji transaksi: semua tersimpan atau tidak sama sekali.
- [x] **UC-04-T2** Buat layar Buat bisnis.
    - Tempat: `lib/fitur/bisnis/ui/`
    - Selesai bila: uji widget: validasi nama dan alur sampai beranda.
- [x] **UC-04-T3** Buat kerangka Beranda pengepul.
    - Tempat: `lib/fitur/beranda_pengepul/`
    - Selesai bila: angka hari ini dihitung dari SQLite.
- [x] **UC-04-T4** Buat Pengaturan bisnis dengan riwayat perubahan.
    - Tempat: `lib/fitur/bisnis/ui/`
    - Selesai bila: ada uji untuk ubah nama menulis `riwayat_perubahan`.
- [x] **UC-04-T5** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: pengepul A tidak bisa membaca bisnis B.
- [ ] **UC-04-T6** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Seluruh kode memakai penamaan bahasa Inggris universal di `lib/features/business/` dan `lib/features/collector_home/`. Kerangka `CollectorHomeScreen` mengikuti acuan `docs/desain/gambar/02-pengepul-BerandaPengepul.png`.
- **UC-04-T5**: file migrasi RLS `supabase/migrations/20261228000002_uc04_business_rls.sql`, aturan sinkron di `powersync/sync-rules.yaml`, dan uji statis `test/supabase/uc04_business_rls_test.dart` sudah selesai. Pengujian SQL langsung menunggu Docker & Supabase CLI, sehingga T5 dan T6 akan dicentang penuh bersama tugas server lainnya.
- Seluruh kriteria penerimaan aplikasi (K1–K3) sudah diuji dan lulus; prasyarat aplikasi untuk `UC-05`, `UC-06`, dan `UC-07` sudah terpenuhi.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`.
