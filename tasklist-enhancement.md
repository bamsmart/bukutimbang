# BukuTimbang: daftar tugas perbaikan dan penguatan

Disusun 29 Desember 2026 dari audit mendalam atas `lib/`, `test/`, `supabase/`, `powersync/`, dan `web_nota/`, dicocokkan dengan `AGENTS.md`, `docs/skema-data.md`, dan status use case di `docs/usecase/`.

Cara memakai: kerjakan **satu tugas per waktu** sesuai urutan prioritas, tulis ujinya, jalankan `flutter analyze` dan `flutter test`, lalu centang. Tugas bertanda **⚠ Perlu persetujuan Bams** jangan dikerjakan sebelum disetujui (menambah paket, mengubah server produksi, atau mengubah aturan uang).

## Ringkasan keadaan

| Ukuran | Nilai |
| --- | --- |
| `flutter analyze` | Bersih |
| `flutter test` | 432 uji lulus |
| Baris kode Dart di `lib/` | ± 61.000 |
| Use case berstatus "Dikerjakan" | UC-00 s.d. UC-08, UC-13 (22 tugas belum dicentang) |
| Layar yang tidak dirujuk satu pun uji | 20 layar |
| Foreign key di migrasi Supabase | 0 |
| PowerSync tersambung ke server | **Belum** (`main.dart` tidak memanggil `connect`) |

Prioritas:

- **P0** – Aplikasi belum bisa dipakai nyata, atau uang/akses bisa salah.
- **P1** – Fitur ada tetapi tidak terjangkau atau rusak di skenario umum.
- **P2** – Kualitas, kinerja, dan konsistensi aturan proyek.
- **P3** – Perawatan jangka panjang.

---

## P0 – Wajib sebelum uji lapangan

### ENH-01 Sambungkan PowerSync ke Supabase
- **Masalah:** [main.dart](lib/main.dart) membuka SQLite lokal dan menginisialisasi Supabase, tetapi tidak pernah membuat `SyncTransport`, `BukuTimbangConnector`, atau memanggil `localDatabase.connect(...)`. Semua data hanya tinggal di HP; aturan sinkron dan RLS tidak pernah teruji di jalur nyata.
- **Tugas:**
  - [x] Buat `SupabaseSyncTransport` di `lib/core/sync/` yang mengimplementasikan `upsertRow`, `deleteRow`, dan `fetchCredentials` (token PowerSync dari sesi Supabase).
  - [x] Pisahkan `UpdateType.patch` dari `put`: tambah `patchRow` (PATCH kolom yang berubah saja) agar kolom `NOT NULL` tidak gagal.
  - [x] Petakan kode HTTP/PostgREST ke `SyncUploadSuccess` / `ClientRejected` / `ServerFailure` (409 duplikat id = sukses idempoten).
  - [x] Panggil `connect` setelah masuk dan `disconnect` saat keluar atau perangkat dikeluarkan.
  - [x] Hubungkan `syncIndicatorProvider` ke `watch` atas `ps_crud` dan `kiriman_ditolak`.
- **Selesai bila:** uji integrasi dengan transport palsu membuktikan antrean terkirim berurutan, 4xx masuk "Perlu tindakan", 5xx diulang, dan layar tetap jalan dalam mode pesawat.

