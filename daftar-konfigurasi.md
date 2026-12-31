# BukuTimbang: Daftar Konfigurasi Infrastruktur & Layanan

Dokumen terpisah ini berisi checklist konfigurasi seluruh layanan eksternal dan build produksi untuk **BukuTimbang** (`com.yubana.bukutimbang`), disusun berdasarkan kode aktual di `lib/`, `supabase/`, `powersync/`, `web_nota/`, dan `android/`.

---

## 1. Aturan Keamanan & Persetujuan (Wajib Dibaca Dulu)

- [ ] **Dilarang keras menyimpan rahasia di kode atau Git.** Nilai sensitif berikut tidak boleh masuk ke `lib/`, `--dart-define`, atau repositori:
  - `SUPABASE_SERVICE_ROLE_KEY`
  - `CRON_SECRET`
  - `QR_SIGNING_PRIVATE_KEY_HEX`
  - Kredensial server FCM (`FCM_SERVER_KEY` atau private key Service Account Firebase)
  - Password database PostgreSQL
  - Keystore rilis (`.jks` / `.keystore`) dan `android/key.properties`
- [ ] Pastikan seluruh file lokal sensitif tercakup di `.gitignore` / `android/.gitignore` agar tidak pernah ter-commit ke GitHub:
  - **Environment & token:** `.env`, `.env.*`, `*.env`, `.dev.vars`, `.dev.vars.*`, `.secrets`, `.secrets.*`, `*secrets.json`, `*secrets.yaml`, `*secrets.yml`, `*.token`, `*.tokens`, `.token`, `.tokens`, `*tokens.json`
  - **Flutter `--dart-define-from-file`:** `dart_defines.json`, `dart_defines.*.json`, `dart-defines.json`, `dart-defines.*.json`, `env.json`, `env.*.json`, `config.uat.json`, `config.staging.json`, `config.prod.json`
  - **Kunci & keystore rilis:** `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*.jks`, `*.keystore`, `key.properties`, `*.keystore.properties`
  - **Firebase, Google Cloud OAuth & Play Service Account:** `google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`, `.firebaserc`, `firebase-debug.log`, `firebase-debug.*.log`, `*firebase-adminsdk*.json`, `*service-account*.json`, `*service_account*.json`, `client_secret*.json`
  - **Supabase, PowerSync & `web_nota/` lokal:** `supabase/.temp/`, `supabase/.branches/`, `powersync/cli.yaml`, `powersync/*.local.yaml`, `web_nota/config.js`, `web_nota/config.*.js`, `web_nota/env.js`
  - **Konfigurasi IDE yang bisa memuat `--dart-define`:** `.vscode/launch.json`, `.vscode/settings.json`
- [ ] Aktifkan **GitHub Secret Scanning** dan **Push Protection** di pengaturan keamanan repositori GitHub.
- [ ] Jalankan **Audit Wajib Sebelum `git push` ke GitHub**:

```bash
# 1. Pastikan tidak ada file ter-track yang seharusnya di-ignore
git ls-files -i -c --exclude-standard

# 2. Periksa file yang akan di-commit & pastikan file rahasia masuk daftar Ignored
git status --ignored

# 3. Pindai pola key/token/private key pada seluruh file ter-track (selain test/)
git grep -nE "AIza[0-9A-Za-z_-]{35}|sb_secret_[0-9A-Za-z_-]+|sbp_[0-9A-Za-z]+|-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----|eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9\.[0-9A-Za-z_-]{20,}" -- ':!test/*'
```

- [ ] **Persetujuan biaya & rilis:** mulai dari tier gratis untuk uji coba. Sesuai `AGENTS.md`, **jangan mengaktifkan layanan berbayar, menghapus data, atau menerbitkan aplikasi tanpa persetujuan Bams.**

---

## 2. Supabase — Database (PostgreSQL), Migrasi, Extensions & Realtime

- [ ] Buat proyek Supabase baru (disarankan region `ap-southeast-1` / Singapura).
- [ ] Catat kredensial proyek (simpan di pengelola kata sandi, bukan di Git):
  - `SUPABASE_URL` (`https://<PROJECT_REF>.supabase.co`)
  - `SUPABASE_ANON_KEY` (publishable / anon key)
  - `SUPABASE_SERVICE_ROLE_KEY` *(rahasia — hanya untuk server / Edge Functions)*
  - `JWT Secret` (atau JWKS URL proyek untuk PowerSync)
  - `Database Password`
