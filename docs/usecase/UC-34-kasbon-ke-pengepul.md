# UC-34: Anggota mengajukan kasbon ke pengepul

**Tahap:** 2  
**Pelaku:** Anggota (termasuk penggarap), pengepul  
**Prasyarat:** [UC-10](UC-10-utang-dan-cicilan.md), [UC-11](UC-11-bayar-nota.md), [UC-25](UC-25-halaman-anggota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Anggota meminta kasbon tanpa harus datang, dan pengepul menjawabnya dengan melihat saldo yang benar.

## Keadaan awal

- Anggota berstatus aktif dan sudah masuk ke halaman anggota.

## Alur utama

1. Anggota memilih pengepul, lalu mengisi jumlah, keperluan, dan kapan akan dibayar.
2. Pengepul mendapat kabar. Layarnya menampilkan sisa utang, jatuh tempo, dan nilai nota 3 bulan terakhir.
3. Pengepul menyetujui, menyetujui sebagian, atau menolak dengan alasan.
4. Pengepul menyerahkan uang dan menekan "Sudah diserahkan". Foto kesepakatan boleh dilampirkan bila ada.
5. Anggota menekan "Uang diterima". Utang baru tercatat.
6. Pembayaran memakai cicilan tunai di UC-10 atau potong utang di UC-11.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Pengepul tidak menjawab | Ingatkan pada hari ke-2, lalu tutup setelah 7 hari. |
| Utang sedang dipersoalkan atau dibekukan | Permintaan baru tidak bisa dikirim. Tampilkan alasannya. |
| Anggota tidak punya akun atau HP | Pengepul mencatat langsung lewat UC-10, seperti di tahap 1. |
| Anggota berkata uang belum diterima | Status "berselisih". Utang belum bertambah. |
| Anggota juga penggarap | Utang ini urusan pribadinya. Pemilik lahan tidak melihatnya, dan potongannya mengikuti R6. |
| Anggota punya beberapa pengepul | Permintaan dan saldo terpisah untuk tiap pengepul. |

## Aturan

- Permintaan hanya dari akun yang sudah masuk, bukan dari tautan nota, karena tautan bisa diteruskan ke orang lain.
- Tidak ada bunga atau denda. Persetujuan selalu dari pengepul.
- Pengepul tidak boleh mewajibkan anggota menjual kepadanya lewat aplikasi. Jangan membuat isian syarat seperti itu.
- Statusnya sama dengan UC-33, begitu juga aturan foto kesepakatannya.

## Data dan layar

- **Tabel:** `kasbon`, `foto_kesepakatan`, `buku_kas`, `anggota`
- **Layar:** Ajukan kasbon di halaman anggota; Permintaan kasbon di aplikasi pengepul

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | diajukan Rp1.000.000, disetujui Rp600.000, uang diterima | membuka utang | utang bertambah Rp600.000 |
| K2 | utang dipersoalkan | anggota menekan Ajukan | tidak bisa dikirim dan alasannya tampil |
| K3 | tautan nota dibuka tanpa masuk | mencari tombol Ajukan | tombolnya tidak ada |

## Tasklist

- [x] **UC-34-T1** Buat permintaan dan jawaban di aplikasi pengepul.
    - Tempat: `lib/fitur/utang/`
    - Selesai bila: `utang_baru` hanya ditulis setelah anggota menerima uangnya.
- [x] **UC-34-T2** Buat layar Ajukan kasbon di halaman anggota.
    - Tempat: `web_nota/`
    - Selesai bila: berfungsi di 360 px dan hanya untuk akun yang sudah masuk.
- [x] **UC-34-T3** Tulis aturan baris, kabar, dan penutupan setelah 7 hari.
    - Tempat: `supabase/migrations/`, `supabase/functions/`
    - Selesai bila: anggota lain dan pemilik lahan tidak bisa membacanya.
- [x] **UC-34-T4** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- **UC-34-T1**: Ditambahkan `lib/features/debts/data/collector_kasbon_repository.dart` (`CollectorKasbonRepository`), layar `lib/features/debts/ui/collector_kasbon_requests_screen.dart`, rute `collectorKasbonRoute` (`/collector/kasbon`) di `lib/app/router.dart`, serta tombol pintasan di `MembersListScreen`. `buku_kas` (`jenis = 'utang_baru'`) hanya ditulis dalam satu transaksi atomik saat anggota menekan "Uang diterima", dan permintaan baru ditolak bila `keadaan_utang` adalah `dipersoalkan` atau `dibekukan`.
- **UC-34-T2**: Diperluas `supabase/functions/halaman-anggota/index.ts` (GET menyertakan `keadaan_utang`, `boleh_ajukan_kasbon`, `alasan_tidak_boleh_kasbon`, dan `kasbon[]`; POST mewajibkan JWT Google Auth untuk aksi `ajukan_kasbon`, `terima_kasbon`, `sanggah_kasbon`) dan `web_nota/anggota.html` (Tab Utang, responsif 360 px, tombol >= 56 px, tanpa bunga/denda/syarat wajib jual). `web_nota/nota.html` tetap tidak memiliki tombol Ajukan kasbon (K3).
- **UC-34-T3**: Aturan baris `kasbon` dan `foto_kesepakatan` (isolasi antar-anggota dan pemilik lahan) terpasang di `supabase/migrations/20261229000021_uc33_uc34_kasbon_rls.sql`, sinkronisasi di `powersync/sync-rules.yaml`, serta pengingat hari ke-2 (tanpa nominal di layar kunci) dan penutupan otomatis hari ke-7 (`kedaluwarsa`) di `supabase/functions/cek-kasbon/index.ts`.
- **UC-34-T4**: Diuji lengkap pada `test/features/debts/collector_kasbon_test.dart` dan `test/supabase/uc33_uc34_kasbon_rls_test.dart` mencakup K1, K2, K3, selisih ("Belum diterima"), isolasi multi-pengepul, dan uji widget layar pengepul.
