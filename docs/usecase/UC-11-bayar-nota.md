# UC-11: Bayar nota

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-09](UC-09-kunci-dan-bagikan-nota.md), [UC-10](UC-10-utang-dan-cicilan.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Nota dibayar penuh atau sebagian, dengan potong utang yang tidak menyentuh hak pemilik lahan.

## Keadaan awal

- Nota terkunci dan belum lunas.

## Alur utama

1. Pengepul membuka nota dan menekan Bayar.
2. Aplikasi menampilkan sisa tagihan, saldo utang, dan titipan.
3. Pengepul mengisi potong utang. Batasnya dihitung otomatis.
4. Pengepul mengisi uang tunai atau transfer.
5. Pengepul menekan Simpan dan status bayar berubah sendiri.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Membayar lebih | Tanya: jadikan titipan atau utang anggota. |
| Uang dibulatkan | Catat di baris pembulatan sendiri. Batas pembulatan Rp1.000. |
| Ada titipan | Tawarkan untuk dipakai. |
| Dua HP membayar nota yang sama tanpa sinyal | Simpan keduanya, tandai "mungkin dibayar dua kali", dan minta pemilik bisnis memutuskan. |
| Diterima orang lain | Catat nama penerima di `catatan`. |
| Anggota dibayar sekaligus untuk beberapa nota | Pilih beberapa nota, lalu isi satu jumlah. Uang dibagi mulai dari nota terlama. Semua barisnya memakai `kelompok_bayar_id` yang sama. |
| Pembayaran salah catat, salah orang, atau transfernya gagal | Tekan Batalkan pembayaran dan isi alasan. Semua baris dari satu pembayaran dibalik bersama, termasuk potong utangnya. |

## Aturan

- Batas potong utang mengikuti R6. Pada nota lahan bagi hasil, batasnya bagian penggarap.
- Status bayar mengikuti R7 dan tidak disimpan.
- Semua baris satu pembayaran ditulis dalam satu transaksi.
- Dugaan bayar ganda: `sisa` di bawah 0 dan ada pembayaran dari dua `kode_hp` berbeda.
- Satu pembayaran hanya bisa dibatalkan sekali, dan baris lamanya tetap terlihat.

## Data dan layar

- **Tabel:** `buku_kas`
- **Layar:** Bayar nota; Mungkin dibayar dua kali

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | nota Rp1.330.000 dan utang Rp300.000 | potong penuh dan sisanya tunai | tunai Rp1.030.000, utang 0, lunas |
| K2 | nota lahan bagi dua dengan utang Rp1.000.000 | membuka Bayar | potong utang paling besar Rp665.000 |
| K3 | tagihan Rp1.000.000 | membayar Rp1.100.000 dan memilih titipan | lunas dan titipan Rp100.000 |
| K4 | nota Rp500.000 dan Rp700.000 belum dibayar | membayar Rp1.000.000 untuk keduanya | nota pertama lunas dan nota kedua sisa Rp200.000 |
| K5 | pembayaran tunai Rp1.030.000 dan potong utang Rp300.000 | dibatalkan | nota kembali belum dibayar dan utang naik lagi Rp300.000 |

## Tasklist

- [x] **UC-11-T1** Buat `HitungBayar` untuk R6 dan R7.
    - Tempat: `lib/fitur/bayar/domain/`
    - Selesai bila: `R6_batas_potong_utang` di contoh hitungan lulus.
- [x] **UC-11-T2** Buat aksi bayar: tunai, potong utang, titipan, pembulatan, kelebihan.
    - Tempat: `lib/fitur/bayar/domain/`, `data/`
    - Selesai bila: uji saldo akhir untuk tiap kombinasi.
- [x] **UC-11-T3** Buat layar Bayar.
    - Tempat: `lib/fitur/bayar/ui/`
    - Selesai bila: uji widget: tidak bisa melewati batas.
- [x] **UC-11-T4** Buat pendeteksi dan penyelesaian bayar ganda.
    - Tempat: `lib/fitur/bayar/domain/`
    - Selesai bila: uji dua `kode_hp`; pilihan "memang dibayar dua kali" menjadi titipan, "tercatat dua kali" menjadi pembalik.
- [x] **UC-11-T5** Buat pembayaran untuk beberapa nota.
    - Tempat: `lib/fitur/bayar/`
    - Selesai bila: uji penuh, sebagian, dan ada nota lahan bagi hasil; batas R6 dihitung per nota.
- [x] **UC-11-T6** Buat pembatalan pembayaran.
    - Tempat: `lib/fitur/bayar/`
    - Selesai bila: uji satu nota, beberapa nota, dan mencoba membatalkan dua kali.
- [x] **UC-11-T7** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Selesai diimplementasikan di `lib/features/payments/` dan disambungkan ke `ReceiptReviewScreen` serta `router.dart` (`flutter analyze` & `flutter test` bersih).
