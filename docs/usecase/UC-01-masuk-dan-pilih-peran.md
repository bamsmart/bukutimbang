# UC-01: Masuk dan pilih peran

**Tahap:** 1  
**Pelaku:** Semua pengguna  
**Prasyarat:** [UC-00](UC-00-fondasi.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengguna masuk dengan akun Google, lalu langsung melihat mode yang sesuai dengan perannya.

## Keadaan awal

- HP tersambung internet untuk masuk pertama kali.

## Alur utama

1. Pengguna membuka aplikasi dan menekan "Masuk dengan Google".
2. Pengguna membaca dan menyetujui pemakaian data (UC-03).
3. Pengguna memilih "Saya pengepul", "Saya punya lahan", atau "Saya menggarap lahan".
4. Pengepul diarahkan ke buat bisnis (UC-04), pemilik ke daftar lahan (UC-15), penggarap ke layar menunggu undangan.
5. Saat dibuka lagi, aplikasi langsung masuk ke mode terakhir, juga tanpa sinyal.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Masuk dibatalkan atau gagal | Tetap di layar masuk dengan pesan singkat dan tombol coba lagi. |
| Pengguna punya beberapa peran | Tombol ganti mode ada di menu profil. |
| Dibuka dari tautan undangan | Setelah masuk, undangan diproses dulu dan pilihan peran dilewati. |
| Sesi masuk habis saat tanpa sinyal | Data di HP tetap bisa dipakai; minta masuk ulang saat tersambung. |
| HP hilang atau dicuri, padahal akunnya masih masuk | Dari HP lain, buka Profil, lalu HP yang dipakai, dan tekan Keluarkan. HP itu tidak lagi bisa mengirim atau menerima data. Data yang sudah tersimpan di sana tidak bisa dihapus dari jauh, jadi sarankan juga mengunci HP lewat Google. |
| Akun Google hilang atau lupa kata sandi | Masuk lewat akun Google cadangan yang sudah ditautkan. Tanpa akun cadangan, pengguna harus memulihkannya lewat Google. |

## Aturan

- Satu akun boleh punya banyak peran.
- Pilihan mode disimpan di HP, sedangkan hak akses selalu berasal dari data: `bisnis`, `peran_pengguna`, `lahan`, dan `garapan`.
- Keluar dari akun ditolak bila masih ada catatan yang belum terkirim, kecuali pengguna menegaskannya.
- Setelah 7 hari dipakai, ajak pengguna menautkan akun Google cadangan. Ajakannya boleh ditunda, tetapi tidak hilang dari Profil.
- Dua akun yang sama-sama sudah punya data tidak bisa ditautkan.

## Data dan layar

- **Tabel:** `akun`, `perangkat`, `peran_pengguna`
- **Layar:** Masuk; Pilih peran; Menu profil: ganti mode, keluar

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | pengguna baru | masuk dan memilih "Saya pengepul" | layar buat bisnis tampil dan baris `akun` serta `perangkat` tersimpan |
| K2 | pengguna yang sudah pernah masuk, mode pesawat | membuka aplikasi | beranda mode terakhir tampil |
| K3 | ada 3 catatan belum terkirim | menekan Keluar | muncul peringatan berisi angka 3 |
| K4 | HP lama dikeluarkan dari HP baru | HP lama tersambung dan mengirim catatan | catatan ditolak dan layar masuk tampil |
| K5 | akun cadangan sudah ditautkan | masuk memakai akun cadangan | bisnis dan kebun yang sama tampil |

## Tasklist

- [x] **UC-01-T1** Buat `SesiPengguna` dan repository akun: masuk Google lewat Supabase, simpan `akun`, buat `kode_hp` sekali saja.
    - Tempat: `lib/fitur/akun/{domain,data}/`
    - Selesai bila: uji repository dengan Supabase tiruan lulus; `kode_hp` tidak berubah saat aplikasi dibuka ulang.
- [x] **UC-01-T2** Buat layar Masuk dan Pilih peran.
    - Tempat: `lib/fitur/akun/ui/`
    - Selesai bila: uji widget untuk sukses, batal, dan gagal lulus.
- [x] **UC-01-T3** Atur rute awal: belum masuk, belum pilih peran, atau mode terakhir.
    - Tempat: `lib/app/rute.dart`
    - Selesai bila: uji rute untuk ketiga keadaan lulus, juga tanpa sinyal.
- [x] **UC-01-T4** Buat menu profil dengan ganti mode dan keluar.
    - Tempat: `lib/fitur/akun/ui/`
    - Selesai bila: keluar dengan catatan belum terkirim menampilkan peringatan.
- [x] **UC-01-T5** Tulis aturan baris untuk `akun` dan `perangkat`: hanya pemiliknya.
    - Tempat: `supabase/migrations/`
    - Selesai bila: uji SQL: akun A tidak bisa membaca akun B.
- [x] **UC-01-T6** Buat daftar HP yang dipakai dan tombol Keluarkan.
    - Tempat: `lib/fitur/akun/`, `supabase/migrations/`
    - Selesai bila: ada uji SQL bahwa HP dengan `dikeluarkan_pada` tidak bisa menulis atau menerima data.
- [x] **UC-01-T7** Buat penautan akun Google cadangan.
    - Tempat: `lib/fitur/akun/`
    - Selesai bila: uji tautkan, masuk lewat cadangan, dan tolak akun yang sudah punya data. Periksa dulu dokumentasi Supabase, karena [penautan manual](https://supabase.com/docs/guides/auth/auth-identity-linking) masih berlabel beta.
- [ ] **UC-01-T8** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Seluruh folder, nama file, dan simbol memakai bahasa Inggris universal (`lib/features/account/{domain,data,ui}/`, `UserSession`, `AccountRepository`, `SignInScreen`, `RolePickerScreen`, `ProfileScreen`, `DevicesScreen`), sedangkan tabel/kolom SQL tetap bahasa Indonesia (`akun`, `perangkat`) dan teks layar di `lib/l10n/app_id.arb`. Tampilan `RolePickerScreen` mengikuti acuan `docs/desain/gambar/01-pengepul-Mulai.png`.
- **UC-01-T5 & UC-01-T6**: seluruh bagian aplikasi (`DevicesScreen`, `revokeDevice`, redirect HP yang dikeluarkan) dan file migrasi RLS `supabase/migrations/20261228000001_uc01_account_device_rls.sql` beserta uji statisnya sudah selesai. Uji eksekusi SQL langsung di Postgres lokal menunggu Docker dan Supabase CLI terpasang, sehingga T5, T6, dan T8 akan dicentang penuh bersama tugas server lainnya.
- Seluruh kriteria penerimaan aplikasi (K1–K5) sudah memiliki uji otomatis dan lulus; prasyarat aplikasi untuk `UC-02` dan `UC-03` sudah terpenuhi.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`.
- HP yang dikeluarkan ternyata masih bisa membaca dan menulis tabel kebun. Migrasi 26 menutupnya untuk semua tabel.