- [ ] Uji migrasi secara lokal menggunakan Docker + Supabase CLI (`supabase start`) untuk menuntaskan `UC-00-T11`.
- [ ] Jalankan seluruh **27 file migrasi** di `supabase/migrations/` secara berurutan (`supabase db push`):
  - `20261228000000_initial_schema.sql` s.d. `20261230000023_device_allowlist_hardening.sql`
  - **Otomatis lewat GitHub Actions:** gunakan workflow `.github/workflows/supabase-migrate.yml` (berjalan otomatis saat `supabase/migrations/**` berubah di `main`, dry-run pada PR, atau dijalankan manual lewat `workflow_dispatch`) dengan mengisi GitHub Actions Secrets berikut:
    - `SUPABASE_ACCESS_TOKEN` (Personal Access Token dari Supabase Account → Access Tokens)
    - `SUPABASE_DB_PASSWORD` (Database Password proyek Supabase)
    - `SUPABASE_PROJECT_REF` (Project Reference ID di Settings → General; bisa ditaruh di Secrets atau Variables)
- [ ] Aktifkan PostgreSQL extensions berikut:
  - `pg_cron`
  - `pg_net`
- [ ] Atur parameter database / Vault yang dipakai jadwal `pg_cron` (`net.http_post`) pada `supabase/migrations/20261229000012_uc20_notifications_and_idle_cron.sql`:
  - `app.settings.supabase_url` = `https://<PROJECT_REF>.supabase.co`
  - `app.settings.service_role_key` = `<SUPABASE_SERVICE_ROLE_KEY>` *(atau sesuaikan header memakai `<CRON_SECRET>`)*
- [ ] Verifikasi publikasi **Supabase Realtime** (`supabase_realtime`) mencakup tabel berikut (dikonfigurasi pada `supabase/migrations/20261229000016_uc25_member_portal_rls.sql` untuk pantauan timbang langsung di `web_nota/anggota.html`):
  - `public.nota`
  - `public.timbangan`
  - `public.buku_kas`
- [ ] Siapkan role replikasi dan publikasi PostgreSQL **`powersync`** untuk koneksi Logical Replication PowerSync:
  - `CREATE PUBLICATION powersync FOR TABLE ...;` yang mencakup tabel-tabel tersinkron pada `powersync/sync-rules.yaml`.
- [ ] **Catatan pra-produksi (`ENH-04` di `tasklist-enhancement.md`):** file migrasi saat ini belum memiliki `FOREIGN KEY` (`REFERENCES`). Putuskan bersama Bams sebelum uji server:
  - **Pilihan A:** tambah migrasi baru untuk FK (`NOT VALID` lalu `VALIDATE`), atau
  - **Pilihan B:** ganti embedded join PostgREST di Edge Functions (`baca-nota`, `cek-berhenti`, `cek-harian`, `kabar-jadwal-kebun`, `tutup-poin-bulanan`) menjadi kueri terpisah.

---

## 3. Supabase — Authentication & Google Cloud OAuth 2.0

### Google Cloud Console
- [ ] Konfigurasi **OAuth Consent Screen** (tambahkan akun penguji selama status masih *Testing*).
- [ ] Buat **OAuth 2.0 Client ID** tipe **Web application**:
  - Authorized redirect URI: `https://<PROJECT_REF>.supabase.co/auth/v1/callback`
  - Catat `Client ID` dan `Client Secret`.
- [ ] Buat **OAuth 2.0 Client ID** tipe **Android**:
  - Package name: `com.yubana.bukutimbang`
  - Daftarkan fingerprint **SHA-1** dan **SHA-256** untuk keystore debug, upload key release, dan Google Play App Signing.

