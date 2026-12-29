# UC-10: Catat utang dan cicilan

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-05](UC-05-kelola-dan-undang-anggota.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Utang anggota tidak lupa, dan setiap perubahan saldonya bisa ditelusuri.

## Keadaan awal

- Anggota sudah tercatat.

## Alur utama

1. Pengepul membuka anggota dan menekan Tambah utang.
2. Pengepul mengisi jumlah, jatuh tempo, dan foto kesepakatan bila ada. Tanggal terisi otomatis.
3. Saldo utang naik.
4. Saat anggota membayar tunai, pengepul menekan Bayar utang dan mengisi jumlah.
5. Saldo turun dan riwayatnya tampil.
6. Pengepul boleh menekan Kirim rincian. WA terbuka dengan jumlah, tanggal, dan sisa utang, supaya anggota bisa langsung menyanggah.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Utang sebelum memakai aplikasi | Isi sebagai saldo awal dengan foto buku lama dan catatan "saldo awal". |
| Cicilan melebihi utang | Ditolak, atau kelebihannya dijadikan titipan. |
| Salah catat | Batalkan dengan baris pembalik dan alasan. |
| Anggota menyangkal utang | Tandai "dipersoalkan". Potong utang tidak ditawarkan otomatis. |
| Anggota meninggal | Bekukan: hentikan potongan otomatis dan catat ahli waris. |

## Aturan

- Saldo utang = jumlah `efek_utang`.
- Tidak ada bunga atau denda.
- Foto kesepakatan tidak wajib dan boleh ditambahkan belakangan. Aturannya sama dengan UC-33. Foto tidak ikut dikirim di pesan WA.
- Di tahap 1 kasbon dicatat pengepul. Permintaan dari anggota lewat aplikasi ada di [UC-34](UC-34-kasbon-ke-pengepul.md). Kasbon ke pemilik lahan ada di [UC-33](UC-33-kasbon-ke-pemilik-lahan.md) dan saldonya terpisah.
- Jatuh tempo hanya pengingat dan tidak mengubah jumlah.
- Status "dipersoalkan" dan "dibekukan" disimpan di `anggota.keadaan_utang` (normal, dipersoalkan, dibekukan).

## Data dan layar

- **Tabel:** `buku_kas`, `anggota`, `foto_kesepakatan`
- **Layar:** Rincian anggota: saldo dan riwayat; Tambah utang; Bayar utang

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | utang Rp500.000 | cicilan Rp200.000 | saldo Rp300.000 |
| K2 | cicilan salah catat | dibatalkan | saldo kembali dan kedua baris tetap terlihat |
| K3 | utang dipersoalkan | membayar nota anggota itu | potong utang terisi 0 |
| K4 | utang baru Rp300.000 dan saldo lama Rp200.000 | menekan Kirim rincian | pesan WA memuat Rp300.000 dan sisa Rp500.000, tetapi belum terkirim sebelum pengepul menekannya |
| K5 | utang dicatat dengan foto kesepakatan | membuka riwayat utang | fotonya bisa dibuka dari baris itu |

## Tasklist

- [x] **UC-10-T1** Buat repository saldo dan riwayat.
    - Tempat: `lib/fitur/utang/data/`
    - Selesai bila: saldo dihitung lewat SQL SUM, bukan disimpan.
- [x] **UC-10-T2** Buat layar tambah utang, bayar utang, dan riwayat.
    - Tempat: `lib/fitur/utang/ui/`
    - Selesai bila: uji widget cicilan melebihi utang.
- [x] **UC-10-T3** Buat pembatalan dengan pembalik.
    - Tempat: `lib/fitur/utang/domain/`
    - Selesai bila: ada uji untuk satu baris tidak bisa dibalik dua kali.
- [x] **UC-10-T4** Tambahkan saldo awal, dipersoalkan, dan dibekukan.
    - Tempat: `lib/fitur/utang/`
    - Selesai bila: uji ketiga keadaan.
- [x] **UC-10-T5** Tulis aturan baris dan aturan sinkron untuk tabel use case ini, dan jaga `buku_kas` hanya bisa ditambah.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: update dan delete ditolak; pemilik lahan tidak menerima baris `pengepul_anggota`.
- [x] **UC-10-T6** Tambahkan foto kesepakatan ke catatan utang.
    - Tempat: `lib/fitur/utang/ui/`, `lib/inti/foto/`
    - Selesai bila: uji dengan dan tanpa foto; foto susulan tidak mengubah jumlah.
- [x] **UC-10-T7** Buat pesan rincian utang untuk WA.
    - Tempat: `lib/fitur/utang/ui/`
    - Selesai bila: uji utang baru, cicilan, dan anggota tanpa nomor WA.
- [x] **UC-10-T8** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

- Mengikuti konvensi folder kode yang sudah ada di proyek (`lib/features/debts/{domain,data,ui}/`), seluruh nama tabel, kolom, dan istilah bisnis tetap memakai bahasa Indonesia sesuai `docs/skema-data.md`.
- Seluruh `UC-10-T1` s.d. `UC-10-T8`, migrasi RLS & indeks pembalik unik (`supabase/migrations/20261229000005_uc10_debt_rls.sql`), aturan isolasi PowerSync (`powersync/sync-rules.yaml`), serta pengujian (`flutter analyze` & `flutter test`) selesai dan bersih.
