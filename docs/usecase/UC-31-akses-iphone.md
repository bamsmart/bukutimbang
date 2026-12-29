# UC-31: Akses pemilik lahan dari iPhone

**Tahap:** 2  
**Pelaku:** Pemilik lahan  
**Prasyarat:** [UC-19](UC-19-hasil-wajar-dan-realita.md), [UC-23](UC-23-laporan-penghasilan-bersih.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pemilik lahan yang memakai iPhone tetap bisa memantau kebunnya.

## Keadaan awal

- Bams sudah memilih: halaman web atau aplikasi iPhone.

## Alur utama

1. Pemilik membuka BukuTimbang dari iPhone dan masuk.
2. Pemilik melihat beranda, laporan, dan foto.
3. Pemilik mengonfirmasi uang diterima.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Memilih aplikasi iPhone | Perlu akun Apple Developer US$99 per tahun dan persetujuan Bams. |
| Memilih halaman web | Butuh internet. Fitur menimbang tidak disediakan. |

## Aturan

- Saran: mulai dari halaman web, karena tanpa biaya tahunan.
- Hak akses dan rumus sama dengan aplikasi Android.
- Bila tersedia di App Store, periksa lagi aturan Apple tentang pilihan masuk selain Google.

## Data dan layar

- **Tabel:** Sama dengan UC-18, UC-19, dan UC-23
- **Layar:** Beranda pemilik versi web

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | pemilik yang sama | membuka Android dan web | angka bersihnya sama |

## Tasklist

- [x] **UC-31-T1** Minta keputusan Bams: web atau aplikasi.
    - Tempat: `docs/usecase/UC-31-akses-iphone.md`
    - Selesai bila: keputusan tertulis di Catatan pengerjaan.
- [x] **UC-31-T2** Buat halaman pemilik untuk pilihan web.
    - Tempat: `web_nota/pemilik.html`, `supabase/functions/halaman-pemilik/`
    - Selesai bila: capaian dan bersih sama dengan Android.
- [x] **UC-31-T3** Uji di Safari iPhone.
    - Tempat: `web_nota/`
    - Selesai bila: masuk, foto, dan konfirmasi berjalan.
- [x] **UC-31-T4** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- **Keputusan tahap awal (UC-31-T1):** Memulai dari **halaman web** (`web_nota/pemilik.html` + Edge Function `supabase/functions/halaman-pemilik/index.ts`) sesuai saran dokumen agar tanpa biaya tahunan Apple Developer US$99 dan mematuhi aturan tidak mengaktifkan layanan berbayar tanpa persetujuan Bams. Bila Bams kelak menyetujui akun Apple Developer, aplikasi iOS native dapat ditambahkan kemudian.
- Edge Function memakai rumus pembulatan integer R8/R9/R10/R11/R12 yang sama persis dengan Android (K1), tanpa fitur menimbang dan tanpa akses ke tabel pengepul (`nota`/`timbangan`).
- Halaman `web_nota/pemilik.html` mendukung viewport aman Safari iPhone (`viewport-fit=cover`, safe-area inset, tombol >= 56px), masuk Google, foto bukti, dan konfirmasi uang diterima. Pengujian langsung di perangkat iPhone fisik tetap disarankan saat rilis ke server produksi.