### Supabase Dashboard → Authentication
- [ ] Aktifkan provider **Google** menggunakan `Client ID` dan `Client Secret` dari OAuth Client tipe Web.
- [ ] Aktifkan **Allow manual linking** (*Manual Linking*) — dibutuhkan oleh fitur tautan akun Google cadangan yang memanggil `auth.linkIdentity(OAuthProvider.google)` di `lib/features/account/data/auth_client.dart`.
- [ ] Atur **Site URL** (mis. `https://nota.bukutimbang.id`).
- [ ] Isi daftar **Redirect URLs**:
  - Callback OAuth aplikasi Android (mis. `com.yubana.bukutimbang://login-callback/` — daftarkan juga `<intent-filter>` di `android/app/src/main/AndroidManifest.xml` dan parameter `redirectTo` bila dibutuhkan pada perangkat nyata).
  - Halaman web statis:
    - `https://nota.bukutimbang.id/undangan.html`
    - `https://nota.bukutimbang.id/anggota.html`
    - `https://nota.bukutimbang.id/pemilik.html`
    - *(atau wildcard `https://nota.bukutimbang.id/**`)*

---

## 4. Supabase — Storage (Foto Bukti)

- [ ] Buat bucket privat bernama **`foto-bukti`** (`Public = false`), sesuai pemanggilan `storage.from("foto-bukti").createSignedUrl(..., 3600)` di `halaman-pemilik` dan `pembenaran-nota-luar`.
- [ ] Pastikan struktur path sesuai keluaran `PhotoQueueService` (`lib/core/photo/photo_queue.dart`):
  - `<nama_tabel>/<uuid>.jpg`
  - Contoh: `timbangan/<uuid>.jpg`, `panen/<uuid>.jpg`, `biaya_kebun/<uuid>.jpg`, `foto_kesepakatan/<uuid>.jpg`, `nota_luar/<uuid>.jpg`.
- [ ] Atur **RLS policies** pada `storage.objects` untuk bucket `foto-bukti`:
  - Batasi unggah dan baca sesuai kepemilikan bisnis atau lahan/garapan aktif.
  - Batasi ukuran file (disarankan maksimal 2–5 MB) dan MIME type (`image/jpeg`).
  - Pastikan foto tetap dikompresi di HP agar kuota gratis 1 GB tidak cepat penuh.

---

## 5. Supabase — Edge Functions, Secrets, Cron & Database Webhooks

### Secrets (`supabase secrets set ...`)

| Nama Variabel | Wajib | Keterangan |
| --- | --- | --- |
| `SUPABASE_URL` | Otomatis | URL proyek Supabase (disediakan runtime) |
| `SUPABASE_ANON_KEY` | Otomatis | Anon/publishable key (disediakan runtime) |
| `SUPABASE_SERVICE_ROLE_KEY` | Otomatis | Service role key (disediakan runtime, **jangan dibagikan ke klien**) |
| `CRON_SECRET` | Ya | Token rahasia acak untuk autentikasi 7 fungsi internal/cron (`supabase/functions/_shared/service_auth.ts`) |
| `QR_SIGNING_PRIVATE_KEY_HEX` | Ya | Seed kunci privat Ed25519 32-byte (64 karakter hex) untuk `terbitkan-kode` (`UC-16-T1`). Wajib buat pasangan baru untuk produksi; kunci publiknya diisi ke `--dart-define=PLOT_QR_PUBLIC_KEY_HEX` |
| `FCM_SERVER_KEY` | Transisi | Dipakai `kirim-kabar` & `kabar-bayar-anggota` saat ini (lihat catatan migrasi FCM HTTP v1 di Bagian 7) |

### Deploy 15 Edge Functions (`supabase/functions/`)

**A. Fungsi publik / JWT pengguna (8 fungsi)**

- [ ] `baca-nota` — baca nota via token *(akses publik tanpa sesi Auth: pertimbangkan `--no-verify-jwt`, validasi token di kode fungsi)*
- [ ] `tanggapi-nota` — cocok/sanggah nota via token *(pertimbangkan `--no-verify-jwt`, validasi token di kode fungsi)*
- [ ] `pembenaran-nota-luar` — verifikasi nota luar via token *(pertimbangkan `--no-verify-jwt`, validasi token di kode fungsi)*
- [ ] `terima-undangan` — GET info undangan via token & POST penerimaan dengan sesi Google *(pertimbangkan `--no-verify-jwt` untuk GET)*
- [ ] `halaman-anggota` — portal anggota (JWT sesi Supabase)
- [ ] `halaman-pemilik` — portal pemilik lahan (JWT sesi Supabase)
- [ ] `terbitkan-kode` — menerbitkan QR lahan bertanda tangan Ed25519 (JWT sesi Supabase)
- [ ] `hapus-akun` — proses hapus akun & anonimisasi (JWT sesi Supabase)

