# BukuTimbang: daftar use case

Ada 36 use case dan satu fondasi: 26 use case untuk rilis pertama dan 10 untuk tahap 2. Seluruhnya berisi 255 tugas kecil. UC-35 (alat kebun) dikerjakan paling akhir, hanya bila Bams sudah memiliki alatnya. Sembilan ide tahap 3 ada di [tahap-3.md](tahap-3.md), dan pasangan edge case dengan use case ada di [peta-edge-case.md](peta-edge-case.md). Penanganan kecurangan penggarap ada di [kecurangan-penggarap.md](../kecurangan-penggarap.md), dan saran alat ada di [alat-pemantauan.md](../alat-pemantauan.md).

## Cara memakainya dengan LLM

1. Buka folder proyek di Gemini CLI, Gemini di Android Studio, Claude Code, atau alat lain yang bisa membaca file.
2. Salin perintah di bawah dan ganti nomor tugasnya.
3. Periksa hasilnya, simpan ke Git, lalu lanjut ke tugas berikutnya.

```text
Baca AGENTS.md, docs/skema-data.md, dan docs/usecase/UC-07-atur-potongan.md.
Kerjakan hanya tugas UC-07-T1. Tulis juga ujinya.
Jalankan flutter analyze dan flutter test, lalu perbaiki sampai bersih.
Centang tugas itu, ringkas file yang berubah, lalu berhenti.
Bila ada aturan yang tidak jelas, tanyakan. Jangan mengarang.
```

Bila memakai LLM lewat halaman chat, unggah `AGENTS.md`, `docs/skema-data.md`, `docs/contoh-hitungan.json`, file use case, dan kode yang terkait.

Untuk memeriksa hasil, buka percakapan baru dan pakai perintah ini:

```text
Baca AGENTS.md, docs/skema-data.md, dan docs/usecase/UC-07-atur-potongan.md.
Periksa perubahan terakhir di Git terhadap aturan dan kriteria penerimaan.
Sebutkan yang salah atau belum diuji, beserta file dan barisnya. Jangan mengubah kode.
```

## Urutan kerja

Kerjakan menurut nomor. Setelah UC-05, Mode Pengepul dan Mode Kebun bisa dikerjakan bergantian, asalkan prasyarat di tabel sudah selesai.

- **Tugas server** boleh ditunda dan dikerjakan bersama sesudahnya. Use case baru berstatus Selesai setelah tugas servernya juga selesai.
- **Bisa dicoba pertama kali:** UC-00 sampai UC-09, tanpa tugas yang tempatnya di `supabase/`, `powersync/`, atau `web_nota/`. Pengepul sudah bisa menimbang dan mengunci nota di HP.
- **Mode Pengepul lengkap:** sampai UC-14.
- **UC-33 dan UC-32:** dikerjakan setelah UC-23 dan sebelum UC-24, walaupun nomornya lebih besar. Penyelesaian akhir membutuhkan sisa kasbon.
- **Rilis pertama:** sampai UC-24, ditambah UC-32 dan UC-33, dengan kedua mode lengkap.

Tugas UC-13-T4 dikerjakan setelah UC-16, karena membutuhkan data lahan. Penanda pemupukan di UC-19-T4 dikerjakan setelah UC-21.

## Inti bersama

| Use case | Prasyarat | Tugas | Status |
| --- | --- | --- | --- |
| [UC-00: Fondasi proyek](UC-00-fondasi.md) | Tidak ada | 13 | Dikerjakan |
| [UC-01: Masuk dan pilih peran](UC-01-masuk-dan-pilih-peran.md) | UC-00 | 8 | Dikerjakan |
| [UC-02: Kerja tanpa sinyal dan kirim data](UC-02-kerja-tanpa-sinyal.md) | UC-00, UC-01 | 8 | Dikerjakan |
| [UC-03: Persetujuan data dan hapus akun](UC-03-persetujuan-dan-hapus-akun.md) | UC-01 | 4 | Dikerjakan |

## Mode Pengepul

