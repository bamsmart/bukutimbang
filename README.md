# BukuTimbang

Aplikasi Flutter (Android-first) untuk pencatatan timbangan karet dan sawit yang jalan tanpa sinyal, mencakup **Mode Pengepul** dan **Mode Kebun** (*Pemilik Lahan* & *Penggarap*).

## Dokumen acuan

- Panduan kerja & aturan proyek: [AGENTS.md](AGENTS.md)
- Daftar use case & urutan kerja: [docs/usecase/README.md](docs/usecase/README.md)
- Skema data & rumus (acuan tunggal): [docs/skema-data.md](docs/skema-data.md)
- Contoh hitungan untuk uji: [docs/contoh-hitungan.json](docs/contoh-hitungan.json)
- Desain layar versi 2: [docs/desain/README.md](docs/desain/README.md) (buka `docs/desain/index.html` di browser)
- Checklist konfigurasi layanan, keamanan secret, UAT sampai Go-Live: [daftar-konfigurasi.md](daftar-konfigurasi.md)

## Susunan folder dan konvensi penamaan

```text
lib/
  main.dart
  app/            tema (v2), rute GoRouter, pembungkus aplikasi
  core/           config, db (PowerSync), identity, money, photo, sync, time, weight
  features/<name>/
    domain/       aturan dan model (Dart murni)
    data/         repository & akses SQLite lokal
    ui/           layar dan widget
  l10n/           app_id.arb (bahasa Indonesia sebagai bahasa utama)
test/             susunan sejajar dengan lib/ (+ helpers/, powersync/, supabase/)
supabase/
  migrations/     skema Postgres tahap 1 dan kebijakan RLS
  functions/      Edge Functions
powersync/
  sync-rules.yaml aturan sinkron per peran (pengepul, pemilik lahan, penggarap)
```

**Konvensi penamaan:**
- Seluruh folder, nama file, class, fungsi, variabel, dan key ARB memakai **bahasa Inggris universal** (`lib/core/`, `lib/features/`, `test/core/`, `test/features/`).
- Nama tabel & kolom SQL tetap **bahasa Indonesia** persis mengikuti `docs/skema-data.md`.
- Teks tampilan pengguna tetap **bahasa Indonesia** di `lib/l10n/app_id.arb` (tidak ada string UI hardcoded di widget).

## Menjalankan aplikasi secara lokal (tanpa server)

Pada build `debug`, aplikasi bisa langsung dijalankan tanpa alamat server. Aplikasi akan memakai database SQLite lokal (PowerSync) dan akun contoh di HP.

```bash
flutter gen-l10n
flutter run
```

## Mengisi alamat server lewat `--dart-define`

Untuk menyambungkan aplikasi ke Supabase dan PowerSync, salin [env.example](env.example) menjadi `.env.uat` (otomatis di-gitignore), isi nilainya, lalu jalankan dengan `--dart-define-from-file`:

```bash
cp env.example .env.uat
flutter run --dart-define-from-file=.env.uat
```

Variabel utama yang dikirimkan:

- `SUPABASE_URL`: URL proyek Supabase
- `SUPABASE_ANON_KEY`: publishable/anon key Supabase (bukan `service_role`)
- `POWERSYNC_URL`: URL instance PowerSync
- `WEB_NOTA_URL`: URL dasar halaman nota web (opsional, default `https://nota.bukutimbang.id`)
- `PLOT_QR_PUBLIC_KEY_HEX`: kunci publik Ed25519 untuk verifikasi QR lahan offline

Contoh menjalankan build debug dengan flag langsung:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://PROYEK-ANDA.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=KEY-ANON-ANDA \
  --dart-define=POWERSYNC_URL=https://INSTANCE-ANDA.powersync.journeyapps.com
```

Contoh build rilis Android (App Bundle):

```bash
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://PROYEK-ANDA.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=KEY-ANON-ANDA \
  --dart-define=POWERSYNC_URL=https://INSTANCE-ANDA.powersync.journeyapps.com
```

> **Penting:** Pada build `--release`, alamat server yang kosong akan ditolak saat aplikasi dijalankan. Jangan pernah menyimpan kunci rahasia atau `service_role` di dalam kode atau Git.

## Pengujian dan analisis

```bash
flutter gen-l10n
flutter analyze
flutter test
```

## Progres saat ini

- **UC-00 (Fondasi proyek):** seluruh tugas aplikasi (`T1–T10`, `T12`) selesai; file migrasi awal `supabase/migrations/20261228000000_initial_schema.sql` siap diuji di Supabase lokal saat Docker/Supabase CLI tersedia.
- **UC-01 (Masuk dan pilih peran):** seluruh tugas aplikasi (`T1–T4`, `T6–T7`) dan file migrasi RLS `supabase/migrations/20261228000001_uc01_account_device_rls.sql` selesai; uji SQL langsung menunggu Supabase lokal.
- **UC-02 (Kerja tanpa sinyal dan kirim data):** seluruh tugas aplikasi (`T1–T4`, `T6–T7`) dan `powersync/sync-rules.yaml` selesai; uji sinkron 3 akun menunggu server PowerSync aktif.