**B. Fungsi internal / Cron / Database Webhook (7 fungsi)**  
Seluruh fungsi di bawah wajib menerima header `Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>` atau `Authorization: Bearer <CRON_SECRET>`:

- [ ] `kirim-kabar` — menulis `pemberitahuan` & mengirim push FCM (otomatis menyaring nominal rupiah dari teks layar kunci)
- [ ] `kabar-bayar-anggota` — pasang **Database Webhook** `AFTER INSERT` pada `public.buku_kas` untuk jenis `bayar_tunai`, `potong_utang`, `cicilan_tunai`, dan `bayar_pemilik` dengan header `Authorization: Bearer <CRON_SECRET>`
- [ ] `cek-harian` — **Cron harian** `0 1 * * *` (08.00 WIB; sudah didefinisikan di migrasi `20261229000012_uc20_notifications_and_idle_cron.sql`)
- [ ] `kabar-jadwal-kebun` — **Cron harian** (disarankan `5 1 * * *` / 08.05 WIB) untuk pengingat H-14 pemilik & H+7 penggarap
- [ ] `cek-kasbon` — **Cron harian** (disarankan `10 1 * * *` / 08.10 WIB) untuk pengingat hari ke-2 & kedaluwarsa hari ke-7
- [ ] `cek-berhenti` — **Cron harian** (disarankan `15 1 * * *` / 08.15 WIB) untuk pengajuan berhenti garapan
- [ ] `tutup-poin-bulanan` — **Cron bulanan** setiap tanggal 8 (disarankan `20 1 8 * *` / 08.20 WIB) untuk menutup `poin_bulanan` bulan sebelumnya

---

## 6. PowerSync (Sinkronisasi SQLite HP ↔ Supabase Postgres)

- [ ] Buat instance PowerSync (paket gratis untuk uji coba) dan catat **`POWERSYNC_URL`**.
- [ ] Hubungkan sumber database PowerSync ke Postgres Supabase memakai publikasi **`powersync`**.
- [ ] Konfigurasi autentikasi JWT klien di PowerSync menggunakan JWKS URL atau JWT Secret dari proyek Supabase.
- [ ] Unggah dan deploy **`powersync/sync-rules.yaml`** (9 bucket sinkronisasi):
  - `user_account`
  - `business_owner`
  - `business_member_invitations`
  - `business_staff_invitations`
  - `business_staff`
  - `plot_owner`
  - `plot_owner_invitations`
  - `plot_worker`
  - `plot_worker_active_schedules`
- [ ] Uji batas akses sinkron antar peran (pengepul, pemilik lahan, penggarap, petugas): pemilik lahan **tidak boleh** menerima `nota`, `timbangan`, atau `buku_kas` pengepul–anggota.
- [ ] **Catatan kode aplikasi (`ENH-01` di `tasklist-enhancement.md`):** buat `SupabaseSyncTransport` dan panggil `localDatabase.connect(...)` di `lib/main.dart` sebelum sinkronisasi nyata dapat berjalan.

---

## 7. Firebase (Cloud Messaging / FCM) & Notifikasi Lokal

- [ ] Buat proyek Firebase (paket gratis **Spark**).
- [ ] Daftarkan aplikasi Android dengan package name `com.yubana.bukutimbang`, beserta fingerprint **SHA-1** dan **SHA-256**.
- [ ] Unduh `google-services.json` ke `android/app/google-services.json` *(jangan di-commit ke Git)*.
- [ ] Integrasi aplikasi (`ENH-06` di `tasklist-enhancement.md` — **perlu persetujuan Bams sebelum menambah paket**):
  - Pasang `firebase_core`, `firebase_messaging`, dan `flutter_local_notifications` melalui `flutter pub add`.
  - Tambahkan plugin Gradle `com.google.gms.google-services` di `android/settings.gradle.kts` dan `android/app/build.gradle.kts`.
  - Tambahkan izin `android.permission.POST_NOTIFICATIONS` di `android/app/src/main/AndroidManifest.xml`.
  - Ganti `NoopPushMessagingAdapter` di `lib/core/notifications/notification_token_manager.dart` dengan adapter FCM nyata yang menulis `perangkat.token_kabar`.
  - Lengkapi implementasi nyata `LocalReminderScheduler` di `lib/core/notifications/local_reminder_scheduler.dart`.
