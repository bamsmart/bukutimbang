# UC-19: Bandingkan hasil wajar dan realita

**Tahap:** 1  
**Pelaku:** Pemilik lahan  
**Prasyarat:** [UC-18](UC-18-periksa-laporan-dan-uang.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Kebun yang hasilnya di bawah wajar langsung terlihat di halaman pertama.

## Keadaan awal

- Lahan punya luas dan komoditas.

## Alur utama

1. Pemilik membuka Beranda lahan.
2. Kebun dengan capaian terendah tampil paling atas, dengan persentase dan status.
3. Pemilik mengetuk kebun dan melihat grafik bulanan serta notanya.
4. Pemilik menekan Tanya penggarap. WA terbuka dengan pesan yang sopan.
5. Penggarap mengisi alasan, lalu pemilik menerima atau menolaknya.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Belum menghasilkan | Tampilkan "belum menghasilkan", tanpa persentase. |
| Lahan istirahat | Tampilkan tanggal kembali, tanpa penilaian. |
| Capaian di atas 130% | Tandai "terlalu tinggi, periksa apakah hasil kebun lain ikut tercatat". |
| Ada nota yang perlu diperiksa | Tetap dihitung, dengan keterangan berapa kg yang belum jelas. |
| Pemilik mengganti angka wajar | Simpan sebagai `diisi_pemilik`. |
| Garapan mulai, berhenti, atau lahan istirahat di tengah bulan | Hasil wajar dihitung menurut hari aktif, sehingga bulan itu tidak otomatis merah. |
| Panen bulan ini baru dijual bulan depan | Ikuti R15. Tampilkan "menunggu dijual" beserta kg-nya. Bila berat kebun kosong, sebutkan jumlah panen yang belum dijual. |
| Dua penggarap dalam satu lahan | Tampilkan capaian lahan dan capaian tiap garapan menurut luas bagiannya. Bila luasnya belum diisi, tampilkan kg saja. |

## Aturan

- Mengikuti R11 dan R12. Batas status bisa diubah pemilik nanti; tahap 1 memakai angka tetap.
- Beranda menampilkan total rupiah semua lahan. Total kg dipisah untuk karet dan sawit, karena tidak boleh dijumlahkan.
- Bila lahannya hanya satu, langsung tampilkan rinciannya.
- Rata-rata kebun selalu tampil bersama patokan per hektare.
- Alasan sakit tanaman, hama, atau rusak wajib disertai foto dari kamera aplikasi.
- Bila satu kebun turun dan kebun lain dengan penggarap yang sama naik pada bulan yang sama, tampilkan catatan "periksa pembagian kg antar kebun". Hanya untuk kebun milik pemilik yang sama.
- Pilihan alasan: hujan, gugur daun, sakit, pemupukan, peremajaan, lainnya.
- Hasil rendah bukan bukti kecurangan. Jangan memakai kata "curang" atau "dicuri" di layar.
- Grafik menandai tanggal pemupukan dan pergantian penggarap.

## Data dan layar

- **Tabel:** `patokan_hasil`, `nota_lahan`, `kegiatan_kebun`, `garapan`
- **Layar:** Beranda pemilik; Rincian kebun; Ubah hasil wajar

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | wajar 330 kg dan realita 149 kg | membuka beranda | 45%, jauh di bawah, dan berada paling atas |
| K2 | tanggal 10 dari 30 hari, wajar sebulan 330 kg | menghitung bulan berjalan | pembandingnya 110 kg |
| K3 | lahan belum menghasilkan | membuka beranda | tidak ada persentase |
| K4 | dua kebun karet dan satu kebun sawit | membuka beranda | satu total rupiah, dua total kg, dan tiga kartu kebun |
| K5 | garapan mulai tanggal 20 pada bulan 30 hari, wajar sebulan 330 kg | bulan berakhir | pembandingnya 121 kg |
| K6 | terjual 149 kg, belum dijual 90 kg, wajar 330 kg | membuka beranda | 45% dengan status menunggu dijual |

## Tasklist

- [x] **UC-19-T1** Buat `HitungWajar` dan `HitungCapaian`.
    - Tempat: `lib/fitur/pemantauan/domain/`
    - Selesai bila: `R11_hasil_wajar` dan `R12_capaian` lulus; bulan merah tidak ikut patokan.
- [x] **UC-19-T2** Buat kueri realita per bulan dan repository patokan.
    - Tempat: `lib/fitur/pemantauan/data/`
    - Selesai bila: nota batal, ditolak, dan lahan lain tidak ikut.
- [x] **UC-19-T3** Buat Beranda pemilik dengan urutan capaian.
    - Tempat: `lib/fitur/beranda_pemilik/`
    - Selesai bila: uji urutan, lahan istirahat, belum menghasilkan, satu lahan, dan banyak lahan.
- [x] **UC-19-T4** Buat rincian kebun dengan grafik wajar dan realita.
    - Tempat: `lib/fitur/pemantauan/ui/`
    - Selesai bila: penanda pemupukan muncul setelah UC-21 selesai.
- [x] **UC-19-T5** Buat Tanya penggarap dan pengisian alasan.
    - Tempat: `lib/fitur/pemantauan/ui/`
    - Selesai bila: alasan yang diterima mengubah perhitungan patokan; alasan hama tanpa foto tidak bisa dikirim.
- [x] **UC-19-T6** Tambahkan hari aktif, menunggu dijual, dan capaian per garapan.
    - Tempat: `lib/fitur/pemantauan/domain/`
    - Selesai bila: `R11_hasil_wajar` dan `R15_belum_dijual` lulus.
- [x] **UC-19-T7** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
