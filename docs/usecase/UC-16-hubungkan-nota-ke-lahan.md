# UC-16: Pindai kode dan hubungkan nota ke lahan

**Tahap:** 1  
**Pelaku:** Pengepul, penggarap, pemilik lahan  
**Prasyarat:** [UC-09](UC-09-kunci-dan-bagikan-nota.md), [UC-15](UC-15-daftarkan-lahan.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Nota dari pengepul BukuTimbang masuk otomatis ke riwayat kebun sebagai bukti terkuat.

## Keadaan awal

- Penggarap punya kode lahan aktif.

## Alur utama

1. Penggarap menampilkan kode QR lahannya.
2. Pengepul memindai kode saat menimbang, sebelum nota dikunci.
3. Aplikasi menampilkan nama kebun dan batas potong utang.
4. Setelah nota dikunci, `nota_lahan` dibuat dengan label "Dari pengepul".
5. Pemilik dan penggarap mendapat kabar.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Satu setoran dari dua lahan | Pindai kedua kode, lalu isi kg tiap lahan. Jumlahnya harus sama dengan total netto. |
| Komoditas berbeda | Tolak hubungan ke lahan dan jelaskan. Nota tetap bisa dibuat. |
| Kode lama atau lahan berhenti | Tolak. Bila baru diketahui setelah tersambung, `nota_lahan` masuk Perlu tindakan dan nota pengepul tetap sah. |
| Pengepul juga pemilik atau penggarap lahan itu | Isi `pihak_sama` = 1 dan tampilkan label "Pihak yang sama". |
| Bukan panen dari lahan itu | Penggarap menolak. Nota tidak dihitung sampai dijelaskan. |
| Anggota tercatat menggarap lahan, tetapi kode tidak dipindai | Sebelum nota dikunci, tanyakan "Dari kebun mana?". Pilihannya: pindai kode atau "bukan dari kebun bagi hasil". Jawaban disimpan di HP pengepul dan tidak dikirim ke pemilik lahan. |
| Kamera tidak tersedia | Kode bisa diketik. |
| Lupa memindai, dan nota sudah dikunci | Pengepul membuka nota dan menekan Hubungkan ke kebun. Kg, harga, dan total tidak berubah. `nota_lahan` diberi label "dihubungkan susulan". |
| Utang sudah dipotong melebihi bagian penggarap sebelum nota dihubungkan | Pembayaran lama tidak diubah. Bagian pemilik tetap dihitung penuh, dan pengepul serta penggarap diberi tahu. |

## Aturan

- QR memuat kode, id lahan, id garapan, komoditas, bagian pemilik, dan tanda tangan server. Isinya bisa diperiksa tanpa sinyal.
- Pengepul hanya melihat nama kebun dan batas potong utang, bukan persentase atau riwayat lahan.
- Pembagian ke beberapa lahan mengikuti R5, bagi hasil mengikuti R4.
- `bagian_pemilik` di `buku_kas` ditulis saat `nota_lahan` punya nilai.
- Bila aturan di QR sudah usang, server memakai aturan yang benar dan memberi tanda ke semua pihak.

## Data dan layar

- **Tabel:** `nota_lahan`, `kode_lahan`, `buku_kas`, `pemeriksaan`
- **Layar:** Kode QR lahan; Pindai lahan; Bagi kg per lahan

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | nota Rp1.330.000 dan bagi dua | kode dipindai lalu nota dikunci | bagian pemilik dan penggarap masing-masing Rp665.000 |
| K2 | lahan karet dipindai di bisnis sawit | setelah dipindai | hubungan ditolak dan nota tetap bisa dikunci |
| K3 | 60 kg dan 35 kg dari dua lahan | nota Rp1.330.000 dikunci | nilainya Rp840.000 dan Rp490.000 |
| K4 | nota Rp1.330.000 sudah lunas | dihubungkan susulan ke kebun bagi dua | bagian pemilik Rp665.000 dan pembayaran lama tidak berubah |

## Tasklist

- [ ] **UC-16-T1** Buat isi QR bertanda tangan dan pemeriksanya.
    - Tempat: `supabase/functions/terbitkan-kode/`, `lib/fitur/lahan/domain/`
    - Selesai bila: ada uji untuk kode yang diubah ditolak tanpa sinyal; kunci pribadi hanya di server.
- [ ] **UC-16-T2** Buat layar QR dan pemindai.
    - Tempat: `lib/fitur/lahan/ui/`, `lib/fitur/timbang/ui/`
    - Selesai bila: ada pilihan mengetik kode; anggota yang pernah terhubung ke lahan memunculkan pertanyaan asal panen.
- [ ] **UC-16-T3** Buat pembagian nota ke lahan.
    - Tempat: `lib/fitur/lahan/domain/`
    - Selesai bila: `R5_dua_lahan` lulus.
- [ ] **UC-16-T4** Tulis `nota_lahan` dan `bagian_pemilik` saat mengunci nota.
    - Tempat: `lib/fitur/nota/domain/`, `lib/fitur/lahan/data/`
    - Selesai bila: satu transaksi dengan UC-09.
- [ ] **UC-16-T5** Buat layar menolak nota untuk penggarap.
    - Tempat: `lib/fitur/kebun/ui/`
    - Selesai bila: nota yang ditolak tidak masuk hitungan.
- [ ] **UC-16-T6** Buat pemeriksaan kode, komoditas, dan aturan di server.
    - Tempat: `supabase/migrations/`
    - Selesai bila: uji kode mati, garapan berhenti, aturan usang.
- [ ] **UC-16-T7** Buat Hubungkan ke kebun untuk nota yang sudah dikunci.
    - Tempat: `lib/fitur/nota/`, `lib/fitur/lahan/data/`
    - Selesai bila: uji nota lunas, nota dengan potong utang, dan nota yang sudah dibatalkan.
- [ ] **UC-16-T8** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Kunci publik untuk memeriksa QR ikut di aplikasi. Bagian pemilik yang tersimpan di QR bisa dibaca orang yang membongkar isinya, walau tidak ditampilkan di layar.

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
