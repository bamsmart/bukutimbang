# UC-25: Halaman anggota lengkap

**Tahap:** 2  
**Pelaku:** Anggota  
**Prasyarat:** [UC-09](UC-09-kunci-dan-bagikan-nota.md), [UC-10](UC-10-utang-dan-cicilan.md), [UC-11](UC-11-bayar-nota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Anggota melihat riwayat, utang, dan hasil timbang yang sedang berlangsung di semua pengepulnya.

## Keadaan awal

- Anggota sudah menerima undangan dan masuk.

## Alur utama

1. Anggota membuka halaman web dan masuk dengan Google.
2. Beranda menampilkan nota terakhir, uang yang belum dibayar, dan sisa utang.
3. Saat pengepul menimbang dan HP-nya bersinyal, angka tampil langsung.
4. Anggota membuka riwayat sebagai grafik per periode dan per pengepul.
5. Anggota membuka utang: yang sudah dibayar, sisa, dan jatuh tempo.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| HP pengepul tanpa sinyal | Tulis kapan data terakhir diterima. |
| Anggota di beberapa bisnis | Pisahkan per pengepul dan sediakan total. |

## Aturan

- Anggota hanya membaca data miliknya. Mengajukan kasbon ada di [UC-34](UC-34-kasbon-ke-pengepul.md).
- Setiap pembayaran mengirim kabar dengan sisa utang terbaru.
- Nota draf ditandai "sedang ditimbang" dan belum dianggap sah.

## Data dan layar

- **Tabel:** `nota`, `timbangan`, `buku_kas`, `anggota`
- **Layar:** Beranda anggota; Riwayat; Utang

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | anggota A dan B di bisnis yang sama | A membuka halaman | data B tidak ada di balasan server |
| K2 | cicilan Rp200.000 dicatat | A membuka utang | riwayat dan sisa berubah |

## Tasklist

- [x] **UC-25-T1** Tulis aturan baris untuk peran anggota.
    - Tempat: `supabase/migrations/`
    - Selesai bila: uji dua anggota dan dua bisnis.
- [x] **UC-25-T2** Buat beranda dan riwayat dengan grafik.
    - Tempat: `web_nota/`
    - Selesai bila: berfungsi di 360 px.
- [x] **UC-25-T3** Buat hasil timbang langsung lewat Supabase Realtime.
    - Tempat: `web_nota/`, `supabase/`
    - Selesai bila: menampilkan waktu data terakhir.
- [x] **UC-25-T4** Buat halaman utang dan kabar pembayaran.
    - Tempat: `web_nota/`, `supabase/functions/`
    - Selesai bila: saldo sama dengan aplikasi pengepul.
- [x] **UC-25-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