- [ ] **Penting — migrasi FCM API di Edge Functions:** saat ini `kirim-kabar` dan `kabar-bayar-anggota` masih memanggil endpoint legacy `https://fcm.googleapis.com/fcm/send` dengan `FCM_SERVER_KEY`. Karena FCM Legacy API sudah dipensiunkan Google, perbarui kedua fungsi ke **FCM HTTP v1 API** menggunakan Firebase Service Account secrets:
  - `FIREBASE_PROJECT_ID`
  - `FIREBASE_CLIENT_EMAIL`
  - `FIREBASE_PRIVATE_KEY`

---

## 8. Hosting Web Statis (`web_nota/`) & Domain

- [ ] Deploy seluruh 5 halaman statis di `web_nota/` ke hosting HTTPS (mis. `https://nota.bukutimbang.id`):
  - `nota.html`
  - `undangan.html`
  - `anggota.html`
  - `pemilik.html`
  - `pembenaran.html`
- [ ] Pastikan domain/rute undangan kode lahan (`https://bukutimbang.id/undang` di `lib/features/plots/domain/plot_code.dart`) diarahkan dengan benar atau disesuaikan.
- [ ] Suntikkan variabel konfigurasi global (`window.*`) pada masing-masing halaman:

| Halaman | Variabel `window.*` | Nilai |
| --- | --- | --- |
| `anggota.html` | `window.BUKUTIMBANG_SUPABASE_URL` | `https://<PROJECT_REF>.supabase.co` |
| `anggota.html` | `window.BUKUTIMBANG_SUPABASE_ANON_KEY` | `<SUPABASE_ANON_KEY>` |
| `anggota.html` | `window.BUKUTIMBANG_API_BASE` | `https://<PROJECT_REF>.supabase.co` |
| `nota.html` | `window.BUKUTIMBANG_API_BASE` | `https://<PROJECT_REF>.supabase.co` |
| `undangan.html` | `window.BUKUTIMBANG_FUNCTIONS_URL` | `https://<PROJECT_REF>.supabase.co/functions/v1` |
| `undangan.html` | `window.BUKUTIMBANG_AUTH_URL` | `https://<PROJECT_REF>.supabase.co/auth/v1/authorize` |
| `pemilik.html` | `window.BUKUTIMBANG_OWNER_API` | `https://<PROJECT_REF>.supabase.co/functions/v1/halaman-pemilik` |
| `pemilik.html` | `window.BUKUTIMBANG_GOOGLE_AUTH_URL` | `https://<PROJECT_REF>.supabase.co/auth/v1/authorize?provider=google` |
| `pembenaran.html` | `window.BUKUTIMBANG_VERIFY_API` | `https://<PROJECT_REF>.supabase.co/functions/v1/pembenaran-nota-luar` |

- [ ] Pastikan header **CORS** di Edge Functions mengizinkan origin domain `web_nota` (mis. `https://nota.bukutimbang.id`).

---

## 9. Variabel Build Flutter (`--dart-define`) & Rilis Android

### Daftar `--dart-define`

| Variabel | Lokasi Baca | Wajib | Keterangan |
| --- | --- | --- | --- |
| `SUPABASE_URL` | `lib/core/config/server_config.dart` | Ya (release) | URL proyek Supabase |
| `SUPABASE_ANON_KEY` | `lib/core/config/server_config.dart` | Ya (release) | Anon/publishable key Supabase *(bukan `service_role`)* |
| `POWERSYNC_URL` | `lib/core/config/server_config.dart` | Ya (release) | URL instance PowerSync |
| `WEB_NOTA_URL` | `lib/features/members/domain/invitation.dart` | Opsional | Default `https://nota.bukutimbang.id` |
| `PLOT_QR_PUBLIC_KEY_HEX` | `lib/features/plots/domain/plot_qr.dart` | Ya (produksi) | Kunci publik Ed25519 (32-byte hex) pasangan `QR_SIGNING_PRIVATE_KEY_HEX` |

