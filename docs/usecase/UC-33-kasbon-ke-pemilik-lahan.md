# UC-33: Kasbon penggarap ke pemilik lahan

**Tahap:** 1  
**Pelaku:** Penggarap, pemilik lahan  
**Prasyarat:** [UC-15](UC-15-daftarkan-lahan.md), [UC-18](UC-18-periksa-laporan-dan-uang.md), [UC-22](UC-22-biaya-kebun.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Penggarap yang butuh uang bisa meminta dengan terbuka, dan sisa kasbonnya sama di HP kedua pihak.

## Keadaan awal

- Garapan aktif.

## Alur utama

1. Penggarap membuka Kasbon, memilih kebunnya, lalu mengisi jumlah, keperluan, dan rencana cicilan.
2. Pemilik mendapat kabar. Layarnya menampilkan sisa kasbon, batas kasbon, dan rata-rata bagian penggarap 3 bulan terakhir.
3. Pemilik menekan Setujui, Setujui sebagian, atau Tolak dengan alasan.
4. Pemilik menyerahkan uang, lalu menekan "Sudah diserahkan". Bukti transfer dan foto kesepakatan boleh dilampirkan bila ada.
5. Penggarap menekan "Uang diterima". Baru pada saat itu sisa kasbon bertambah.
6. Saat menyetor bagian pemilik, aplikasi menawarkan cicilan. Penggarap boleh mengubah jumlahnya.
7. Pemilik mengonfirmasi uang. Bagian pemilik dan cicilan tercatat terpisah, lalu sisa kasbon turun.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Pemilik tidak menjawab | Ingatkan pada hari ke-2. Setelah 7 hari permintaan ditutup dan boleh diajukan lagi. |
| Permintaan melewati batas kasbon | Tetap boleh diajukan, dengan tanda "melewati batas". Pemilik yang memutuskan. |
| Pemilik berkata sudah menyerahkan, penggarap berkata belum menerima | Status "berselisih". Sisa kasbon belum bertambah, dan kedua keterangan disimpan. |
| Pemilik memberi kasbon tanpa permintaan | Pemilik mencatatnya. Penggarap tetap harus menekan "Uang diterima". |
| Kasbon lama sebelum memakai aplikasi | Isi sebagai saldo awal dengan foto catatan lama. Berlaku setelah penggarap menyetujui. |
| Hasil bulan itu kecil | Cicilan yang ditawarkan tidak melebihi bagian penggarap. Penggarap boleh mengisi 0 dan memberi tahu alasannya. |
| Cicilan dibayar tunai di luar setoran | Buat setoran khusus cicilan, tanpa nota. Pemilik mengonfirmasinya. |
| Bagian pemilik dibayar langsung oleh pengepul | Cicilan dikirim penggarap sendiri. Pengepul tidak melihat kasbon ini dan tidak memotongnya. |
| Penggarap juga berutang ke pengepul | Kedua saldo terpisah. Pemilik tidak melihat utang ke pengepul, begitu juga sebaliknya. |
| Pemilik ingin menghapus kasbon | Tekan Anggap lunas dan isi alasan. Tulis `bayar_pinjaman` dengan `sumber` bukan_uang. |
| Ada kesepakatan di kertas atau di chat WA | Lampirkan fotonya, dari kamera atau galeri. Kedua pihak bisa melihatnya. Boleh ditambahkan belakangan. |
| Foto kesepakatan berbeda dengan angka yang dicatat | Angka tidak berubah sendiri. Pihak yang melihat perbedaannya menekan Tanyakan, lalu catatan dibatalkan dan dibuat ulang bila memang salah. |
| Salah catat | Batalkan dengan pembalik dan alasan. |
| Penggarap tanpa akun | Pemilik mencatat dengan foto tanda terima kertas. Labelnya "di kertas". |
| Penggarap berhenti | Sisa kasbon masuk penyelesaian akhir di UC-24. Kasbon baru tidak bisa diajukan. |

## Aturan

- Sisa kasbon = jumlah `efek_pinjam` per garapan. Tidak disimpan sebagai angka tersendiri.
- Tidak ada bunga, denda, atau biaya administrasi.
- Tawaran cicilan mengikuti R17. **Tidak ada potongan otomatis**, dan bagian penggarap tidak boleh ditahan tanpa persetujuannya.
- Batas kasbon diisi pemilik di `garapan.batas_kasbon`. Kosong berarti tanpa batas. Penggarap melihat batas itu.
- Uang yang diterima dibagi menurut isian: `jumlah` − `untuk_pinjaman` ke bagian pemilik, dan `untuk_pinjaman` ke kasbon. Kasbon tidak pernah mengurangi bagian pemilik di laporan penghasilan.
- Foto kesepakatan tidak wajib. Tanpa foto, tulis "tanpa foto kesepakatan" sebagai keterangan biasa, bukan tanda merah.
- Foto yang sudah terkirim tidak bisa diganti atau dihapus setelah uang diterima. Foto baru ditambahkan di sampingnya, lengkap dengan nama pengirim dan waktunya.
- Ingatkan sebelum memotret: jangan menyertakan KTP bila tidak perlu.
- Kasbon bukan biaya kebun dan tidak masuk penghasilan bersih. Tampilkan sebagai "uang yang masih dipinjam".
- Mengajukan atau punya kasbon tidak mengurangi poin di UC-32.
- Isi kabar di layar kunci tidak memuat jumlah uang.
- Kata di layar: "kasbon". Kolom data memakai `pinjaman`.

## Data dan layar

- **Tabel:** `kasbon`, `foto_kesepakatan`, `buku_kas`, `setoran`, `garapan`
- **Layar:** Kasbon penggarap; Ajukan kasbon; Permintaan kasbon; Riwayat kasbon

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | penggarap mengajukan Rp500.000 dan pemilik menyetujui Rp300.000 | penggarap menekan Uang diterima | sisa kasbon Rp300.000 di kedua HP |
| K2 | pemilik sudah menekan Sudah diserahkan, penggarap belum menjawab | membuka saldo | sisa kasbon belum bertambah |
| K3 | bagian pemilik Rp665.000, cicilan Rp100.000, setoran Rp765.000 | pemilik mengonfirmasi | nota terverifikasi dan sisa kasbon turun Rp100.000 |
| K4 | cicilan Rp200.000, sisa Rp500.000, bagian penggarap Rp120.000 | membuka setoran | cicilan yang ditawarkan Rp120.000 |
| K5 | sisa kasbon Rp300.000 dan setoran cicilan Rp350.000 | mengirim | ditolak, dan paling besar Rp300.000 |
| K6 | penggarap punya kasbon di dua kebun dengan pemilik berbeda | pemilik pertama membuka kasbon | hanya kasbon kebunnya yang tampil |
| K7 | mode pesawat | penggarap mengajukan kasbon | tersimpan dan terkirim saat ada sinyal |
| K8 | permintaan tidak dijawab 7 hari | pemeriksaan harian berjalan | permintaan ditutup dan saldo tidak berubah |
| K9 | kasbon tanpa foto kesepakatan | menekan Sudah diserahkan | tetap bisa disimpan |
| K10 | foto kesepakatan ditambahkan setelah uang diterima | penggarap membuka kasbon | foto lama dan foto baru tampil beserta pengirim dan waktunya |

## Tasklist

- [x] **UC-33-T1** Buat perpindahan status kasbon dan `TawaranCicilan` untuk R17.
    - Tempat: `lib/fitur/kasbon/domain/`
    - Selesai bila: `R17_tawaran_cicilan` lulus; uji semua perpindahan yang sah dan yang ditolak.
- [x] **UC-33-T2** Buat repository, saldo, dan baris buku kas.
    - Tempat: `lib/fitur/kasbon/data/`
    - Selesai bila: `pinjaman` hanya ditulis setelah uang diterima, dalam satu transaksi dengan status kasbon.
- [x] **UC-33-T3** Buat layar ajukan, jawab, serahkan, dan terima.
    - Tempat: `lib/fitur/kasbon/ui/`
    - Selesai bila: penggarap tidak bisa menyetujui permintaannya sendiri.
- [x] **UC-33-T4** Tambahkan cicilan ke setoran dan konfirmasinya.
    - Tempat: `lib/fitur/setoran/`
    - Selesai bila: uji setoran bagian saja, cicilan saja, dan keduanya; pembatalan konfirmasi membalik keduanya.
- [x] **UC-33-T5** Buat saldo awal, anggap lunas, dan tanda terima kertas.
    - Tempat: `lib/fitur/kasbon/`
    - Selesai bila: saldo awal tanpa persetujuan penggarap tidak masuk saldo.
- [x] **UC-33-T6** Tulis aturan baris, aturan sinkron, kabar, dan penutupan setelah 7 hari.
    - Tempat: `supabase/migrations/`, `supabase/functions/`, `powersync/`
    - Selesai bila: pengepul dan pemilik kebun lain tidak menerima baris kasbon ini.
- [x] **UC-33-T7** Buat lampiran foto kesepakatan yang juga dipakai UC-10 dan UC-34.
    - Tempat: `lib/inti/foto/`, `lib/fitur/kasbon/ui/`, `supabase/migrations/`
    - Selesai bila: uji tanpa foto, foto dari galeri, foto susulan, dan foto yang belum terkirim; pihak lain tidak bisa membukanya.
- [x] **UC-33-T8** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Batas 2 hari dan 7 hari adalah usulan untuk memulai.

- Konstanta batas 2 hari / 7 hari dan rata-rata 3 bulan disimpan di `KasbonConfig` (`lib/features/kasbon/domain/kasbon_models.dart`).
- Seluruh alur kasbon kebun (R17, mesin status + penjaga peran, transaksi tunggal `diterima` + `pinjaman`, cicilan pada setoran & pembalik ganda, saldo awal, anggap lunas `bukan_uang`, tanda terima kertas, foto kesepakatan append-only + pengingat KTP, RLS + PowerSync sync rules, dan Edge Function harian `cek-kasbon`) selesai dan lulus seluruh uji (K1–K10 + `R17_tawaran_cicilan`).
- Pemilik bisa mencatat uang yang baru diserahkan, kasbon lama dengan foto catatannya, dan tanda terima kertas untuk penggarap tanpa akun. Kasbon yang salah catat dibatalkan dengan pembalik dan alasan.
- Permintaan yang tidak dijawab ditutup oleh Edge Function `cek-kasbon`, jadi `expireStaleRequests` tidak perlu tombol.