| Use case | Prasyarat | Tugas | Status |
| --- | --- | --- | --- |
| [UC-04: Buat dan ubah bisnis](UC-04-kelola-bisnis.md) | UC-01, UC-02 | 6 | Dikerjakan |
| [UC-05: Tambah dan undang anggota](UC-05-kelola-dan-undang-anggota.md) | UC-04 | 8 | Dikerjakan |
| [UC-06: Atur rencana harga](UC-06-rencana-harga.md) | UC-04 | 5 | Dikerjakan |
| [UC-07: Atur potongan](UC-07-atur-potongan.md) | UC-04, UC-05 | 7 | Dikerjakan |
| [UC-08: Catat timbang](UC-08-catat-timbang.md) | UC-05, UC-06, UC-07 | 11 | Dikerjakan |
| [UC-09: Kunci dan bagikan nota](UC-09-kunci-dan-bagikan-nota.md) | UC-08 | 9 | Selesai |
| [UC-10: Catat utang dan cicilan](UC-10-utang-dan-cicilan.md) | UC-05 | 8 | Selesai |
| [UC-11: Bayar nota](UC-11-bayar-nota.md) | UC-09, UC-10 | 7 | Selesai |
| [UC-12: Harga menyusul](UC-12-harga-menyusul.md) | UC-09, UC-10, UC-11 | 5 | Selesai |
| [UC-13: Koreksi atau batalkan nota](UC-13-koreksi-nota.md) | UC-09, UC-11 | 7 | Dikerjakan |
| [UC-14: Rekap, belum dibayar, dan grafik](UC-14-rekap-dan-grafik.md) | UC-11 | 5 | Selesai |

## Mode Kebun

| Use case | Prasyarat | Tugas | Status |
| --- | --- | --- | --- |
| [UC-15: Daftarkan lahan dan undang penggarap](UC-15-daftarkan-lahan.md) | UC-01, UC-02 | 8 | Selesai |
| [UC-16: Pindai kode dan hubungkan nota ke lahan](UC-16-hubungkan-nota-ke-lahan.md) | UC-09, UC-15 | 8 | Selesai |
| [UC-17: Laporkan panen dan penjualan](UC-17-laporkan-panen.md) | UC-15 | 11 | Dikerjakan |
| [UC-18: Periksa laporan dan konfirmasi uang](UC-18-periksa-laporan-dan-uang.md) | UC-16, UC-17 | 12 | Selesai |
| [UC-19: Bandingkan hasil wajar dan realita](UC-19-hasil-wajar-dan-realita.md) | UC-18 | 7 | Selesai |
| [UC-20: Kabar dan pengingat jadwal kosong](UC-20-kabar-dan-jadwal-kosong.md) | UC-17, UC-18 | 6 | Selesai |
| [UC-21: Kalender dan pengingat perawatan kebun](UC-21-kalender-kebun.md) | UC-15, UC-20 | 7 | Selesai |
| [UC-22: Catat biaya kebun dan anggaran tahunan](UC-22-biaya-kebun.md) | UC-15, UC-21 | 10 | Dikerjakan |
| [UC-23: Laporan penghasilan bersih pemilik](UC-23-laporan-penghasilan-bersih.md) | UC-18, UC-22 | 6 | Selesai |
| [UC-24: Lahan berhenti dan penggarap diganti](UC-24-lahan-berhenti-dan-ganti-penggarap.md) | UC-18, UC-22, UC-33 | 9 | Selesai |
| [UC-32: Poin rajin dan bonus penggarap](UC-32-poin-rajin-penggarap.md) | UC-17, UC-18, UC-20, UC-21, UC-22 | 7 | Selesai |
| [UC-33: Kasbon penggarap ke pemilik lahan](UC-33-kasbon-ke-pemilik-lahan.md) | UC-15, UC-18, UC-22 | 8 | Selesai |

## Tahap 2

| Use case | Prasyarat | Tugas | Status |
| --- | --- | --- | --- |
| [UC-25: Halaman anggota lengkap](UC-25-halaman-anggota.md) | UC-09, UC-10, UC-11 | 5 | Selesai |
| [UC-26: Petugas timbang dan tera](UC-26-petugas-timbang.md) | UC-08, UC-11 | 5 | Selesai |
| [UC-27: Penjualan ke pabrik dan laba](UC-27-jual-ke-pabrik.md) | UC-14 | 5 | Selesai |
| [UC-28: Keaktifan anggota dan pengingat utang](UC-28-keaktifan-dan-pengingat-utang.md) | UC-10, UC-14 | 4 | Selesai |
| [UC-29: Pembenaran nota oleh pengepul luar](UC-29-pembenaran-nota-luar.md) | UC-18 | 4 | Selesai |
| [UC-30: Ekspor PDF dan Excel](UC-30-ekspor-laporan.md) | UC-14, UC-23 | 4 | Selesai |
| [UC-31: Akses pemilik lahan dari iPhone](UC-31-akses-iphone.md) | UC-19, UC-23 | 4 | Selesai |
| [UC-34: Anggota mengajukan kasbon ke pengepul](UC-34-kasbon-ke-pengepul.md) | UC-10, UC-11, UC-25 | 4 | Selesai |
| [UC-35: Alat kebun dan kejadian yang terekam](UC-35-alat-kebun.md) | UC-17, UC-18, UC-20 | 5 | Belum |
| [UC-36: Cek titik kebun secara acak](UC-36-cek-titik-kebun.md) | UC-15, UC-21 | 5 | Dikerjakan |

Status yang dipakai: Belum, Dikerjakan, Selesai, Terhambat.