Template siap pakai tersedia di **[env.example](env.example)**. Salin menjadi `.env.uat` dan `.env.prod` (**keduanya otomatis di-gitignore**), isi nilainya, lalu panggil dengan `--dart-define-from-file` agar nilai kunci tidak tersimpan di riwayat terminal atau skrip yang ter-commit:

```bash
cp env.example .env.uat
flutter run --dart-define-from-file=.env.uat

cp env.example .env.prod
flutter build appbundle --release --dart-define-from-file=.env.prod
```

*(Alternatif: file JSON `dart_defines.uat.json` / `dart_defines.prod.json` juga didukung dan sudah di-gitignore.)*

Alternatif tanpa file (flag langsung):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<PROJECT_REF>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<SUPABASE_ANON_KEY> \
  --dart-define=POWERSYNC_URL=https://<INSTANCE>.powersync.journeyapps.com \
  --dart-define=WEB_NOTA_URL=https://nota.bukutimbang.id \
  --dart-define=PLOT_QR_PUBLIC_KEY_HEX=<PUBLIC_KEY_HEX>
```

### Signing & Persiapan Rilis Android (`com.yubana.bukutimbang`)

- [ ] Buat keystore upload rilis (`.jks`) dan file `android/key.properties` *(jangan di-commit ke Git)*.
- [ ] Perbarui `signingConfig` untuk build type `release` di `android/app/build.gradle.kts` (saat ini masih memakai `signingConfigs.getByName("debug")`).
- [ ] Tambahkan `<intent-filter>` deep link callback OAuth / App Links di `android/app/src/main/AndroidManifest.xml` (dan sediakan `/.well-known/assetlinks.json` di domain bila memakai App Links terverifikasi).
- [ ] Checklist Google Play Console *(menerbitkan memerlukan persetujuan Bams)*:
  - Daftarkan SHA-1 & SHA-256 **Play App Signing** ke Google Cloud OAuth & Firebase.
  - Lengkapi formulir **Data Safety** (sesuai UU/PP pelindungan data pribadi) dan cantumkan tautan halaman hapus akun.
  - Untuk akun Play pribadi, selesaikan syarat uji tertutup (**12 penguji × 14 hari berturut-turut**).

---

## 10. Pemisahan Lingkungan UAT (Staging) vs Produksi (Go-Live)

Pisahkan seluruh proyek dan rahasia antara lingkungan UAT dan Produksi agar pengujian tidak pernah menyentuh data uang atau mengirim notifikasi ke pengguna nyata:

| Komponen | UAT (Staging) | Produksi (Go-Live) |
| --- | --- | --- |
| Proyek Supabase | `bukutimbang-uat` (tier gratis) | `bukutimbang-prod` (tier berbayar saat Go-Live, **perlu persetujuan Bams**) |
| Instance PowerSync | `POWERSYNC_URL` UAT | `POWERSYNC_URL` Produksi |
| Proyek Firebase / FCM | Proyek Firebase UAT terpisah | Proyek Firebase Produksi terpisah |
| Hosting `web_nota/` | `https://uat-nota.bukutimbang.id` | `https://nota.bukutimbang.id` |
| Kunci Ed25519 QR lahan | Pasangan `QR_SIGNING_PRIVATE_KEY_HEX` & `PLOT_QR_PUBLIC_KEY_HEX` khusus UAT | Pasangan kunci baru khusus Produksi (QR cetakan UAT wajib ditolak di Produksi) |
| `CRON_SECRET` | Secret acak UAT | Secret acak Produksi berbeda |
| File `--dart-define-from-file` | `.env.uat` / `dart_defines.uat.json` *(di-gitignore)* | `.env.prod` / `dart_defines.prod.json` *(di-gitignore)* |

---

## 11. Tahap UAT Internal & Uji Lapangan (4 Minggu)

### 11.1 Gerbang Masuk UAT (Entry Criteria)
- [ ] Seluruh item **P0** di `tasklist-enhancement.md` selesai (`ENH-01` s.d. `ENH-06`; item bertanda ⚠ wajib persetujuan Bams lebih dulu).
- [ ] `UC-00-T11` selesai diuji terhadap Supabase lokal (Docker + `supabase start`).
- [ ] `flutter analyze` dan `flutter test` bersih 100%.
- [ ] Lingkungan UAT aktif lengkap: 26 migrasi, 15 Edge Functions, bucket privat `foto-bukti` + RLS, publikasi `supabase_realtime` & `powersync`, serta `powersync/sync-rules.yaml`.

