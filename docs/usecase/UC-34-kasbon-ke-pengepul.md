# UC-34: Anggota mengajukan kasbon ke pengepul

**Tahap:** 2  
**Pelaku:** Anggota (termasuk penggarap), pengepul  
**Prasyarat:** [UC-10](UC-10-utang-dan-cicilan.md), [UC-11](UC-11-bayar-nota.md), [UC-25](UC-25-halaman-anggota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Anggota meminta kasbon tanpa harus datang, dan pengepul menjawabnya dengan melihat saldo yang benar.

## Keadaan awal

- Anggota berstatus aktif dan sudah masuk ke halaman anggota.

## Alur utama

1. Anggota memilih pengepul, lalu mengisi jumlah, keperluan, dan kapan akan dibayar.
2. Pengepul mendapat kabar. Layarnya menampilkan sisa utang, jatuh tempo, dan nilai nota 3 bulan terakhir.
3. Pengepul menyetujui, menyetujui sebagian, atau menolak dengan alasan.
4. Pengepul menyerahkan uang dan menekan "Sudah diserahkan". Foto kesepakatan boleh dilampirkan bila ada.
5. Anggota menekan "Uang diterima". Utang baru tercatat.
6. Pembayaran memakai cicilan tunai di UC-10 atau potong utang di UC-11.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Pengepul tidak menjawab | Ingatkan pada hari ke-2, lalu tutup setelah 7 hari. |
| Utang sedang dipersoalkan atau dibekukan | Permintaan baru tidak bisa dikirim. Tampilkan alasannya. |
| Anggota tidak punya akun atau HP | Pengepul mencatat langsung lewat UC-10, seperti di tahap 1. |
| Anggota berkata uang belum diterima | Status "berselisih". Utang belum bertambah. |
| Anggota juga penggarap | Utang ini urusan pribadinya. Pemilik lahan tidak melihatnya, dan potongannya mengikuti R6. |
| Anggota punya beberapa pengepul | Permintaan dan saldo terpisah untuk tiap pengepul. |

## Aturan

- Permintaan hanya dari akun yang sudah masuk, bukan dari tautan nota, karena tautan bisa diteruskan ke orang lain.
- Tidak ada bunga atau denda. Persetujuan selalu dari pengepul.
- Pengepul tidak boleh mewajibkan anggota menjual kepadanya lewat aplikasi. Jangan membuat isian syarat seperti itu.
- Statusnya sama dengan UC-33, begitu juga aturan foto kesepakatannya.

## Data dan layar

- **Tabel:** `kasbon`, `foto_kesepakatan`, `buku_kas`, `anggota`
- **Layar:** Ajukan kasbon di halaman anggota; Permintaan kasbon di aplikasi pengepul

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | diajukan Rp1.000.000, disetujui Rp600.000, uang diterima | membuka utang | utang bertambah Rp600.000 |
| K2 | utang dipersoalkan | anggota menekan Ajukan | tidak bisa dikirim dan alasannya tampil |
| K3 | tautan nota dibuka tanpa masuk | mencari tombol Ajukan | tombolnya tidak ada |

## Tasklist

- [ ] **UC-34-T1** Buat permintaan dan jawaban di aplikasi pengepul.
    - Tempat: `lib/fitur/utang/`
    - Selesai bila: `utang_baru` hanya ditulis setelah anggota menerima uangnya.
- [ ] **UC-34-T2** Buat layar Ajukan kasbon di halaman anggota.
    - Tempat: `web_nota/`
    - Selesai bila: berfungsi di 360 px dan hanya untuk akun yang sudah masuk.
- [ ] **UC-34-T3** Tulis aturan baris, kabar, dan penutupan setelah 7 hari.
    - Tempat: `supabase/migrations/`, `supabase/functions/`
    - Selesai bila: anggota lain dan pemilik lahan tidak bisa membacanya.
- [ ] **UC-34-T4** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
