# UC-29: Pembenaran nota oleh pengepul luar

**Tahap:** 2  
**Pelaku:** Pemilik lahan, pengepul luar  
**Prasyarat:** [UC-18](UC-18-periksa-laporan-dan-uang.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengepul yang tidak memakai aplikasi bisa membenarkan nota kertasnya.

## Keadaan awal

- Ada `nota_luar` dengan nomor WA pengepul.

## Alur utama

1. Pemilik menghubungi nomor pengepul sekali dan menandainya "sudah saya hubungi".
2. Pemilik menekan Minta pembenaran. WA terbuka dari HP pemilik.
3. Pengepul membuka tautan, melihat foto dan angka, lalu menekan Benar atau Salah.
4. Label berubah menjadi "Dibenarkan pengepul" bila benar.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Pengepul menekan Salah | Minta angka yang benar dan buat tanda pemeriksaan. |
| Nomor belum dihubungi | Tombol Minta pembenaran mati. |
| Tidak dijawab | Label tetap "Dicatat sendiri". |

## Aturan

- Penggarap tidak pernah menerima atau melihat tautannya.
- Nomor yang dimintai pembenaran selalu ditampilkan kepada pemilik.
- Aplikasi tidak bisa memastikan siapa yang menekan tombol. Tulis keterangan ini di layar pemilik.
- Tautan berlaku 7 hari dan sekali pakai.

## Data dan layar

- **Tabel:** `nota_luar`, `nota_lahan`, `pemeriksaan`
- **Layar:** Nomor pengepul; Minta pembenaran; Halaman web pembenaran

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | pengepul menekan Benar | pemilik membuka laporan | label berubah menjadi "Dibenarkan pengepul" |
| K2 | penggarap membuka laporan | mencari tautan | tautan tidak tersedia |

## Tasklist

- [x] **UC-29-T1** Buat daftar nomor pengepul yang disetujui pemilik.
    - Tempat: `lib/features/verification/`
    - Selesai bila: penggarap tidak bisa menyetujui nomor.
- [x] **UC-29-T2** Buat Edge Function dan halaman web.
    - Tempat: `supabase/functions/`, `web_nota/`
    - Selesai bila: uji sah, mati, dan dipakai dua kali.
- [x] **UC-29-T3** Perbarui label dan pemeriksaan.
    - Tempat: `lib/features/verification/domain/`
    - Selesai bila: uji Benar dan Salah.
- [x] **UC-29-T4** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Nomor pengepul yang disetujui pemilik disimpan di `riwayat_perubahan` (`tabel = 'nota_luar'`, `kolom = 'nomor_pengepul_disetujui'`) dengan penjagaan pemilik di repository lokal dan trigger Postgres `trg_cek_setuju_nomor_pengepul_pemilik`.
- Tabel `tautan_pembenaran` bersifat khusus server dengan RLS ketat khusus pemilik (`adalah_pemilik_lahan`) dan tidak dimasukkan ke aturan sinkron PowerSync sehingga penggarap tidak pernah menerima atau melihat tautannya (K2).
- Edge Function `supabase/functions/pembenaran-nota-luar/index.ts` dan halaman statis `web_nota/pembenaran.html` menangani tautan berlaku 7 hari, sekali pakai (atomik), pembatalan (`dimatikan_pada`), jawaban Benar (`label_sumber = 'dibenarkan_pengepul'`, K1), serta jawaban Salah (`pemeriksaan` dengan `jenis = 'sanggahan_pengepul_luar'`).
