# UC-03: Persetujuan data dan hapus akun

**Tahap:** 1  
**Pelaku:** Semua pengguna  
**Prasyarat:** [UC-01](UC-01-masuk-dan-pilih-peran.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengguna tahu data apa yang diambil dan bisa menghapus akunnya tanpa merusak bukti milik orang lain.

## Keadaan awal

- Pengguna sudah masuk.

## Alur utama

1. Aplikasi menampilkan ringkasan data yang dipakai: nama, nomor WA, foto, dan lokasi saat memotret.
2. Pengguna menekan Setuju. Versi teks dan waktunya disimpan.
3. Untuk menghapus akun, pengguna membuka Profil, lalu Hapus akun.
4. Aplikasi menjelaskan apa yang dihapus dan apa yang tetap disimpan.
5. Pengguna mengetik HAPUS, lalu akun ditutup.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Tidak setuju | Aplikasi tidak bisa dipakai; tampilkan alasannya dan tombol keluar. |
| Teks persetujuan berubah | Minta persetujuan lagi saat dibuka. |
| Masih ada utang atau garapan aktif | Tampilkan daftarnya. Penghapusan tetap boleh setelah pengguna menegaskan. |
| Tanpa sinyal | Hapus akun ditolak dengan penjelasan. |

## Aturan

- Nama dan nomor di `akun` dihapus. Nota yang menjadi bukti pihak lain tetap ada, tanpa nomor telepon.
- Kontak dibaca satu per satu lewat pemilih kontak, tidak pernah seluruh buku telepon.
- Lama penyimpanan belum ditetapkan. Jangan mengarang angkanya; tanyakan ke Bams sebelum rilis.

## Data dan layar

- **Tabel:** `akun`
- **Layar:** Persetujuan data; Profil: Hapus akun

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | teks persetujuan versi baru | pengguna membuka aplikasi | layar persetujuan tampil lagi |
| K2 | akun yang punya nota | akunnya dihapus | nota pengepul tetap terbaca dan nomor teleponnya kosong |

## Tasklist

- [x] **UC-03-T1** Buat layar persetujuan dan penyimpanan versinya.
    - Tempat: `lib/fitur/akun/ui/`, `domain/`
    - Selesai bila: ada uji untuk versi sama dilewati, versi baru ditampilkan.
- [ ] **UC-03-T2** Buat Edge Function `hapus-akun` yang menyamarkan data dan menutup akses.
    - Tempat: `supabase/functions/hapus-akun/`
    - Selesai bila: ada uji untuk nota pihak lain tidak terhapus; hanya pemilik akun yang bisa memanggil.
- [x] **UC-03-T3** Buat alur Hapus akun di profil.
    - Tempat: `lib/fitur/akun/ui/`
    - Selesai bila: uji widget: tombol aktif hanya setelah mengetik HAPUS.
- [ ] **UC-03-T4** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- **UC-03-T2**: Edge Function `supabase/functions/hapus-akun/index.ts`, layanan lokal `LocalAccountDeletionService` (uji K2 terhadap SQLite lokal), dan uji statis `test/supabase/hapus_akun_function_test.dart` sudah selesai. Eksekusi langsung pada Supabase lokal/cloud menunggu Docker & Supabase CLI, sehingga T2 dan T4 akan dicentang penuh bersama tugas server lainnya.
- **Pertanyaan untuk Bams sebelum rilis**: berapa lama penyimpanan data transaksi/nota setelah akun dihapus? Teks layar persetujuan saat ini tidak mengarang angka lama penyimpanan.