### 11.2 Skenario Wajib UAT Fungsional, Offline & Hak Akses
- [ ] **Kerja tanpa sinyal (Mode Pesawat):** lakukan 1 hari kerja penuh dalam mode pesawat (menimbang, mengunci nota, utang/cicilan, laporan panen, dan biaya kebun) → nyalakan sinyal → pastikan antrean data dan `antrean_foto` terkirim berurutan. Simulasikan kiriman ditolak server (`4xx`) dan pastikan muncul di daftar **"Perlu tindakan"** (`kiriman_ditolak`), tidak hilang diam-diam.
- [ ] **Akurasi uang & berat:** cocokkan hasil bruto, tara, potongan, netto, pembulatan setengah ke atas, bagi hasil, batas potong utang `R6` (utang pribadi penggarap tidak pernah memotong hak pemilik lahan), harga menyusul, serta nota koreksi + baris pembalik `buku_kas` terhadap `docs/contoh-hitungan.json` dan buku tulis nyata.
- [ ] **Isolasi hak akses 4 peran (4 akun Google berbeda):**
  - **Pengepul:** hanya mengakses data `bisnis_id` miliknya.
  - **Petugas timbang:** `0` baris menerima `penjualan`, `penjualan_sesi`, dan `biaya_usaha`.
  - **Pemilik lahan:** `0` baris menerima `nota`, `timbangan`, dan `buku_kas` pengepul–anggota (hanya menerima `nota_lahan` dan buku `penggarap_pemilik`).
  - **Penggarap `berhenti`:** hanya bisa membaca riwayat sampai tanggal berhenti; catatan baru setelah tanggal berhenti ditolak server.
- [ ] **Penghubung dua mode & 5 halaman `web_nota/`:**
  - Pindai QR lahan `BTQR1` saat daring dan luring.
  - `nota.html`: buka tautan WA, uji tombol cocok dan sanggah.
  - `undangan.html`: uji penerimaan undangan anggota, penggarap, dan petugas.
  - `anggota.html`: verifikasi pantauan timbang langsung (Realtime) dan sisa utang sesuai aplikasi pengepul.
  - `pemilik.html`: uji buka dan akses laporan bersih dari Safari iPhone.
  - `pembenaran.html`: uji verifikasi nota luar oleh pengepul tanpa aplikasi melalui tautan WA.
- [ ] **Privasi kabar & layar kunci:** verifikasi push FCM (`kirim-kabar`, `kabar-bayar-anggota`, dan seluruh cron harian) serta pengingat lokal **tidak pernah** menampilkan jumlah rupiah di layar kunci HP.
- [ ] **Fisik lapangan & kepatuhan PDP:**
  - Uji keterbacaan angka timbang besar di bawah sinar matahari langsung dan tinggi tombol utama `>= 56 dp`.
  - Uji pembesaran huruf sistem HP `1,3x` dan `2,0x` tanpa angka atau tombol utama terpotong.
  - Uji layar persetujuan data pribadi saat masuk pertama kali dan alur `hapus-akun` (nama & nomor telepon dianonimkan sementara bukti nota pihak lain tetap utuh tanpa nomor telepon).

### 11.3 Kriteria Lulus UAT Lapangan & Play Console Closed Testing
- [ ] **Uji berdampingan buku tulis (4 minggu):** minimal 1 pengepul dan 1 pasangan pemilik lahan–penggarap memakai aplikasi berdampingan dengan buku tulis. Total kg, nota, bagi hasil, dan saldo utang di aplikasi harus **sama persis dengan buku tulis selama 4 minggu berturut-turut** di kedua mode (sesuai `docs/rancangan-aplikasi.md`).
- [ ] **Closed Testing Google Play Console:** minimal **12 penguji aktif selama 14 hari berturut-turut** (wajib untuk akun Play pribadi).
- [ ] **Zero blocker:** tidak ada bug kritis terkait salah hitung uang, salah akses antar peran, atau kehilangan antrean luring.

---

## 12. Checklist Cutover, Hari-H Go-Live & Pasca Go-Live

