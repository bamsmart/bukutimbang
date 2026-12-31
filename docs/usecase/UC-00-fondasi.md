# UC-00: Fondasi proyek

**Tahap:** 1  
**Prasyarat:** tidak ada

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Bagian ini bukan fitur, tetapi harus selesai sebelum use case lain.

## Tujuan

Proyek punya kerangka, database di HP, fungsi uang, dan alat uji yang dipakai semua use case. Aplikasi bisa dikembangkan tanpa server.

## Aturan

- T1 sampai T10 dan T12 bisa dikerjakan tanpa akun Supabase atau PowerSync.
- T11 memakai Supabase lokal, yang membutuhkan Docker. Bila belum ada, kerjakan T12 dulu dan kembali ke sini sebelum menghubungkan server.
- Proyek Supabase dan PowerSync di internet dibuat oleh Bams. Jangan memilih paket berbayar.
- Semua layar harus tetap bisa dipakai saat huruf HP dibesarkan 2 kali: isi boleh digulir, tetapi angka dan tombol utama tidak boleh terpotong.

## Tasklist

- [x] **UC-00-T1** Siapkan Git di folder proyek dan simpan keadaan awal.
    - Tempat: `.git/`
    - Selesai bila: `git status` bersih; tidak ada kunci rahasia di dalamnya.
- [x] **UC-00-T2** Pasang paket: `powersync`, `supabase_flutter`, `flutter_riverpod`, `go_router`, `uuid`, `path_provider`, `path`.
    - Tempat: `pubspec.yaml`
    - Selesai bila: `flutter pub get` berhasil; versi dipilih oleh `flutter pub add`.
- [x] **UC-00-T3** Ganti contoh penghitung dengan kerangka aplikasi, tema, dan rute kosong.
    - Tempat: `lib/main.dart`, `lib/app/`, `test/`
    - Selesai bila: aplikasi terbuka; uji penghitung lama diganti; warna terbaca di layar terang; layar contoh tetap utuh saat huruf HP dibesarkan 1,3 dan 2 kali.
- [x] **UC-00-T4** Jadikan bahasa Indonesia sebagai bahasa utama.
    - Tempat: `l10n.yaml`, `lib/l10n/app_id.arb`
    - Selesai bila: `template-arb-file` menunjuk `app_id.arb`; tanggal dan rupiah tampil gaya Indonesia.
- [x] **UC-00-T5** Tulis skema PowerSync untuk semua tabel tahap 1.
    - Tempat: `lib/inti/db/skema.dart`
    - Selesai bila: uji membandingkan nama tabel dan kolom dengan `docs/skema-data.md`.
- [x] **UC-00-T6** Buka database di HP dan sediakan lewat Riverpod, tanpa menyambung ke server.
    - Tempat: `lib/inti/db/`
    - Selesai bila: tulis dan baca satu baris berhasil dalam mode pesawat.
- [x] **UC-00-T7** Buat fungsi uang dan pembulatan `bulat(a, b)`, format rupiah, dan format kg.
    - Tempat: `lib/inti/uang/`, `lib/inti/berat/`
    - Selesai bila: uji 0, setengah, dan angka besar; tidak ada `double`.
- [x] **UC-00-T8** Buat `BukuKas`: tulis baris dan isi kolom efek dari `jenis`.
    - Tempat: `lib/inti/uang/buku_kas.dart`
    - Selesai bila: ada uji untuk setiap baris pada tabel jenis di skema data, termasuk pembalik.
- [x] **UC-00-T9** Buat pembaca `docs/contoh-hitungan.json` untuk uji.
    - Tempat: `test/bantuan/contoh_hitungan.dart`
    - Selesai bila: setiap kelompok bisa dipanggil menurut kuncinya, misalnya `R4_bagi_hasil`.
- [x] **UC-00-T10** Buat sumber waktu, `id`, dan `kode_hp` yang bisa diganti saat uji.
    - Tempat: `lib/inti/waktu/`, `lib/inti/identitas/`
    - Selesai bila: uji memakai waktu tetap.
- [x] **UC-00-T11** Siapkan migrasi Supabase awal: semua tabel tahap 1, `diterima_server_pada`, dan aturan baris menolak semuanya.
    - Tempat: `supabase/migrations/`
    - Selesai bila: migrasi berjalan di Supabase lokal; tanpa aturan khusus, semua akses ditolak.
- [x] **UC-00-T12** Tulis cara mengisi alamat server lewat `--dart-define`.
    - Tempat: `README.md`
    - Selesai bila: pada build debug tanpa alamat server, aplikasi memakai akun contoh di HP; pada build rilis, alamat kosong ditolak.
- [ ] **UC-00-T13** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Kesepakatan penamaan kode: seluruh folder (`lib/core/`, `lib/features/`, `test/core/`, `test/features/`), nama file, class, fungsi, variabel, dan key ARB memakai bahasa Inggris universal. Nama tabel dan kolom SQL tetap bahasa Indonesia persis mengikuti `docs/skema-data.md`, dan teks tampilan tetap bahasa Indonesia di `lib/l10n/app_id.arb`.
- Warna, ukuran, dan sudut komponen di `lib/app/theme.dart` mengikuti `docs/desain/README.md` (versi 2).
- `sqlite_async` dipromosikan dari transitive dependency menjadi direct dependency di `pubspec.yaml` karena `PowerSyncDatabase.writeTransaction` memakai `SqliteWriteContext` dari `sqlite_async` (re-export di `powersync/sqlite_async.dart` sudah deprecated).
- **UC-00-T11**: file migrasi `supabase/migrations/20261228000000_initial_schema.sql` dan uji statisnya (`test/supabase/initial_migration_test.dart`) sudah selesai, tetapi belum dijalankan di Supabase lokal karena Docker dan Supabase CLI belum terpasang di mesin ini. Sesuai aturan UC-00, T11 dan T13 akan dicentang penuh setelah migrasi diuji di Supabase lokal; seluruh prasyarat aplikasi untuk `UC-01` sudah terpenuhi.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`. Migrasi belum dicoba di proyek Supabase sungguhan dari cabang ini.
