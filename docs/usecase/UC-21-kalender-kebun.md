# UC-21: Kalender dan pengingat perawatan kebun

**Tahap:** 1  
**Pelaku:** Pemilik lahan, penggarap  
**Prasyarat:** [UC-15](UC-15-daftarkan-lahan.md), [UC-20](UC-20-kabar-dan-jadwal-kosong.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pemupukan, penyiangan, dan perawatan lain dikerjakan tepat waktu dan terbukti.

## Keadaan awal

- Lahan aktif.

## Alur utama

1. Saat lahan dibuat, jadwal bawaan terisi menurut komoditas.
2. Pemilik mengubah jarak, tanggal, atau perkiraan biaya.
3. Dua minggu sebelum jadwal, pemilik menyetujui atau menunda.
4. Tiga hari sebelumnya, HP penggarap mengingatkan, juga tanpa sinyal.
5. Penggarap memotret pekerjaan dan menekan Selesai.
6. Biayanya dicatat lewat UC-22, dan jadwal berikutnya dihitung dari tanggal selesai.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Ditunda karena hujan atau kemarau | Isi alasan dan tanggal baru. |
| Lewat 7 hari tanpa kabar | Tandai terlambat dan tanyakan alasannya ke penggarap. |
| Pemilik tidak menjawab | Pengingat tetap dikirim ke penggarap dengan tulisan "belum disetujui". |
| Pekerjaan di luar jadwal | Boleh ditambah kapan saja. |
| Lahan istirahat atau berhenti | Istirahat hanya mengirim yang dipilih pemilik. Berhenti tidak mengirim apa pun. |

## Aturan

- Jadwal bawaan karet: pemupukan 182 hari, penyiangan 90, periksa hama 30, alat dan jalan 365.
- Jadwal bawaan sawit: pemupukan 182 hari, piringan 60, gawangan 90, pangkas pelepah 240, periksa hama 30, alat dan jalan 365.
- Penggarap dengan beberapa kebun melihat satu daftar pekerjaan yang diurutkan menurut tanggal, dengan nama kebun di setiap baris dan saringan per kebun.
- Foto pekerjaan hanya dari kamera aplikasi, dengan waktu dan lokasi. Foto dari luar kebun ditandai.
- Untuk pemupukan, penggarap mengisi jumlah yang ditebar dan memotret karung serta penebarannya.
- Untuk karet, "periksa hama" bulanan meminta foto bidang sadap beberapa pohon, supaya sadap yang terlalu dalam atau terlalu sering cepat terlihat.
- Dosis pupuk tidak pernah diisi otomatis.
- Pengingat penggarap memakai pemberitahuan lokal di HP.

## Data dan layar

- **Tabel:** `jadwal_kebun`, `kegiatan_kebun`
- **Layar:** Kalender kebun; Rincian pekerjaan; Atur jadwal

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | lahan karet baru | membuka kalender | 4 jadwal bawaan ada dan bisa diubah |
| K2 | pemupukan direncanakan 1 Juli dan selesai 10 Juli | menekan Selesai | jadwal berikutnya dihitung dari 10 Juli |
| K3 | mode pesawat | 3 hari sebelum jadwal | pengingat tetap muncul |
| K4 | pemupukan ditandai selesai tanpa foto | penggarap menekan Selesai | tidak bisa dikirim, kecuali memilih "tidak bisa memotret" dan mengisi alasan |

## Tasklist

- [x] **UC-21-T1** Buat hitungan jadwal dan status terlambat.
    - Tempat: `lib/fitur/kalender/domain/`
    - Selesai bila: uji selesai terlambat, ditunda, dilewati.
- [x] **UC-21-T2** Buat pengisian jadwal bawaan per komoditas.
    - Tempat: `lib/fitur/kalender/domain/`
    - Selesai bila: angka persis seperti di aturan.
- [x] **UC-21-T3** Buat pengingat lokal.
    - Tempat: `lib/inti/kabar/`
    - Selesai bila: pengingat lama dihapus saat jadwal berubah.
- [x] **UC-21-T4** Buat layar kalender, rincian, dan atur jadwal.
    - Tempat: `lib/fitur/kalender/ui/`
    - Selesai bila: penggarap tidak bisa mengubah jarak ulang; ada uji untuk pekerjaan dari dua kebun.
- [x] **UC-21-T5** Buat kabar persetujuan dua minggu sebelumnya.
    - Tempat: `supabase/functions/`
    - Selesai bila: satu kabar untuk satu pekerjaan.
- [x] **UC-21-T6** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: lahan lain tidak terbaca.
- [x] **UC-21-T7** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Jarak jadwal bawaan berasal dari rentang di rancangan. Tanggal pertama wajib dipilih pemilik, karena bergantung pada musim setempat.

- Android sebelumnya tidak pernah menampilkan pengingat karena penerimanya tidak terdaftar di `AndroidManifest.xml`. Pengingat kini juga mengikuti jadwal yang diubah pemilik dari HP lain. Belum dicoba di HP sungguhan.

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
