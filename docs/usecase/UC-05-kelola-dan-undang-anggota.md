# UC-05: Tambah dan undang anggota

**Tahap:** 1  
**Pelaku:** Pengepul, anggota  
**Prasyarat:** [UC-04](UC-04-kelola-bisnis.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Anggota bisa langsung ditimbang walau belum punya akun, lalu diundang lewat WA.

## Keadaan awal

- Bisnis sudah ada.

## Alur utama

1. Pengepul menekan Tambah anggota, lalu mengisi nama atau memilih satu kontak HP.
2. Anggota tersimpan dan langsung bisa ditimbang.
3. Pengepul menekan Undang. Aplikasi membuka WA berisi tautan.
4. Anggota membuka tautan, masuk, lalu menekan Konfirmasi.
5. Status menjadi AKTIF dengan centang hijau.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Anggota tidak punya WA atau HP | Nomor boleh kosong. Anggota tetap bisa dipakai. |
| Nama sudah ada | Peringatkan dan minta julukan. Daftar menampilkan julukan dan 4 angka terakhir nomor. |
| Nomor berganti | Ubah nomor dan matikan undangan lama. Data tetap melekat pada anggota. |
| Tautan kedaluwarsa atau sudah dipakai | Tampilkan pesan dan minta pengepul mengirim ulang. |
| Anggota punya utang lama | Isi saldo awal lewat UC-10. |
| Undangan dibuka orang yang salah | Tampilkan nama akun yang menerima. Pengepul menekan Lepaskan akun, lalu mengundang ulang. Nota dan utang tetap milik anggota itu. |
| Anggota berganti akun Google | Sama: lepaskan akun lama, lalu undang ulang. |
| Anggota dinonaktifkan, padahal masih punya utang, titipan, atau nota yang belum dibayar | Tampilkan jumlahnya dan minta penegasan. Ia hilang dari pilihan menimbang, tetapi tetap ada di Belum dibayar dan daftar utang. |

## Aturan

- Undangan berlaku 7 hari dan sekali pakai. Token acak minimal 128 bit; server hanya menyimpan hash.
- Undangan bisa dibuat tanpa sinyal, tetapi baru bisa dibuka setelah terkirim.
- Di tahap 1 anggota tidak perlu memasang aplikasi; konfirmasi dilakukan di halaman web.
- Anggota tidak dihapus, hanya dinonaktifkan.

## Data dan layar

- **Tabel:** `anggota`, `undangan`
- **Layar:** Daftar anggota; Tambah anggota; Rincian anggota; Halaman web konfirmasi undangan

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | anggota tanpa nomor | pengepul menyimpannya | anggota muncul di pilihan saat menimbang |
| K2 | undangan dikirim | anggota menekan Konfirmasi | status menjadi aktif di HP pengepul setelah sinkron |
| K3 | undangan sudah dipakai | dibuka lagi | akun lain tidak bisa mengambil alih |
| K4 | undangan diterima orang yang salah | pengepul menekan Lepaskan akun | akun itu tidak lagi melihat data anggota, dan undangan baru bisa dikirim |
| K5 | anggota dengan utang Rp300.000 | dinonaktifkan | utangnya tetap tampil di daftar utang |

## Tasklist

- [x] **UC-05-T1** Buat model dan repository anggota, termasuk pencarian dan nama kembar.
    - Tempat: `lib/fitur/anggota/{domain,data}/`
    - Selesai bila: uji nama kembar dan pencarian dengan julukan.
- [x] **UC-05-T2** Buat layar daftar, tambah, dan rincian; pemilih satu kontak.
    - Tempat: `lib/fitur/anggota/ui/`
    - Selesai bila: aplikasi tidak meminta izin membaca semua kontak.
- [x] **UC-05-T3** Buat undangan dan pembuka WA.
    - Tempat: `lib/fitur/anggota/domain/undangan.dart`
    - Selesai bila: ada uji untuk token tidak disimpan sebagai teks asli.
- [ ] **UC-05-T4** Buat Edge Function `terima-undangan`.
    - Tempat: `supabase/functions/terima-undangan/`
    - Selesai bila: ada uji untuk sah, kedaluwarsa, dipakai dua kali.
- [x] **UC-05-T5** Buat halaman konfirmasi.
    - Tempat: `web_nota/`
    - Selesai bila: halaman berfungsi di layar 360 px.
- [x] **UC-05-T6** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: anggota bisnis lain tidak terbaca.
- [x] **UC-05-T7** Buat Lepaskan akun dan penonaktifan anggota yang masih punya saldo.
    - Tempat: `lib/fitur/anggota/`, `supabase/migrations/`
    - Selesai bila: akses akun lama tertutup di server; saldo tidak berubah.
- [ ] **UC-05-T8** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Kode fitur anggota mengikuti konvensi penamaan bahasa Inggris proyek di `lib/features/members/{domain,data}/` (nama tabel dan kolom SQL tetap bahasa Indonesia sesuai `docs/skema-data.md`).
- **UC-05-T1**: model `Member`, enum `InvitationStatus` & `DebtState`, validasi nama kembar, dan `MemberRepository` (pencarian nama/julukan/4 angka terakhir nomor WA, daftar pemilih timbang aktif, dan pembaruan nomor WA yang mematikan undangan tertunda + mencatat `riwayat_perubahan`) selesai beserta ujinya.
- **UC-05-T2**: layar `MembersListScreen`, `AddMemberScreen`, dan `MemberDetailScreen` dibuat di `lib/features/members/ui/` dengan pemilih satu kontak tanpa izin `READ_CONTACTS` via `MethodChannel` + Android `Intent.ACTION_PICK` (`ContactsContract.CommonDataKinds.Phone.CONTENT_URI`) di `MainActivity.kt`.
- **UC-05-T3**: pembuatan undangan 7 hari sekali pakai (`lib/features/members/domain/invitation.dart`), token acak 192-bit, hash SHA-256 via `crypto` (token asli tidak pernah disimpan di SQLite/server), serta pembuka tautan WhatsApp via `url_launcher`.
- **UC-05-T4 & T5**: Edge Function `supabase/functions/terima-undangan/index.ts` (sah, kedaluwarsa 410, dipakai dua kali 409 dengan update kondisional `diterima_pada IS NULL`), halaman konfirmasi responsif 360px `web_nota/undangan.html`, dan uji kontrak `test/supabase/terima_undangan_function_test.dart` selesai.
- **UC-05-T6 & T7**: migrasi RLS `supabase/migrations/20261228000003_uc05_members_rls.sql` (isolasi per bisnis, tanpa DELETE, pencabutan akses server otomatis saat `akun_id = NULL`), bucket `business_member_invitations` di `powersync/sync-rules.yaml`, fitur `unlinkAccount` (K4) dan `deactivateMember` dengan peringatan saldo dari `buku_kas` (K5) selesai beserta uji unit, repository, dan widget.
- Eksekusi langsung Edge Function dan RLS SQL terhadap Supabase lokal/cloud menunggu Docker & Supabase CLI (sama seperti UC-01–UC-04), sehingga T4, T6, dan T8 akan dicentang penuh bersama pengujian server; seluruh prasyarat aplikasi untuk `UC-07`, `UC-08`, dan `UC-10` sudah terpenuhi.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`.
- `UC-05-T4` tetap terbuka: Edge Function `terima-undangan` belum diuji berjalan, baru diperiksa isinya.
