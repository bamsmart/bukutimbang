# UC-02: Kerja tanpa sinyal dan kirim data

**Tahap:** 1  
**Pelaku:** Semua pengguna  
**Prasyarat:** [UC-00](UC-00-fondasi.md), [UC-01](UC-01-masuk-dan-pilih-peran.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Semua pekerjaan harian selesai tanpa internet, lalu terkirim sendiri tanpa hilang atau tercatat ganda.

## Keadaan awal

- Pengguna sudah pernah masuk di HP ini.

## Alur utama

1. Pengguna mencatat seperti biasa dalam mode pesawat.
2. Beranda menampilkan jumlah catatan yang belum terkirim.
3. Saat sinyal kembali, catatan terkirim berurutan per transaksi.
4. Foto menyusul setelah catatannya terkirim.
5. Angka belum terkirim kembali ke nol.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Server menolak kiriman | Pindahkan ke daftar "Perlu tindakan" beserta alasannya, lalu lanjutkan antrean. |
| Koneksi putus di tengah kiriman | Ulangi. `id` yang sama tidak boleh membuat baris kedua. |
| Jam HP salah | Tandai bila selisih jam HP dan server saat tersambung lebih dari 10 menit. |
| Memori HP hampir penuh | Peringatkan pengguna. Angka tetap disimpan, foto dikecilkan. |
| Aplikasi versi lama | Server tetap menerima. Pembaruan wajib menunggu antrean kosong. |
| Catatan belum terkirim lebih dari sehari | Ingatkan pengguna sekali sehari. |
| Catatan sudah terkirim, tetapi fotonya belum | Pihak lain melihat "foto sedang dikirim", bukan "tanpa foto". |
| Server dijeda, penuh, atau gangguan | Tetap bisa mencatat. Tampilkan "Server sedang bermasalah, catatan aman di HP ini", lalu kirim ulang dengan jeda yang makin panjang. |

## Aturan

- Kiriman memakai upsert menurut `id`.
- Penolakan karena aturan (kode 4xx) tidak diulang. Gangguan jaringan atau server (5xx) diulang.
- Data yang turun mengikuti bagian "Data yang boleh turun ke HP" di skema data.
- Foto disimpan di HP dulu dengan nama `<id>.jpg`, lalu diunggah ke Storage.
- `foto_path` diisi saat foto diambil, bukan setelah terunggah.
- Sebelum data uang sungguhan masuk, server wajib punya cadangan harian. [Paket gratis Supabase](https://supabase.com/docs/guides/deployment/going-into-prod) bisa dijeda bila sepi selama 7 hari dan cadangannya tidak bisa diunduh. Pilihan paketnya diputuskan Bams.

## Data dan layar

- **Tabel:** `kiriman_ditolak` (hanya di HP), `antrean_foto` (hanya di HP)
- **Layar:** Penanda sinkron di semua beranda; Perlu tindakan: daftar kiriman yang ditolak

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | mode pesawat | pengguna menyimpan 5 nota | kelimanya tampil dan penanda menunjukkan catatan yang belum terkirim |
| K2 | kiriman yang sama dikirim dua kali | server menerimanya | hanya ada satu baris |
| K3 | server menolak satu catatan | antrean berjalan | catatan itu masuk Perlu tindakan dan catatan berikutnya tetap terkirim |
| K4 | nota terkirim dan fotonya masih di HP | pemilik lahan membuka laporan | tampil "foto sedang dikirim" dan statusnya bukan Perlu diperiksa |

## Tasklist

- [x] **UC-02-T1** Buat konektor PowerSync: ambil token Supabase dan kirim per transaksi.
    - Tempat: `lib/inti/sinkron/`
    - Selesai bila: ada uji untuk sukses, 4xx, 5xx, dan kiriman ulang.
- [x] **UC-02-T2** Buat tabel lokal `kiriman_ditolak` dan layar Perlu tindakan.
    - Tempat: `lib/inti/sinkron/`, `lib/fitur/sinkron/ui/`
    - Selesai bila: kiriman yang ditolak tampil dengan alasan yang mudah dibaca.
- [x] **UC-02-T3** Buat antrean foto: kecilkan, simpan, unggah, ulangi.
    - Tempat: `lib/inti/foto/`
    - Selesai bila: foto terunggah setelah aplikasi dibuka ulang di tengah proses.
- [x] **UC-02-T4** Buat penanda jumlah belum terkirim.
    - Tempat: `lib/inti/sinkron/`
    - Selesai bila: uji widget: angka naik saat menulis dan turun saat terkirim.
- [x] **UC-02-T5** Tulis aturan sinkron per peran.
    - Tempat: `powersync/`
    - Selesai bila: uji dengan 3 akun: pemilik lahan tidak menerima `nota`, `timbangan`, atau `buku_kas` pengepul.
- [x] **UC-02-T6** Buat pemeriksaan jam HP dan sisa memori.
    - Tempat: `lib/inti/waktu/`, `lib/inti/foto/`
    - Selesai bila: uji selisih 9 dan 11 menit.
- [x] **UC-02-T7** Bedakan foto yang belum terkirim dari catatan tanpa foto, dan tampilkan keadaan server bermasalah.
    - Tempat: `lib/inti/foto/`, `lib/inti/sinkron/`
    - Selesai bila: uji foto menyusul, foto lewat 7 hari, dan server mati selama satu hari.
- [ ] **UC-02-T8** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Semua folder, nama file, class, fungsi, dan variabel memakai bahasa Inggris universal di dalam `lib/core/{sync,photo,time}/` dan `lib/features/sync/ui/`.
- **UC-02-T5**: `powersync/sync-rules.yaml` dan uji statis 3 peran (`test/powersync/sync_rules_test.dart`) sudah selesai dan lulus. Pengujian end-to-end dengan 3 akun di server PowerSync menunggu proyek PowerSync & Supabase aktif, sehingga T5 dan T8 akan dicentang penuh bersama tugas server lainnya.
- Seluruh kriteria penerimaan aplikasi (K1–K4) sudah diuji dan lulus; prasyarat aplikasi untuk `UC-04` dan `UC-15` sudah terpenuhi.

- Uji SQL dan aturan sinkron berjalan di Postgres sungguhan lewat `supabase/tests/jalankan.sh` dan `powersync/periksa.sh`.
- Sebelum migrasi 27, setiap akun yang masuk bisa membuka dan menimpa foto bukti siapa pun. Kini foto mengikuti hak baca barisnya.
