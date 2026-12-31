# UC-36: Cek titik kebun secara acak

**Tahap:** 2  
**Pelaku:** Penggarap, pemilik lahan  
**Prasyarat:** [UC-15](UC-15-daftarkan-lahan.md), [UC-21](UC-21-kalender-kebun.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pemilik melihat keadaan di dalam kebun, bukan hanya bagian yang dekat jalan.

## Keadaan awal

- Garapan aktif. Nomor sudah dicat atau dipasang di beberapa pohon, termasuk di batas kebun.

## Alur utama

1. Pemilik atau orang kepercayaannya memasang papan nomor, lalu memotret tiap papan dari aplikasi. Lokasinya tersimpan.
2. Sekali sebulan aplikasi memilih 3 titik secara acak.
3. Setelah pemupukan, penyemprotan, atau penyiangan ditandai selesai, aplikasi juga memilih 3 titik.
4. Penggarap mendapat kabar, mendatangi titik itu, dan memotretnya dengan nomor papan terlihat.
5. Pemilik melihat foto baru di samping foto sebelumnya dari titik yang sama.
6. Pemilik menekan Baik atau Tanyakan.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Papan hilang atau tidak terbaca | Penggarap memilih "papan tidak ada" dan memotret pohonnya. Titik itu ditandai perlu dipasang ulang. |
| Lokasi HP tidak tepat di bawah tajuk | Kurangi jarak dengan ketelitian lokasi. Nomor papan di foto lebih penting daripada lokasi. |
| Titik terendam atau berbahaya | Pilih alasannya. Aplikasi memilih satu titik pengganti. |
| Permintaan bulanan dan permintaan sesudah pekerjaan bersamaan | Gabungkan menjadi satu permintaan. |
| Lahan istirahat atau berhenti | Tidak ada permintaan. |
| Penggarap tanpa smartphone | Permintaan dikirim ke pemilik, untuk diteruskan ke orang kepercayaan. |
| Titik kurang dari 3 | Pakai semua titik yang ada. |

## Aturan

- Sarankan minimal 6 titik: 3 di dalam, 2 di batas, dan 1 di tempat kumpul hasil.
- Foto hanya dari kamera aplikasi. Batas waktunya 3 hari sejak permintaan diterima HP.
- Pilihan titik dibuat di server dan baru tampil saat permintaan dikirim. Titik yang lama tidak terpilih didahulukan.
- Jarak lebih dari 50 meter dari titik, setelah dikurangi ketelitian lokasi, menjadi pertanyaan.
- Permintaan yang terlewat menjadi pertanyaan. Cek titik tidak masuk poin rajin, supaya bobot R16 tidak berubah.
- Foto titik tidak membuktikan jumlah pupuk. Layar tidak menyatakan pekerjaan "terbukti benar".

## Data dan layar

- **Tabel:** `titik_kebun`, `cek_titik`, `kegiatan_kebun`, `pemeriksaan`
- **Layar:** Titik kebun; Foto titik; Bandingkan foto titik

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | kebun punya 6 titik | awal bulan | 3 titik berbeda dipilih |
| K2 | penyemprotan ditandai selesai | kabar dikirim | 3 titik diminta, terhubung ke pekerjaan itu |
| K3 | foto diambil 120 meter dari titik dan ketelitiannya 20 meter | dikirim | muncul pertanyaan |
| K4 | foto diambil 60 meter dari titik dan ketelitiannya 20 meter | dikirim | tidak ada pertanyaan |
| K5 | permintaan sudah terunduh dan HP tanpa sinyal | memotret titik | foto tersimpan dan terkirim belakangan |

## Tasklist

- [x] **UC-36-T1** Buat pemilihan titik, batas waktu, dan pemeriksaan jarak.
    - Tempat: `lib/fitur/titik/domain/`, `supabase/functions/`
    - Selesai bila: uji kurang dari 3 titik, giliran titik, dan kedua contoh jarak.
- [x] **UC-36-T2** Buat layar pasang titik dan foto titik.
    - Tempat: `lib/fitur/titik/ui/`
    - Selesai bila: nomor titik tampil besar, dan galeri tidak bisa dipilih.
- [x] **UC-36-T3** Buat layar perbandingan foto untuk pemilik.
    - Tempat: `lib/fitur/titik/ui/`
    - Selesai bila: foto pertama dan titik yang terlewat tampil benar.
- [x] **UC-36-T4** Tulis aturan baris, aturan sinkron, dan jadwal permintaan.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: satu permintaan per bulan; titik terpilih tidak terbaca sebelum dikirim; lahan istirahat dilewati.
- [ ] **UC-36-T5** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Jumlah 3 titik, batas 3 hari, dan jarak 50 meter adalah usulan awal. Simpan sebagai konstanta bernama supaya mudah diganti setelah uji lapangan.

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.

Keputusan saat mengerjakan T1 dan T4:

- Pemilihan titik ditulis sebagai fungsi database, bukan `supabase/functions/`, supaya berjalan dengan penjadwal yang sudah ada tanpa biaya tambahan. Uji servernya ada di `supabase/tests/uji_28_biaya_dan_titik.sql`.
- Baik dan Tanyakan disimpan di `riwayat_perubahan` (`tabel` = `cek_titik`, `kolom` = `penilaian`), karena tabel `cek_titik` tidak punya kolom untuk itu.
- Titik perlu dipasang ulang bila jawaban terakhirnya `papan_tidak_ada`. Tandanya hilang setelah titik itu difoto lagi dengan papannya.

Pertanyaan:

- Batas 3 hari dihitung sejak permintaan dibuat di server, karena server tidak tahu kapan HP menerimanya. Apakah batasnya perlu lebih panjang untuk penggarap yang jarang mendapat sinyal?
- Alur utama nomor 1 menyebut memotret papan saat dipasang, tetapi `titik_kebun` tidak punya kolom foto. Yang tersimpan sekarang hanya nomor dan lokasinya.

Belum selesai (T5):

- Aplikasi belum punya pembaca lokasi HP. Titik dan foto tersimpan tanpa lokasi, sehingga pertanyaan jarak (K3) belum bisa muncul di HP sungguhan. Hitungan dan ujinya sudah ada, dan layarnya memakai `oneShotLocationProvider` yang sama dengan Catat panen.
- Bila penggarap tidak punya akun, kabar untuk pemilik membuka beranda, bukan layar titik. Pemilik membukanya lewat rincian kebun.
