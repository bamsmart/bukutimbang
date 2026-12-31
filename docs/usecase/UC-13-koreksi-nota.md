# UC-13: Koreksi atau batalkan nota

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-09](UC-09-kunci-dan-bagikan-nota.md), [UC-11](UC-11-bayar-nota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Kesalahan bisa diperbaiki tanpa menghapus jejak atau uang yang sudah dibayar.

## Keadaan awal

- Nota berstatus terkunci atau harga menyusul.

## Alur utama

1. Pengepul membuka nota dan menekan Koreksi.
2. Pengepul mengisi alasan.
3. Aplikasi menyalin isi nota lama menjadi draf baru.
4. Pengepul memperbaiki angka, lalu mengunci.
5. Nota lama berstatus dibatalkan dan menunjuk ke nota baru.
6. Selisih kurang atau lebih bayar tampil.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Salah pilih anggota | Nota baru untuk anggota lain memakai akar baru. Uang yang sudah dibayar menjadi titipan anggota lama. |
| Hanya dibatalkan | Nota lama dibatalkan tanpa pengganti. Pembayarannya menjadi titipan. |
| Nota terhubung ke lahan | `nota_lahan` lama dibatalkan dan yang baru dibuat. Status bukti dihitung ulang. |
| Penyelesaian garapan sudah selesai | Tidak dibuka ulang. Selisih dicatat sebagai tambahan. |
| Harga atau timbangan salah, dan banyak nota terkena | Pilih nota yang terkena, isi satu alasan dan perbaikannya, lalu periksa daftarnya. Setiap nota tetap mendapat nota koreksi sendiri. Bila satu gagal, semuanya dibatalkan. |
| Nota yang sama dikoreksi dari dua HP | Koreksi yang sampai lebih dulu berlaku. Yang kedua masuk Perlu tindakan, supaya nilainya tidak tercatat dua kali. |
| Nota dibayar di satu HP dan dibatalkan di HP lain | Terima keduanya, karena uangnya memang sudah keluar. Pembayaran itu ditawarkan menjadi titipan. |

## Aturan

- Nota lama dibatalkan hanya saat nota pengganti dikunci, bukan saat draf dibuat.
- Baris `nilai_panen` dan `bagian_pemilik` lama dibalik dengan `pembalik`. Baris pembayaran tidak dibalik.
- Untuk anggota yang sama, `nota_akar_id` diteruskan supaya pembayaran terbaca di nota baru.
- Uang yang pindah ke titipan: tulis `pembalik` untuk baris bayarnya, lalu `titipan` dengan `sumber` yang sama. Potong utang cukup dibalik, sehingga utangnya kembali.
- Saat dikoreksi, laporan bulan asal nota ikut berubah dan diberi tanda "diperbarui".

## Data dan layar

- **Tabel:** `nota`, `buku_kas`, `nota_lahan`
- **Layar:** Koreksi nota; Riwayat nota: lama dan baru berdampingan

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | nota Rp1.330.000 sudah lunas | dikoreksi menjadi Rp1.300.000 | nota baru lebih bayar Rp30.000 |
| K2 | nota dikoreksi | membuka nota lama | masih terbaca dengan tanda dibatalkan |
| K3 | salah anggota dan sudah dibayar | dikoreksi | anggota lama punya titipan dan anggota baru belum dibayar |
| K4 | 8 nota memakai harga yang salah | dikoreksi bersama | ada 8 nota koreksi dan selisih tiap nota tampil |
| K5 | nota yang sama dikoreksi dari dua HP tanpa sinyal | keduanya terkirim | hanya satu koreksi yang berlaku |

## Tasklist

- [x] **UC-13-T1** Buat aksi koreksi dan batal dalam satu transaksi.
    - Tempat: `lib/fitur/nota/domain/koreksi.dart`
    - Selesai bila: uji saldo untuk anggota sama, anggota lain, dan batal saja.
- [x] **UC-13-T2** Buat layar koreksi dengan alasan wajib.
    - Tempat: `lib/fitur/nota/ui/`
    - Selesai bila: uji widget: tanpa alasan tidak bisa lanjut.
- [x] **UC-13-T3** Tampilkan rantai nota lama dan baru.
    - Tempat: `lib/fitur/nota/ui/`
    - Selesai bila: uji dua koreksi berturut-turut.
- [x] **UC-13-T4** Perbarui `nota_lahan` yang terkait.
    - Tempat: `lib/fitur/lahan/data/`
    - Selesai bila: dikerjakan setelah UC-16; uji: nota lama tidak lagi dihitung.
- [x] **UC-13-T5** Buat koreksi untuk banyak nota.
    - Tempat: `lib/fitur/nota/`
    - Selesai bila: uji ganti harga dan ganti berat; semuanya berada dalam satu transaksi.
- [x] **UC-13-T6** Jaga satu nota hanya punya satu koreksi, dan tangani pembayaran ke nota yang dibatalkan.
    - Tempat: `supabase/migrations/`, `lib/fitur/nota/`
    - Selesai bila: uji SQL dua koreksi; uji bayar dan batal dari dua `kode_hp`.
- [ ] **UC-13-T7** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- UC-13-T1, T2, T3, T4, T5, T6 serta seluruh uji K1–K5 selesai (`flutter analyze` & `flutter test` bersih).
- UC-13-T4 selesai bersama ENH-03 (`PlotReceiptRepository.cancelPlotReceiptsForReceiptInTx`, `recreatePlotLinksForCorrectionInTx`, dan `finalizePendingPlotReceiptsForReceiptInTx` + uji di `test/enhancement_sanitation_test.dart`).
- UC-13-T7 tinggal pemeriksaan akhir seluruh use case.
- Layar koreksi sekarang bisa mengganti anggota, berat tiap timbangan, dan harga sekaligus (`correctReceipt`). Potongan persen dihitung ulang dari berat baru, dan nota lama dibatalkan dalam transaksi yang sama.
- Pembayaran yang tertinggal di nota batal tampil di layar Bayar ganda dan bisa dijadikan titipan anggota.
