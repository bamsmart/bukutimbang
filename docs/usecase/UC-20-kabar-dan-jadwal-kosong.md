# UC-20: Kabar dan pengingat jadwal kosong

**Tahap:** 1  
**Pelaku:** Pemilik lahan, penggarap  
**Prasyarat:** [UC-17](UC-17-laporkan-panen.md), [UC-18](UC-18-periksa-laporan-dan-uang.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Kabar penting sampai ke HP, dan masa tanpa penjualan cepat terlihat.

## Keadaan awal

- Pengguna mengizinkan pemberitahuan.

## Alur utama

1. Server mengirim kabar saat nota masuk, setoran dikirim, setoran diterima, atau laporan ditanya.
2. Setiap hari server memeriksa lahan aktif tanpa nota yang melewati batas hari kosong.
3. Penggarap ditanya lebih dulu.
4. Bila dua hari belum dijawab, pemilik diberi tahu.
5. Mengetuk kabar membuka layar yang tepat.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Izin pemberitahuan ditolak | Kabar tetap ada di daftar Kabar dalam aplikasi. |
| Panen ditahan | Pengingat memakai tanggal baru yang diisi penggarap. |
| Lahan istirahat atau berhenti | Tidak ada pengingat. |
| Penggarap tanpa akun | Kabar langsung ke pemilik. |
| Kabar yang sama | Tidak dikirim dua kali untuk masa kosong yang sama. |

## Aturan

- Jadwal kosong dihitung per garapan, jadi juga per kebun. Penjualan dari satu kebun atau satu penggarap tidak menghentikan pengingat untuk yang lain.
- Setiap kabar menyebut nama kebun.
- Jawaban "tidak panen" di kabar mingguan UC-32 ikut mengisi alasan jadwal kosong, supaya pertanyaan yang sama tidak dikirim dua kali.
- Penggarap diingatkan pada hari terakhir batas setor. Pemilik diberi tahu bila sudah terlambat.
- Isi kabar di layar kunci tidak memuat jumlah uang.
- Jam pengiriman pengingat 08.00 waktu lokasi lahan. Tahap 1 memakai Asia/Jakarta.
- Kalimat berupa pertanyaan, misalnya "Kebun Simpang belum ada penjualan 14 hari. Apakah panen ditunda?"

## Data dan layar

- **Tabel:** `pemberitahuan`, `perangkat`, `lahan`
- **Layar:** Kabar; Jawab jadwal kosong

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | batas 14 hari dan nota terakhir 15 hari lalu | pemeriksaan harian berjalan | hanya penggarap yang mendapat kabar |
| K2 | 2 hari tanpa jawaban | pemeriksaan berjalan | pemilik mendapat satu kabar |
| K3 | lahan istirahat | pemeriksaan berjalan | tidak ada kabar |
| K4 | penggarap punya dua kebun dan hanya satu yang baru menjual | pemeriksaan berjalan | hanya kebun yang kosong yang ditanyakan |
| K5 | satu lahan punya dua penggarap dan hanya satu yang menjual | pemeriksaan berjalan | hanya penggarap yang kosong yang ditanya |

## Tasklist

- [x] **UC-20-T1** Pasang FCM dan simpan token per perangkat.
    - Tempat: `lib/inti/kabar/`, `android/`
    - Selesai bila: token diperbarui saat berubah dan dihapus saat keluar.
- [x] **UC-20-T2** Buat Edge Function pengirim kabar dan tabelnya.
    - Tempat: `supabase/functions/kirim-kabar/`, `supabase/migrations/`
    - Selesai bila: ada uji untuk uang tidak ada di isi kabar.
- [x] **UC-20-T3** Buat pemeriksaan harian: jadwal kosong, setoran terlambat, dan panen yang belum dijual.
    - Tempat: `supabase/migrations/ (pg_cron)`, `supabase/functions/`
    - Selesai bila: uji hari ke-14, 15, dan 17; tidak ganda.
- [x] **UC-20-T4** Buat daftar Kabar dan pembuka rutenya.
    - Tempat: `lib/fitur/kabar/`
    - Selesai bila: uji rute setiap jenis kabar.
- [x] **UC-20-T5** Buat jawaban jadwal kosong: belum panen, ditahan, sudah dijual.
    - Tempat: `lib/fitur/kebun/ui/`
    - Selesai bila: jawaban menghentikan pengingat ke pemilik.
- [x] **UC-20-T6** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Membuat proyek Firebase memerlukan akun Bams. Jangan mengaktifkan paket berbayar.

- `NotificationTokenManager` (`lib/core/notifications/notification_token_manager.dart`) dan `AccountRepository.signOut` sudah mengelola siklus `perangkat.token_kabar` (simpan, perbarui saat refresh, hapus `NULL` saat keluar) lewat antarmuka `PushMessagingAdapter`. Pemasangan `firebase_messaging` + `google-services.json` di `android/` tinggal diikat ke `PushMessagingAdapter` setelah proyek Firebase dibuat dengan akun Bams.

- Kabar tentang setoran, kalender, berhenti, dan jadwal kosong sebelumnya membuka halaman "tidak ditemukan" atau formulir tanpa kebun. Kini membawa id dan ada ujinya di `test/app/notification_links_test.dart`.