### ENH-02 Status daring yang nyata
- **Masalah:** `isOnlineProvider` di [session_controller.dart](lib/features/account/ui/session_controller.dart#L102) selalu `true`, sehingga hapus akun dan terima undangan dicoba walau tanpa sinyal.
- **Tugas:**
  - [x] Turunkan status dari `PowerSyncDatabase.statusStream` (`connected`) plus `ServerHealthTracker`, tanpa paket baru.
  - [x] Uji `DeleteAccountScreen` menampilkan pesan "butuh sinyal" saat luring.

### ENH-03 Lengkapi `nota_lahan` pada harga menyusul dan koreksi (UC-13-T4)
- **Masalah:** `lockReceiptWithPlots` membuat `nota_lahan` + `buku_kas(bagian_pemilik)`, tetapi:
  - `fillPendingPrices` mengunci nota `harga_menyusul` tanpa mengisi `nilai`, `bagian_pemilik`, `bagian_penggarap` di `nota_lahan` dan tanpa menulis `bagian_pemilik`.
  - `_lockCorrectionInTx` membatalkan nota lama tanpa menandai `nota_lahan.dibatalkan_pada` dan tanpa membalik `bagian_pemilik`. (Jalur `cancelReceiptOnly` sudah diperbaiki.)
- **Tugas:**
  - [x] Ekstrak satu fungsi bersama "batalkan nota_lahan + balik bagian_pemilik" dan "isi nilai nota_lahan + tulis bagian_pemilik", dipanggil dari ketiga jalur di dalam transaksi yang sama.
  - [x] Koreksi yang mengganti nota: buat `nota_lahan` baru untuk nota pengganti dengan aturan bagi yang berlaku pada tanggal nota.
  - [x] Uji dengan angka dari `docs/contoh-hitungan.json`: saldo bagian pemilik setelah koreksi = nilai nota baru × porsi.
- **Catatan:** setelah selesai, centang UC-13-T4.

### ENH-04 Foreign key dan join tersemat di Edge Function ⚠ Perlu persetujuan Bams
- **Masalah:** tidak ada satu pun `REFERENCES` di migrasi. Join PostgREST seperti `anggota:anggota_id(nama)` dan `lahan!inner(...)` di `baca-nota`, `cek-berhenti`, `cek-harian`, `kabar-jadwal-kebun`, `tutup-poin-bulanan` akan gagal di server, sehingga halaman nota anggota selalu 404.
- **Pilihan:**
  - A. Migrasi baru menambah FK (`NOT VALID` lalu `VALIDATE`) untuk relasi utama.
  - B. Ganti join tersemat dengan dua kueri terpisah di Edge Function (tanpa mengubah skema).
- **Tugas:**
  - [x] Putuskan A atau B. (Dipilih **B**: ganti join tersemat dengan kueri terpisah agar aman untuk unggahan luring PowerSync yang tidak berurutan.)
  - [x] Terapkan di 5 Edge Function (`baca-nota`, `cek-berhenti`, `cek-harian`, `kabar-jadwal-kebun`, `tutup-poin-bulanan`).

### ENH-05 Kamera dan foto bukti yang sungguhan
- **Masalah:** enam layar membuat jalur palsu `'/local/...jpg'` bila callback uji tidak disuntik: `add_debt_screen`, `debt_history_screen`, `collector_kasbon_requests_screen`, `weighing_screen`, `plot_detail_screen`, `plot_kasbon_screen`. Foto wajib (timbang berat besar, kesepakatan utang/kasbon) tidak pernah ada, padahal menjadi bukti utama.
- **Tugas:**
  - [x] Tambah `image_picker` lewat `flutter pub add image_picker` (alasan: satu-satunya cara memotret dari kamera).
  - [x] Buat `PhotoCaptureService` di `lib/core/photo` sebagai provider Riverpod yang bisa diganti saat uji.
  - [x] Semua foto lewat `PhotoQueueService.enqueue` (kompres, simpan lokal, antre) — jangan menulis `antrean_foto` manual lagi.
  - [x] Hapus seluruh jalur `'/local/...'`.

### ENH-06 Kabar HP (FCM)
- **Masalah:** `AGENTS.md` menetapkan `firebase_messaging` dan `flutter_local_notifications`, tetapi keduanya belum ada di `pubspec.yaml`. Pengingat lokal dan token kabar belum benar-benar berfungsi.
- **Tugas:**
  - [x] Pasang kedua paket, daftarkan token ke `perangkat.token_kabar`.
  - [x] Implementasikan `LocalReminderScheduler` nyata.
  - [x] Pastikan isi kabar di layar kunci tidak memuat rupiah (sudah dijaga di `kirim-kabar`; tambahkan uji sisi app).

---

## P1 – Fitur ada tetapi tidak terjangkau atau rapuh

### ENH-07 Rute berbasis id dan tautan dari kabar
- **Masalah:**
  - Kabar menyimpan rute yang tidak ada di [router.dart](lib/app/router.dart): `/owner/plots/$plotId`, `/settlement/$tenancyId`, `/owner/plots/points/$tenancyId`, `/garden/kasbon/$tenancyId`, `/collector/kasbon/$businessId`.
  - 30-an rute memakai `state.extra as XxxArgs` non-nullable. Membuka dari kabar, tautan, atau setelah proses dibunuh sistem membuat `TypeError` dan aplikasi tertutup.
- **Tugas:**
  - [x] Ubah rute detail menjadi berparameter (`/owner/plots/:plotId`, `/garden/tenancy/:tenancyId/settlement`, dst.).
  - [x] Tiap layar bisa memuat argumennya sendiri dari SQLite berdasarkan id bila `extra` kosong.
  - [x] Tambah `errorBuilder` yang ramah ("Halaman tidak ditemukan") sebagai jaring pengaman.
  - [ ] Satu uji yang menelusuri semua `pemberitahuan.rute` yang mungkin dan memastikan rutenya terdaftar.

### ENH-08 Delapan layar Mode Kebun belum punya pintu masuk
- **Masalah:** `OwnerNetReportScreen`, `CalendarScreen`, `ExpensesScreen`, `SendRemittanceScreen`, `InspectReportScreen`, `StopTenancyScreen`, `SettlementScreen`, `PlotStatusScreen` terdaftar di router tetapi tidak ada tombol yang membukanya.
- **Tugas:**
  - [x] `OwnerPlotsScreen`: tombol Laporan penghasilan bersih.
  - [x] `PlotDetailScreen`: Kalender, Biaya, Periksa laporan, Hentikan garapan, Penyelesaian, Status lahan.
  - [x] `WorkerHomeScreen`: Kalender, Biaya, Setor uang, Penyelesaian.
  - [ ] Uji widget untuk tiap pintu masuk (cari tombol → `pumpAndSettle` → layar tujuan tampil).

### ENH-09 Pilihan garapan bila lebih dari satu
- **Masalah:** tombol Poin dan Kasbon di [worker_home_screen.dart](lib/features/plots/ui/worker_home_screen.dart) dan [plot_detail_screen.dart](lib/features/monitoring/ui/plot_detail_screen.dart) selalu memakai garapan pertama (`.first`). Penggarap dengan dua lahan tidak bisa membuka lahan kedua.
- **Tugas:**
  - [x] Pakai `_pickPlotIfMultiple` atau tombol per kartu garapan.
  - [ ] Uji dengan dua garapan aktif.

### ENH-10 Sisa celah konsistensi buku kas
- **Tugas:**
  - [x] `resolveOverpaidReceipt`: menangani kelebihan bayar yang berasal dari `potong_utang` dengan membalik `potong_utang` berlebih (mengembalikan saldo utang anggota secara atomik dan append-only).
  - [x] Satukan rumus saldo `titipan` dan `utang` dalam satu helper di `CashLedger` (sekarang terduplikasi di `DebtRepository` dan `PaymentRepository`).
  - [x] Ganti pola "ambil semua `membalik_id` lalu saring di Dart" (`payment_repository.dart`) dengan `NOT EXISTS` di SQL.
  - [ ] Uji properti: untuk urutan acak bayar/balik/batal, `SUM(efek_panen)` per `nota_akar_id` tidak pernah berbeda dari hitungan ulang manual.

### ENH-11 Penanganan galat yang tertelan
- **Masalah:** 38 blok `catch (_)` / `on Object {}` di `lib/`. Sebagian sah (mis. antrean foto), tetapi sebagian menyembunyikan galat SQL di layar sehingga pengguna mengira data tersimpan.
- **Tugas:**
  - [ ] Tinjau satu per satu; galat tulis wajib tampil sebagai SnackBar berbahasa Indonesia dari `app_id.arb`.
  - [ ] Tambah pencatat galat lokal ringan (tabel lokal saja) untuk diagnosis lapangan.

### ENH-12 Uji untuk 20 layar yang belum tersentuh
- Layar: `AddDebtScreen`, `MultiPayScreen`, `PriceCalendarScreen`, `PriceFormScreen`, `StopTenancyScreen`, `PlotStatusScreen`, `DeductionFormScreen`, `DeductionsScreen`, `AddExpenseScreen`, `PayReimbursementScreen`, `BusinessSettingsScreen`, `CreateBusinessScreen`, `MemberDetailScreen`, `MembersListScreen`, `AddMemberScreen`, `RecordFactorySaleScreen`, `StaffListScreen`, `DevicesScreen`, `ProfileScreen`, `ModeHomeScreen`.
- **Tugas:**
  - [ ] Minimal satu uji alur utama per layar (isi → simpan → data ada di SQLite).
  - [ ] Prioritaskan layar yang menulis uang: `MultiPayScreen`, `AddDebtScreen`, `PayReimbursementScreen`, `RecordFactorySaleScreen`.

---

## P2 – Kualitas, kinerja, dan aturan proyek

### ENH-13 Jam terpusat
- **Masalah:** 11 pemanggilan `DateTime.now()` langsung di 10 file (`collector_kasbon_requests_screen`, `oversight_summary_screen`, `stop_tenancy_screen`, `plot_status_screen`, `expenses_screen`, `add_expense_screen`, `external_verification_repository`, `plot_detail_screen`, `worker_home_screen`, `plot_kasbon_screen`). Uji jadi tidak deterministik dan jam HP yang salah tidak terdeteksi.
- **Tugas:**
  - [x] Ganti semuanya dengan `ref.read(clockProvider)`.
  - [x] Tambah uji lint sederhana yang gagal bila `DateTime.now()` muncul di luar `lib/core/time`.

### ENH-14 Teks layar ke `app_id.arb`
- **Masalah:** nilai awal kolom ditulis langsung: `'Umum'` ([create_business_screen.dart](lib/features/business/ui/create_business_screen.dart#L25)), `'Pupuk'` dan `'karung'` ([add_expense_screen.dart](lib/features/expenses/ui/add_expense_screen.dart#L37)), `'karung'` ([task_detail_screen.dart](lib/features/calendar/ui/task_detail_screen.dart#L58)), `'${sched.intervalDays} hr'` di kalender, singkatan bulan `['Jan', … 'Des']` di laporan pemilik.
- **Tugas:**
  - [x] Pindahkan ke `app_id.arb`; singkatan bulan pakai `DateFormat.MMM('id')`.
  - [ ] Uji yang memindai `lib/features/**/ui` untuk literal `Text('…')` dan `TextEditingController(text: '<huruf>')`.

### ENH-15 Kuantitas pupuk memakai `double`
- **Masalah:** `usedQuantity` di [calendar_models.dart](lib/features/calendar/domain/calendar_models.dart#L110) bertipe `double`. Bila satuannya kg/karung yang dipakai menghitung biaya, ini melanggar aturan "berat adalah int gram".
- **Tugas:**
  - [ ] ⚠ Tanyakan Bams: apakah kuantitas pupuk dihitung ke uang/berat? Bila ya, simpan sebagai `int` (gram atau satuan × 1000).
  - [ ] `lat`/`lng` boleh tetap `double` (bukan uang/berat).

### ENH-16 Indeks SQLite untuk kueri yang sering
- **Masalah:** banyak kueri memakai `NOT EXISTS (… WHERE membalik_id = b.id)` tetapi `buku_kas` tidak punya indeks `membalik_id`; juga belum ada indeks `nota_lahan_id`, `kelompok_bayar_id`, `kasbon_id`, `setoran_id`.
- **Tugas:**
  - [x] Tambah `Index.ascending` untuk kolom tersebut di [schema.dart](lib/core/db/schema.dart#L736).
  - [ ] Ukur dengan data sintetis 50.000 baris `buku_kas`: layar beranda pengepul < 300 ms.

### ENH-17 Pecah repository raksasa
- **Masalah:** `receipt_repository.dart` (1.774 baris), `plot_repository.dart`, `payment_repository.dart`, `settlement_repository.dart`, `points_repository.dart`, `kasbon_repository.dart` masing-masing > 1.000 baris. Sulit ditinjau dan rawan regresi.
- **Tugas:**
  - [ ] Pisahkan per alur (kunci, koreksi, batal, harga menyusul) tanpa mengubah perilaku; uji lama harus tetap lulus tanpa diubah.

### ENH-18 Validasi tanggal di form
- **Masalah:** tanggal kegiatan ad-hoc diketik bebas sebagai teks `YYYY-MM-DD`.
- **Tugas:**
  - [ ] Ganti dengan `showDatePicker` (bahasa Indonesia) di kalender, biaya, kasbon, dan jatuh tempo utang.

### ENH-19 Tampilan untuk luar ruang dan font besar
- **Tugas:**
  - [ ] Uji golden/overflow dengan `textScaler` 1,3 dan 2,0 untuk layar timbang, nota, bayar, dan laporan.
  - [ ] Periksa kontras semua tombol di `AppBar` hijau (sudah diperbaiki di tiga layar; cari sisanya).
  - [ ] Pastikan semua tombol utama ≥ 56 dp lewat satu uji yang memindai `FilledButton` di layar utama.

---

## P3 – Server, keamanan lanjutan, dan perawatan

### ENH-20 Penguatan keamanan perangkat
- **Masalah:** `perangkat_pemanggil_aktif()` hanya menolak bila header `x-kode-hp` cocok dengan perangkat yang dikeluarkan; HP yang dikeluarkan cukup menghapus header.
- **Tugas:**
  - [x] Ubah menjadi daftar izin (wajib ada perangkat aktif dengan kode itu di `20261230000023_device_allowlist_hardening.sql`, kirim header `x-kode-hp`, dan cabut sesi Supabase saat "Keluarkan").
  - [ ] Uji RLS dengan Supabase lokal.

### ENH-21 Uji RLS dan Edge Function yang dijalankan sungguhan
- **Masalah:** uji `test/supabase/*` hanya mencocokkan teks SQL/TS. Kesalahan tipe (mis. `date <= text`, `smallint = true`) baru ketahuan di server.
- **Tugas:**
  - [ ] Tambah `supabase/tests/` dengan pgTAP: tiap peran (pengepul, petugas, anggota, pemilik lahan, penggarap aktif/berhenti) mencoba baca/tulis tiap tabel.
  - [ ] Tambah uji Deno (`deno test`) untuk Edge Function dengan klien palsu.
  - [ ] Jalankan keduanya di CI.

### ENH-22 Sisa kecocokan status dan kolom di Edge Function
- **Tugas:**
  - [x] `kabar-jadwal-kebun` diselaraskan ke status resmi `skema-data.md` (`rencana`, `disetujui`, `selesai`, `ditunda`, `dilewati`; keterlambatan dihitung dinamis).
  - [x] `cek-kasbon` belum memakai `log_kabar_harian`, sehingga pengingat hari ke-2 terkirim setiap hari.
  - [x] Batasi parameter uji (`today_ymd`, `bulan`, `precomputed_scores`) hanya aktif bila variabel lingkungan `ALLOW_TEST_OVERRIDES=1`.

### ENH-23 PowerSync: batas awal masa garapan
- **Masalah:** `panen_nota` dan `setoran_nota` di bucket `plot_worker` hanya disaring per `lahan_id`, sehingga penggarap baru bisa menerima baris milik penggarap lama di lahan yang sama.
- **Tugas:**
  - [x] Tambah parameter `mulai` dan saring `>= bucket.mulai`, atau saring lewat `garapan_id` bila kolomnya tersedia.
  - [x] Uji aturan sinkron untuk skenario ganti penggarap (UC-24).

### ENH-24 CI dan kebersihan repositori
- **Tugas:**
  - [ ] Workflow CI: `flutter analyze`, `flutter test --coverage`, ambang cakupan per folder `domain/` ≥ 90%.
  - [ ] Commit seluruh pekerjaan yang masih *untracked* (puluhan folder fitur dan migrasi belum masuk Git).
  - [ ] Perbarui `pubspec.yaml`: `description` yang bermakna, hapus komentar templat.

### ENH-25 Tutup tugas "Periksa seluruh use case"
- Tugas pemeriksaan yang belum dicentang: UC-00-T13, UC-01-T8, UC-02-T8, UC-03-T4, UC-04-T6, UC-05-T8, UC-06-T5, UC-07-T7, UC-08-T11, UC-13-T7.
- Tugas server yang belum dicentang walau berkasnya ada: UC-00-T11, UC-01-T5, UC-01-T6, UC-02-T5, UC-03-T2, UC-04-T5, UC-05-T4, UC-05-T6, UC-06-T4, UC-07-T6, UC-08-T8.
- **Tugas:**
  - [ ] Untuk tiap tugas, periksa "Selesai bila" terhadap kode, lalu centang atau tulis kekurangannya di "Catatan pengerjaan".
  - [ ] Setelah itu perbarui status use case di `docs/usecase/README.md`.

---

## Sudah diperbaiki pada audit sebelumnya (untuk rujukan)

- Parsing `"0.500"` kg yang membengkak 1.000×.
- Crash `tempat_timbang`, crash antrean foto `path_server` kosong.
- Guard pembalik ganda di `CashLedger`; saldo `titipan` memperhitungkan `pembalik`.
- Titipan ganda pada pembayaran dobel; titipan/utang fiktif pada kelebihan bayar.
- Pembatalan nota: balik pembulatan, batalkan `nota_lahan` + balik `bagian_pemilik`.
- Nomor nota ganda antar HP; salinan `potongan_timbangan` pada koreksi massal.
- Oversell stok penjualan pabrik; transaksi atomik serah terima kasbon pengepul.
- Sinkron: 401/408/429 diulang, `kiriman_ditolak` tidak berlipat.
- R10 laporan pemilik (`status = 'diterima'`, `dicatat_sendiri`), R15 panen parsial, `bagian_pemilik` penjualan pasca-berhenti.
- Petugas bisa membuka bisnis majikannya.
- XSS di `web_nota/nota.html`; autentikasi tujuh Edge Function internal; kredit ganda setoran.
- Migrasi `20261229000022`: celah pindah `timbangan.nota_id`, persetujuan dua pihak, RLS yang hilang, indeks unik setoran.
- Tipe `date`/`smallint` di migrasi dan fungsi; `timestamptz` di aturan PowerSync.

## Urutan kerja yang disarankan

```mermaid
flowchart LR
  A["ENH-01 PowerSync"] --> B["ENH-02 Status daring"]
  A --> C["ENH-21 Uji RLS nyata"]
  C --> D["ENH-04 Foreign key"]
  E["ENH-03 nota_lahan"] --> F["ENH-10 Buku kas"]
  G["ENH-07 Rute id"] --> H["ENH-08 Pintu masuk Kebun"]
  H --> I["ENH-09 Multi garapan"]
  J["ENH-05 Kamera"] --> K["ENH-06 FCM"]
  F --> L["ENH-25 Tutup use case"]
  I --> L
```
