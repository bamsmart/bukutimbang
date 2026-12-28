# UC-06: Atur rencana harga

**Tahap:** 1  
**Pelaku:** Pengepul  
**Prasyarat:** [UC-04](UC-04-kelola-bisnis.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Harga diisi sekali untuk hari ini atau minimal 7 hari, lalu terisi sendiri saat menimbang.

## Keadaan awal

- Bisnis punya minimal satu kualitas.

## Alur utama

1. Pengepul membuka Harga dan memilih "Hari ini" atau rentang minimal 7 hari.
2. Pengepul memilih tempat, atau semua tempat.
3. Pengepul mengisi harga per kg untuk tiap kualitas.
4. Pengepul menekan Simpan.
5. Saat menimbang, harga terisi menurut tanggal, tempat, dan kualitas.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Rentang bertabrakan | Tampilkan yang bertabrakan. Harga yang disimpan terakhir dipakai untuk tanggal itu. |
| Belum ada harga | Pengepul boleh mengisi langsung saat menimbang atau memilih harga menyusul (UC-12). |
| Harga berubah saat sesi berjalan | Nota yang sudah punya timbangan tetap memakai harga lama. Nota berikutnya memakai harga baru. |
| Harga kelebihan atau kekurangan satu nol, misalnya Rp1.400 atau Rp140.000 | Bila berbeda lebih dari 20% dari harga terakhir untuk kualitas itu, tampilkan harga lama dan baru berdampingan, lalu minta penegasan. |

## Aturan

- Urutan pemilihan: harga untuk tempat itu, lalu harga semua tempat. Bila masih sama, pakai yang dibuat terakhir.
- Rentang 2 sampai 6 hari ditolak dengan pesan yang jelas.
- Harga lebih dari 0 dan berupa rupiah bulat.
- Harga tidak pernah tampil ke orang di luar bisnis pada tahap 1.

## Data dan layar

- **Tabel:** `harga`
- **Layar:** Kalender harga; Isi harga

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | harga semua tempat Rp14.000 dan harga Rumah Yu Sri Rp14.200 | menimbang di Rumah Yu Sri | harga terisi Rp14.200 |
| K2 | rentang 5 hari | menekan Simpan | ditolak |
| K3 | nota lama berharga Rp14.000 | harga diganti | nilai nota lama tidak berubah |
| K4 | harga terakhir Rp14.000 | mengisi Rp1.400 | muncul pertanyaan berisi kedua harga sebelum disimpan |

## Tasklist

- [ ] **UC-06-T1** Buat fungsi `cariHarga(tanggal, tempat, kualitas)`.
    - Tempat: `lib/fitur/harga/domain/`
    - Selesai bila: ada uji untuk tempat, umum, bertabrakan, kosong.
- [ ] **UC-06-T2** Buat repository harga.
    - Tempat: `lib/fitur/harga/data/`
    - Selesai bila: uji tulis dan baca di SQLite.
- [ ] **UC-06-T3** Buat layar kalender dan isi harga.
    - Tempat: `lib/fitur/harga/ui/`
    - Selesai bila: uji widget: rentang 5 hari ditolak, 7 hari diterima, dan harga yang berbeda jauh ditanyakan.
- [ ] **UC-06-T4** Tulis aturan baris dan aturan sinkron untuk tabel use case ini.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: hanya pemilik bisnis bisa menulis.
- [ ] **UC-06-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
