# UC-35: Alat kebun dan kejadian yang terekam

**Tahap:** 2  
**Pelaku:** Pemilik lahan  
**Prasyarat:** [UC-17](UC-17-laporkan-panen.md), [UC-18](UC-18-periksa-laporan-dan-uang.md), [UC-20](UC-20-kabar-dan-jadwal-kosong.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.
>
> **Boleh dibuat, dikerjakan paling akhir.** Aplikasi hanya mencatat foto dan waktunya, tanpa sambungan ke layanan berbayar. Alatnya sendiri tetap saran di [alat-pemantauan.md](../alat-pemantauan.md). Mulai hanya bila Bams sudah memiliki alatnya. Semua fitur lain harus berjalan tanpa use case ini.

## Tujuan

Rekaman kamera atau pelacak kendaraan bisa dicocokkan dengan catatan panen, tanpa aplikasi harus terhubung ke merek alat tertentu.

## Keadaan awal

- Lahan aktif. Alat sudah dipasang. Di kebun tanpa sinyal, fotonya diambil dari kartu SD lalu dikirim ke pemilik, misalnya lewat WA.

## Alur utama

1. Pemilik menekan Tambah alat, lalu mengisi jenis, nama, letak, dan tanggal pasang. Tanggal kuota habis hanya diisi untuk alat yang memakai kuota.
2. Pemilik mencentang "penggarap sudah diberi tahu". Penggarap melihat alat itu di rincian kebunnya.
3. Saat kamera merekam hasil keluar kebun, pemilik membagikan fotonya ke BukuTimbang. Waktunya mengikuti waktu di foto, bukan waktu foto diterima.
4. Pemilik memilih kebun, waktu, dan jenis kejadian.
5. Aplikasi mencocokkannya dengan panen dan nota menurut R19.
6. Bila tidak ada catatan yang cocok, pemilik ditawari pertanyaan untuk dikirim ke penggarap.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Panen belum dicatat karena HP penggarap tanpa sinyal | Tunggu 2 hari sebelum menawarkan pertanyaan. Catatan yang datang terlambat tetap mencocokkan kejadian itu. |
| Kejadian ternyata bukan panen | Ubah jenisnya atau tandai selesai dengan catatan. |
| Kuota hampir habis | Ingatkan pemilik 3 hari sebelumnya. |
| Kamera mati, dicuri, atau tertutup daun | Seminggu sekali pemilik ditanya "Kamera masih hidup?". Alat yang mati tampil dengan jumlah harinya. |
| Yang terekam orang luar | Pilih "orang". Sarankan melapor ke penggarap dan ketua RT, bukan bertanya seolah penggarap pelakunya. |
| Alat dilepas atau penggarap berganti | Isi tanggal dilepas. Penggarap baru diberi tahu sebelum menyetujui garapan. |
| Penggarap belum diberi tahu | Alat tidak bisa disimpan sebagai terpasang. |

## Aturan

- Aplikasi tidak meminta kata sandi kamera dan tidak menyimpan video.
- `kejadian_alat` hanya untuk pemilik. Penggarap hanya menerima pertanyaannya, misalnya "Tanggal 12 ada buah keluar dari kebun. Apakah sudah dicatat?".
- Tidak ada kejadian bukan bukti tidak ada panen, karena kamera bisa mati atau dilewati. Layar menulis keterangan ini.
- Pelacak hanya untuk kendaraan milik pemilik lahan. Jangan menambah pelacakan HP penggarap.
- Foto kejadian dihapus otomatis setelah 90 hari, kecuali terhubung ke pertanyaan yang belum selesai.

## Data dan layar

- **Tabel:** `alat_kebun`, `kejadian_alat`, `pemeriksaan`, `panen`, `nota_lahan`
- **Layar:** Alat kebun; Tambah alat; Catat kejadian; Cocokkan kejadian

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | buah keluar tanggal 12 dan panen dicatat tanggal 11 | kejadian disimpan | berstatus cocok |
| K2 | buah keluar tanggal 12 dan tidak ada panen atau nota tanggal 10 sampai 14 | tanggal 15 | pemilik ditawari pertanyaan |
| K3 | panen tanggal 12 baru terkirim tanggal 16 | catatan masuk | kejadian menjadi cocok dan pertanyaannya ditutup |
| K4 | penggarap membuka aplikasi | melihat kebun | alat dan letaknya tampil, kejadiannya tidak |
| K5 | kotak "sudah diberi tahu" kosong | menekan Simpan | tidak bisa disimpan |

## Tasklist

- [ ] **UC-35-T1** Buat model alat, kejadian, dan pencocokan R19.
    - Tempat: `lib/fitur/alat/domain/`
    - Selesai bila: uji hari ke-2 sebelum, hari yang sama, hari ke-2 sesudah, hari ke-3, dan catatan yang datang terlambat.
- [ ] **UC-35-T2** Buat repository, layar alat, dan pengingat kuota.
    - Tempat: `lib/fitur/alat/`
    - Selesai bila: alat tanpa pemberitahuan ke penggarap ditolak.
- [ ] **UC-35-T3** Terima gambar dari menu Bagikan Android dan buat layar kejadian.
    - Tempat: `lib/fitur/alat/ui/`, `android/`
    - Selesai bila: gambar dari galeri dan dari aplikasi lain bisa dipilih, dan bekerja tanpa sinyal.
- [ ] **UC-35-T4** Tulis aturan baris, aturan sinkron, dan penghapusan foto.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: ada uji bahwa penggarap tidak menerima `kejadian_alat`; foto yang terhubung ke pertanyaan terbuka tidak ikut terhapus.
- [ ] **UC-35-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Kejadian dicatat dengan membagikan gambar, karena kamera murah di pasaran memakai aplikasi yang berbeda-beda. Sambungan langsung ke satu merek baru dipertimbangkan setelah merek yang dipakai diketahui.

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
