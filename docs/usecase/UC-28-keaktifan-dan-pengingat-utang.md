# UC-28: Keaktifan anggota dan pengingat utang

**Tahap:** 2  
**Pelaku:** Pengepul, anggota  
**Prasyarat:** [UC-10](UC-10-utang-dan-cicilan.md), [UC-14](UC-14-rekap-dan-grafik.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pengepul melihat siapa yang rutin menyetor dan utang mana yang segera jatuh tempo.

## Keadaan awal

- Ada riwayat sesi dan utang.

## Alur utama

1. Pengepul membuka Keaktifan dan melihat, misalnya, "12 dari 15 kali timbang" dalam setahun.
2. Pengepul membuka utang yang jatuh tempo dalam 7 hari atau sudah lewat.
3. Pengepul menekan Ingatkan, lalu WA terbuka dengan pesan siap kirim.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Anggota baru | Hitung hanya sesi sejak ia terdaftar. |
| Utang dipersoalkan | Tidak ada tombol Ingatkan. |

## Aturan

- Keaktifan = jumlah sesi yang memuat nota sah anggota itu dibagi semua sesi yang ditutup di bisnis itu.
- Cicilan mengurangi utang yang jatuh tempo paling awal lebih dulu.
- Pesan dikirim pengepul sendiri. Tidak ada kiriman otomatis berbayar.

## Data dan layar

- **Tabel:** `sesi_timbang`, `nota`, `buku_kas`
- **Layar:** Keaktifan; Jatuh tempo

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | 15 sesi dan anggota hadir di 12 | membuka Keaktifan | 12 dari 15 |
| K2 | dua utang dan satu cicilan | membuka Jatuh tempo | utang tertua berkurang lebih dulu |

## Tasklist

- [ ] **UC-28-T1** Buat hitungan keaktifan.
    - Tempat: `lib/fitur/keaktifan/domain/`
    - Selesai bila: uji anggota baru dan nota batal.
- [ ] **UC-28-T2** Buat pembagian cicilan ke utang tertua.
    - Tempat: `lib/fitur/utang/domain/`
    - Selesai bila: uji lunas sebagian dan penuh.
- [ ] **UC-28-T3** Buat layar dan pesan WA.
    - Tempat: `lib/fitur/keaktifan/ui/`, `lib/fitur/utang/ui/`
    - Selesai bila: pesan tidak terkirim tanpa ditekan pengguna.
- [ ] **UC-28-T4** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
