# UC-09: Kunci dan bagikan nota

**Tahap:** 1  
**Pelaku:** Pengepul, anggota  
**Prasyarat:** [UC-08](UC-08-catat-timbang.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Nota terkunci menjadi bukti bersama, dan anggota bisa menyatakan cocok atau menyanggahnya.

## Keadaan awal

- Ada nota draf dengan minimal satu timbangan.

## Alur utama

1. Pengepul memeriksa rincian nota.
2. Pengepul menekan Kunci. Nomor nota dibuat dan nilai panen masuk buku kas.
3. Pengepul menekan Bagikan. WA terbuka dengan gambar nota dan tautan.
4. Anggota membuka tautan tanpa memasang aplikasi.
5. Anggota melihat kg, potongan, harga, total, dan foto, lalu menekan Cocok atau Sanggah.
6. Tanggapan tampil di nota pengepul.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Anggota menyanggah | Minta alasan singkat. Nota ditandai "Disanggah" sampai ada tanggapan cocok atau nota koreksi. |
| Tautan dibuka sebelum nota terkirim | Halaman menulis "Nota belum terkirim, coba lagi nanti". |
| Tautan lebih dari 30 hari atau dimatikan | Halaman menulis tautan tidak berlaku. |
| Anggota tanpa HP | Gambar nota bisa dikirim ke nomor lain, atau nota ditunjukkan di layar. |
| Nota tanpa harga | Ikuti UC-12. |
| Pengepul tidak setuju dengan sanggahan | Pengepul membalas dengan penjelasan. Nota ditandai "Disanggah, sudah dijawab". Angka tidak berubah, dan kedua keterangan tersimpan. |
| Tautan lama dibuka setelah nota dikoreksi | Tampilkan "Nota ini sudah diganti" beserta nota penggantinya. Tanggapan Cocok pada nota lama tidak berlaku untuk nota baru. |
| WhatsApp tidak terpasang atau memakai WhatsApp Business | Buka menu berbagi bawaan HP. |

## Aturan

- Setelah terkunci, kolom nota, timbangan, dan potongan tidak bisa berubah, di HP maupun server.
- Mengunci dan menulis `nilai_panen` terjadi dalam satu transaksi.
- Halaman tautan tidak menampilkan utang, pembayaran, nomor telepon, atau nota lain.
- Gambar nota boleh memuat pembayaran, karena dikirim langsung ke anggota.
- Token tautan acak minimal 128 bit. Server hanya menyimpan hash.

## Data dan layar

- **Tabel:** `nota`, `buku_kas`, `tautan_nota`, `tanggapan_nota`
- **Layar:** Pemeriksaan nota; Nota terkunci; Halaman web nota

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | nota terkunci | mencoba mengubah timbangannya lewat repository atau SQL | ditolak |
| K2 | anggota punya utang Rp300.000 | tautan dibuka | utang itu tidak tampil dan tidak ada di balasan JSON |
| K3 | anggota menyanggah | pengepul membuka nota setelah sinkron | alasan sanggahan tampil |
| K4 | nota lama sudah dijawab Cocok, lalu dikoreksi | anggota membuka tautan lama | nota pengganti tampil dan belum punya tanggapan |

## Tasklist

- [x] **UC-09-T1** Buat aksi kunci nota: nomor, status, `nota_akar_id`, `nilai_panen`.
    - Tempat: `lib/fitur/nota/{domain,data}/`
    - Selesai bila: ada uji untuk gagal di tengah membatalkan semuanya; menekan dua kali hanya mengunci sekali.
- [x] **UC-09-T2** Buat trigger Postgres yang menolak perubahan nota terkunci dan buku kas.
    - Tempat: `supabase/migrations/`
    - Selesai bila: uji SQL untuk update dan delete.
- [x] **UC-09-T3** Buat tampilan nota dan gambar untuk dibagikan.
    - Tempat: `lib/fitur/nota/ui/`
    - Selesai bila: uji gambar: rincian potongan terbaca.
- [x] **UC-09-T4** Buat tautan dan pembuka WA.
    - Tempat: `lib/fitur/nota/domain/tautan.dart`
    - Selesai bila: token asli tidak tersimpan.
- [x] **UC-09-T5** Buat Edge Function `baca-nota` dan `tanggapi-nota` yang membalas JSON.
    - Tempat: `supabase/functions/`
    - Selesai bila: ada uji untuk sah, belum terkirim, mati, token salah; tidak ada kolom utang.
- [x] **UC-09-T6** Buat halaman web nota.
    - Tempat: `web_nota/`
    - Selesai bila: bekerja di 360 px, dengan tombol Cocok dan Sanggah.
- [x] **UC-09-T7** Tampilkan tanggapan di nota dan beranda.
    - Tempat: `lib/fitur/nota/ui/`
    - Selesai bila: uji widget belum, cocok, disanggah.
- [x] **UC-09-T8** Buat balasan sanggahan, halaman nota yang diganti, dan cadangan menu berbagi.
    - Tempat: `lib/fitur/nota/`, `web_nota/`, `supabase/functions/`
    - Selesai bila: uji balasan, dua koreksi berturut-turut, dan HP tanpa WhatsApp.
- [x] **UC-09-T9** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Halaman `web_nota/` direncanakan di Firebase Hosting paket tanpa biaya. Batasnya 10 GB simpanan dan 360 MB per hari. Penerbitan halaman menunggu persetujuan Bams.

- Mengikuti konvensi folder kode yang sudah ada di proyek (`lib/features/receipts/{domain,data,ui}/`), seluruh nama tabel, kolom, dan istilah bisnis tetap memakai bahasa Indonesia sesuai `docs/skema-data.md`.
- Seluruh `UC-09-T1` s.d. `UC-09-T9`, migrasi trigger/RLS (`supabase/migrations/20261229000004_uc09_receipt_immutability_and_rls.sql`), Edge Functions (`baca-nota`, `tanggapi-nota`), halaman `web_nota/nota.html`, dan pengujian (`flutter analyze` & `flutter test`) selesai dan bersih. Penerbitan `web_nota/` serta deploy ke Supabase menunggu persetujuan Bams.