### 12.1 Persiapan Cutover Produksi (H-7 s.d. H-1)
- [ ] **Persetujuan eksplisit Bams** untuk:
  - Mengaktifkan paket berbayar Supabase Produksi sebelum data uang sungguhan masuk (mencegah *auto-pause* 7 hari & mengaktifkan *daily backup* / PITR).
  - Meningkatkan kuota PowerSync Produksi bila diperlukan.
  - Jadwal rilis aplikasi ke Google Play.
- [ ] Provisioning proyek Supabase Produksi **bersih** (jangan menyalin data transaksi uji UAT): jalankan 26 migrasi, aktifkan `pg_cron` & `pg_net`, isi `app.settings.*`, buat bucket privat `foto-bukti` + Storage RLS, serta buat publikasi `powersync`.
- [ ] Buat & pasang seluruh secrets produksi baru (`CRON_SECRET`, pasangan kunci Ed25519 produksi baru untuk `QR_SIGNING_PRIVATE_KEY_HEX` & `PLOT_QR_PUBLIC_KEY_HEX`, serta kredensial Service Account FCM HTTP v1).
- [ ] Deploy seluruh 15 Edge Functions ke proyek produksi, aktifkan Database Webhook `AFTER INSERT` pada `public.buku_kas` → `kabar-bayar-anggota`, dan pastikan jadwal cron (`cek-harian`, `kabar-jadwal-kebun`, `cek-kasbon`, `cek-berhenti`, `tutup-poin-bulanan`) aktif.
- [ ] Deploy `powersync/sync-rules.yaml` ke instance PowerSync Produksi.
- [ ] Deploy ke-5 halaman `web_nota/` ke domain produksi (`https://nota.bukutimbang.id`) beserta `/.well-known/assetlinks.json` (bila memakai Android App Links).
- [ ] Ubah status Google **OAuth Consent Screen** dari *Testing* ke **In Production**, daftarkan SHA-1/SHA-256 **Play App Signing** ke Google Cloud OAuth & Firebase Produksi, dan cek ulang seluruh Redirect URLs.
- [ ] Jalankan 3 perintah audit keamanan Git pra-push (Bagian 1), buat Git tag versi rilis, dan bangun Android App Bundle bertanda tangan keystore rilis:
  - `flutter build appbundle --release --dart-define-from-file=dart_defines.prod.json`

### 12.2 Hari-H Go-Live (Smoke Test Produksi)
- [ ] Uji masuk menggunakan akun Google nyata dan tautkan akun Google cadangan pada build produksi.
- [ ] Uji koneksi PowerSync produksi menggunakan akun uji terpisah (bukan bisnis pelanggan): buat & kunci 1 nota asap, unggah foto ke `foto-bukti`, buka tautan `nota.html`, verifikasi QR lahan produksi `BTQR1` dalam mode pesawat, dan pastikan push FCM masuk tanpa nominal rupiah di layar kunci.
- [ ] Setelah smoke test lulus dan disetujui Bams, terbitkan AAB ke track **Production** Google Play Console menggunakan *staged rollout* (mis. 20% → 50% → 100%).

### 12.3 Pemantauan Pasca Go-Live (H+1 s.d. Minggu ke-4) & Rencana Darurat
- [ ] **Pemantauan harian:**
  - Log error Edge Functions (`4xx`/`5xx`).
  - Eksekusi `pg_cron` harian (pukul 08.00 WIB) dan cron bulanan tanggal 8 (`tutup-poin-bulanan`).
  - Baris `kiriman_ditolak` ("Perlu tindakan") dari pengguna lapangan.
  - Kuota Storage `foto-bukti` & jumlah perangkat tersambung di PowerSync.
  - Android Vitals (crash rate & ANR) di Google Play Console.
- [ ] **Prosedur darurat & rollback:**
  - **Jangan pernah** menghapus baris `buku_kas` atau mengedit nota `terkunci` langsung di database produksi; perbaikan angka wajib melalui nota koreksi atau baris pembalik.
  - Bila ditemukan bug berat pada versi baru: hentikan (*halt*) *staged rollout* di Play Console. Perubahan skema database dan `powersync/sync-rules.yaml` wajib dijaga *backward-compatible* agar pengguna versi sebelumnya yang sedang luring tidak kehilangan antrean data di HP.
  - Siapkan kontak penanggung jawab dan prosedur penanganan/pelaporan insiden data pribadi sesuai ketentuan PP 33/2026.
