# UC-32: Poin rajin dan bonus penggarap

**Tahap:** 1  
**Pelaku:** Penggarap, pemilik lahan  
**Prasyarat:** [UC-17](UC-17-laporkan-panen.md), [UC-18](UC-18-periksa-laporan-dan-uang.md), [UC-20](UC-20-kabar-dan-jadwal-kosong.md), [UC-21](UC-21-kalender-kebun.md), [UC-22](UC-22-biaya-kebun.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Penggarap yang melapor lengkap dan tepat waktu mendapat pengakuan, dan bila pemilik mau, juga bonus. Laporan yang rutin membuat hasil yang hilang lebih cepat terlihat.

## Keadaan awal

- Garapan aktif dan penggarap punya akun.

## Alur utama

1. Setiap Senin pagi aplikasi menanyakan kebun yang belum punya kabar minggu lalu.
2. Penggarap mencatat panen, atau menekan "Tidak panen" dan memilih alasannya.
3. Penggarap membuka Poin saya. Tampil nilai bulan ini, yang sudah tepat, dan yang masih bisa dikejar.
4. Pada tanggal 8, nilai bulan sebelumnya ditutup.
5. Bila pemilik memasang bonus, aplikasi menghitung jumlahnya.
6. Pemilik menekan Bayar bonus. Bonus tercatat sebagai biaya kebun.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Tidak ada panen karena hujan, sakit, libur, atau gugur daun | "Tidak panen" beserta alasannya tetap dihitung sebagai kabar yang tepat. |
| "Tidak panen" tiga minggu berturut-turut | Pemilik mendapat kabar beserta alasannya. |
| Mengaku tidak panen, padahal ada nota dari pengepul pada minggu itu | Tanyakan ke penggarap. Kabar itu belum dihitung sampai dijelaskan. |
| Tidak ada sinyal saat mencatat | Pakai jam HP. Bila jamnya ditandai salah, pakai `diterima_server_pada`. |
| Pemilik lama mengonfirmasi uang | Yang dihitung adalah hari penggarap mengirim, bukan hari pemilik mengonfirmasi. |
| Setoran berselisih atau dibatalkan | Belum dihitung tepat sampai selesai. |
| Terlambat dengan alasan yang wajar | Penggarap menulis alasan. Bila pemilik menerimanya, catatan itu tidak ikut dinilai. |
| Pengepul belum membayar, atau harga belum keluar | Kewajiban setornya belum ada, jadi tidak dinilai. |
| Bagian pemilik dibayar langsung oleh pengepul | Kebiasaan setor tidak dinilai, dan nilainya dihitung dari kebiasaan lain. |
| Garapan baru mulai, atau lahan istirahat di tengah bulan | Hanya minggu yang penuh aktif yang dinilai. Kurang dari 2 minggu: tampilkan "belum cukup data". |
| Poin tinggi, tetapi hasil kebun jauh di bawah wajar | Tampilkan keduanya berdampingan. Bonus ditahan sampai alasannya diisi dan diterima. |
| Ada pertanyaan yang belum dijelaskan | Bonus bulan itu ditahan, bukan dibatalkan. |
| Bonus diubah di tengah bulan | Berlaku mulai bulan berikutnya. |
| Catatan dikoreksi setelah bulan ditutup | Nilai yang sudah ditutup tidak berubah. |
| Penggarap punya beberapa kebun | Poin dihitung per garapan. Pemilik lain tidak melihatnya. |
| Penggarap tanpa akun, atau pemilik menggarap sendiri | Poin tidak ditampilkan. |

## Aturan

- Hitungan mengikuti R16. Enam kebiasaan yang dinilai:

| Kebiasaan | Bobot | Dihitung tepat bila |
| --- | --- | --- |
| Kabar mingguan | 20 | Ada panen atau jawaban "tidak panen" paling lambat hari Senin sesudah minggu itu |
| Panen langsung dicatat | 15 | Dicatat pada hari panen, dengan foto dari kamera aplikasi |
| Penjualan langsung dilaporkan | 25 | Dilaporkan paling lambat sehari setelah tanggal nota, dengan foto nota; nota dari pengepul otomatis tepat |
| Setor tepat waktu | 25 | Dikirim penuh sebelum batas hari setor |
| Pekerjaan kebun | 10 | Selesai paling lambat 7 hari setelah rencana, dengan foto |
| Menjawab pertanyaan | 5 | Dijelaskan dalam 2 hari |

- **Kg, harga, dan rupiah penjualan tidak pernah memberi atau mengurangi poin.** Bila dinilai, orang terdorong mengarang angka atau menyadap berlebihan.
- Yang dinilai adalah bagian yang tepat, bukan jumlah catatan. Memperbanyak catatan tidak menaikkan nilai.
- Tidak ada nilai minus. Hasil rendah dan alasan yang jujur tidak mengurangi poin.
- Catatan dengan `pemeriksaan` yang belum dijelaskan, atau yang penjelasannya ditolak pemilik, belum dihitung tepat.
- Sebutannya: 90 ke atas "Sangat rajin", 70–89 "Rajin", 50–69 "Cukup", di bawah 50 "Perlu dibantu". Jangan memakai kata "jujur", "curang", atau "nakal".
- Poin tidak dibandingkan antar penggarap dan tidak ada peringkat. Hanya penggarap itu dan pemilik kebunnya yang melihatnya.
- Layar pemilik selalu menulis: "Poin menilai kerajinan melapor. Poin tidak membuktikan semua hasil sudah dilaporkan."
- Poin tidak boleh mengubah bagi hasil, menahan bagian penggarap, atau menghentikan garapan.
- Bonus tidak wajib. Tidak ada jumlah bawaan, dan pemilik mengisi sendiri batas bonus sebulan. Bonus dihitung sebanding dengan nilai, bukan harus 100 dulu, supaya orang yang terlambat sekali tetap punya alasan untuk rajin.
- Membayar bonus menulis `biaya_kebun` jenis "Bonus" dengan porsi pemilik 100%. Pembayaran hanya bisa ditekan pemilik.
- Setelah tiga bulan berturut-turut bernilai 90 ke atas tanpa pertanyaan terbuka, sarankan pemilik memberi kelonggaran: batas hari setor lebih panjang, bonus, atau batas kasbon lebih besar. Pemilik yang memutuskan.
- Layar yang sama menampilkan janji pemilik: berapa kali uang dikonfirmasi dan pertanyaan dijawab dalam 3 hari. Pemilik juga dinilai dari kejadian, tanpa angka poin.
- Kabar mingguan yang sudah dijawab juga menjawab pertanyaan "belum panen" di UC-20, supaya penggarap tidak ditanya dua kali. Batas hari kosong tetap berjalan karena menghitung penjualan.

## Data dan layar

- **Tabel:** `kabar_panen`, `poin_bulanan`, `aturan_bonus`, `pengecualian_poin`, `panen`, `nota_lahan`, `setoran`, `kegiatan_kebun`, `pemeriksaan`, `biaya_kebun`
- **Layar:** Kabar mingguan; Poin saya; Poin penggarap; Atur bonus

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | kabar 3 dari 4, panen 6 dari 8, jual 4 dari 4, setor 3 dari 4, pekerjaan 0 dari 1, jawaban 1 dari 1 | bulan ditutup | nilai 75 |
| K2 | nilai 75 dan batas bonus Rp100.000 | bulan ditutup | bonus Rp75.000 menunggu dibayar pemilik |
| K3 | minggu tanpa panen dijawab "hujan" | membuka Poin saya | minggu itu tepat |
| K4 | satu panen dipecah menjadi lima catatan yang semuanya tepat | menghitung nilai | nilainya tetap sama |
| K5 | uang dikirim pada hari ke-2 dan dikonfirmasi pada hari ke-9, batas 3 hari | menghitung nilai | setoran itu tepat |
| K6 | nilai 100, capaian 45%, dan belum ada alasan | bulan ditutup | bonus ditahan dan keduanya tampil berdampingan |
| K7 | bonus sudah dibayar | membuka UC-23 | bonus mengurangi penghasilan bersih pemilik, bukan bagian penggarap |
| K8 | penggarap menggarap kebun dua pemilik | pemilik pertama membuka poin | hanya poin kebunnya yang tampil |
| K9 | garapan baru berjalan 8 hari | membuka poin | tampil "belum cukup data" |

## Tasklist

- [x] **UC-32-T1** Buat `HitungPoin` dan `HitungBonus` untuk R16.
    - Tempat: `lib/fitur/poin/domain/`
    - Selesai bila: `R16_poin` lulus; ada uji untuk kebiasaan tanpa kewajiban dan catatan yang diperbanyak.
- [x] **UC-32-T2** Buat kueri kewajiban dan ketepatannya per garapan.
    - Tempat: `lib/fitur/poin/data/`
    - Selesai bila: uji jam HP salah, setoran berselisih, bayar terpisah, dan alasan yang diterima.
- [x] **UC-32-T3** Buat kabar mingguan dan pertanyaannya.
    - Tempat: `lib/fitur/poin/ui/`, `lib/inti/kabar/`
    - Selesai bila: "Tidak panen" selesai dalam dua ketukan, juga tanpa sinyal; kebun yang sudah punya panen tidak ditanya.
- [x] **UC-32-T4** Buat layar Poin saya dan Poin penggarap.
    - Tempat: `lib/fitur/poin/ui/`
    - Selesai bila: setiap poin yang kurang bisa diketuk sampai ke catatannya; ada uji bahwa layar tidak memuat kata "curang" dan "jujur".
- [x] **UC-32-T5** Tutup bulan dan jaga nilainya di server.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: `poin_bulanan` tidak bisa diubah dari HP; menjalankannya dua kali tidak membuat dua baris; pemilik lain tidak bisa membacanya.
- [x] **UC-32-T6** Buat bonus dan pembayarannya.
    - Tempat: `lib/fitur/poin/`, `lib/fitur/biaya/`
    - Selesai bila: uji bonus ditahan, dibayar, tidak diberikan dengan alasan, dan diganti di tengah bulan.
- [x] **UC-32-T7** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Bobot, batas sebutan, dan batas hari adalah usulan untuk memulai. Simpan sebagai konstanta bernama supaya mudah diganti setelah uji lapangan.

- Semua konstanta bobot, sebutan, dan batas hari disimpan di `PointsConfig` pada `lib/features/points/domain/points_calculator.dart`.
- Kueri kewajiban, kabar mingguan 2 ketukan offline, layar Poin saya / Poin penggarap, pembayaran bonus 100% tanggungan pemilik (langsung mengurangi penghasilan bersih pemilik di UC-23), migrasi RLS + trigger immutability `poin_bulanan`, dan Edge Function idempoten `tutup-poin-bulanan` selesai dan lulus seluruh uji (K1–K9 + `R16_poin`).
- Penggarap menulis alasan terlambat dari daftar yang terlewat, dan pemilik menerima atau menolaknya di layar poin. Pemilik mendapat kabar saat alasan masuk.
- Minggu tanpa kabar tidak punya baris `kabar_panen`, jadi `pengecualian_poin.baris_id` memakai UUID tetap dari garapan dan tanggal Senin minggu itu.
