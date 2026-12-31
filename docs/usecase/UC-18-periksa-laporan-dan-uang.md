# UC-18: Periksa laporan dan konfirmasi uang

**Tahap:** 1  
**Pelaku:** Pemilik lahan, penggarap  
**Prasyarat:** [UC-16](UC-16-hubungkan-nota-ke-lahan.md), [UC-17](UC-17-laporkan-panen.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Pemilik tahu laporan mana yang bisa dipercaya dan uang mana yang benar-benar sudah diterima.

## Keadaan awal

- Ada `nota_lahan` dengan nilai.

## Alur utama

1. Penggarap membuka Bagi hasil dan memilih nota yang disetor.
2. Penggarap mengisi jumlah, cara kirim, dan bukti transfer.
3. Pemilik mendapat kabar dan membuka laporan.
4. Pemilik memeriksa foto, hitungan, dan tanda.
5. Pemilik menekan "Uang diterima" atau "Tanyakan".
6. Status bukti dihitung ulang.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Satu transfer untuk beberapa kebun milik orang yang sama | Buat satu setoran untuk tiap garapan dengan bukti yang sama. Jumlahnya harus sama dengan nilai transfer. |
| Penggarap punya beberapa pemilik | Bagi hasil dikelompokkan per pemilik, lalu per kebun. Setoran untuk pemilik berbeda tidak bisa digabung. |
| Dibayar sebagian | Sisa bagian tetap tampil sampai lunas. |
| Pemilik berkata belum terima padahal ada bukti | Setoran berstatus berselisih. Kedua keterangan disimpan. |
| Bagian pemilik melewati batas hari setor | Tandai "terlambat disetor" beserta jumlah harinya. Bila terjadi tiga kali, sarankan cara bayar terpisah. Aplikasi tidak menggantinya sendiri. |
| Pemilik tidak menanggapi | Ingatkan pada hari ke-3 dan ke-7. Status tetap Cukup bukti. |
| Nota dikoreksi setelah uang diterima | Status kembali ke Cukup bukti dan selisihnya tampil. |
| Pengepul membayar bagian pemilik terpisah | Pengepul mencatat setoran dari UC-11 dengan `bayar_pemilik`. |
| Pemilik menerima laporan tanpa nota | Isi alasan. Label "tanpa nota" tetap tampil. |
| Penjualan yang sama dicatat pengepul dan penggarap | Bila tanggal, netto, dan kebunnya sama, hanya satu yang dihitung. Urutannya: nota dari pengepul, lalu yang tercatat lebih dulu. Yang lain diberi `ganda_dari_id`. Pemilik bisa menyatakan keduanya memang penjualan berbeda. Untuk dugaan ganda antar kebun, keduanya cukup ditandai. |
| Pengepul belum membayar penggarap | Penggarap menandai "belum dibayar pengepul". Batas hari setor dihitung sejak uang diterima penggarap. Setelah 14 hari, pemilik disarankan menelepon pengepulnya. |
| Nota masih menunggu harga | Batas hari setor belum berjalan. |
| Rekening pemilik berganti, atau ada yang mengaku rekeningnya berganti | Hanya pemilik yang bisa menggantinya di aplikasi. Penggarap mendapat kabar, dan nomor barunya diberi label "baru diganti" selama 7 hari. |
| Pemilik salah menekan Uang diterima | Tekan Batalkan konfirmasi dengan alasan. Tulis `pembalik`, kembalikan status ke dikirim, dan kabari penggarap. |
| Penggarap salah mengisi setoran | Boleh dibatalkan selama belum dikonfirmasi. |
| Setoran lebih besar dari bagian pemilik | Tetap diterima. Kelebihannya tampil dan ditawarkan untuk nota berikutnya. |
| Cek acak berhasil "beda" | Bulan berikutnya aplikasi memilih dua nota, lalu kembali ke satu setelah keduanya cocok. |
| Penjelasan penggarap tidak masuk akal | Pemilik menekan Belum bisa diterima dan menulis alasannya. Penggarap boleh menjelaskan lagi. |
| Kejadian yang sama berulang | Tawarkan langkah bertahap: tanya, lalu bayar terpisah dan cek dua nota, lalu kunjungan dan bicarakan ulang kesepakatan. Berhenti lewat UC-24 selalu keputusan pemilik. |

## Aturan

- Status mengikuti R13. Tampilkan dengan ikon dan kata, bukan warna saja.
- Hanya pemilik yang bisa mengubah setoran menjadi diterima. Baris `setoran_diterima` ditulis pada saat itu.
- Pemeriksaan otomatis: tidak ada foto, hitungan berbeda, selisih berat kebun dan bruto lebih dari 10%, potongan atau harga janggal, kemungkinan nota ganda, jauh dari kebun, lokasi tiruan, dan file foto nota yang sama dengan nota lain.
- Bila pemilik mengisi `acuan_harga`, bandingkan juga harga nota dengan acuan terbaru. Penggarap tidak melihat angka acuannya.
- Nota pertama dari pengepul baru diberi label "pengepul baru", tanpa tanda merah.
- Uang dianggap diterima setelah pemilik memeriksa rekening atau menerima tunai. Foto bukti transfer saja tidak cukup, dan layar mengingatkan hal ini.
- Cek acak: tiap bulan aplikasi memilih satu nota per lahan untuk ditelepon ke pengepulnya. Pilihannya acak, dan nota dari pengepul baru lebih dulu. Penggarap tidak diberi tahu nota mana yang dipilih.
- Nomor pengepul dari penggarap diberi catatan "nomor diisi penggarap". Pemilik disarankan mencari nomornya sendiri.
- Hasil cek "beda" membuat `pemeriksaan` baru, dan penggarap boleh menjelaskan.
- Ringkasan 3 bulan hanya menyebut kejadian, misalnya "3 dari 8 nota tanpa foto". Jangan membuat nilai kejujuran atau peringkat orang. Poin rajin di [UC-32](UC-32-poin-rajin-penggarap.md) hanya menilai kebiasaan melapor.
- Potongan dan harga dianggap janggal bila berbeda lebih dari 20% dari nilai tengah 5 nota terakhir di lahan itu. Lewati bila datanya kurang dari 3.
- Nota ganda: tanggal, netto nota, dan harga sama persis pada catatan penggarap yang sama, termasuk di kebun lain. Baris dengan `kelompok_nota_id` yang sama bukan nota ganda.
- Pemeriksaan antar kebun berjalan di server. Pemilik hanya membaca "nota ini mungkin sudah dipakai di catatan lain", tanpa nama kebunnya.
- Jarak lebih dari 1 km dari titik lahan ditandai. Lewati bila salah satu lokasi kosong.
- Pesan berupa pertanyaan, bukan tuduhan.
- Penggarap diberi tahu bahwa setiap bulan pasti ada nota yang dicek, tanpa menyebut nota mana. Kepastian adanya cek lebih penting daripada kejutannya.
- Setoran boleh memuat cicilan kasbon di `untuk_pinjaman`, menurut UC-33. Status bukti hanya memakai bagian untuk nota.
- Layar kirim uang menampilkan nomor rekening dari `rekening_pemilik`, bukan dari pesan atau foto. Bila kosong, minta pemilik mengisinya.
- Selisih berat kebun dan nota pada karet yang disimpan dibandingkan dengan selisih yang biasa di lahan itu. Bila panen dan jual berjarak lebih dari 3 hari dan datanya kurang dari 3, tampilkan keterangan "getah menyusut saat disimpan" tanpa tanda merah.
- Jarak dihitung ke titik lahan atau titik kumpul, mana yang lebih dekat, setelah dikurangi ketelitian lokasi HP.

## Data dan layar

- **Tabel:** `setoran`, `setoran_nota`, `pemeriksaan`, `buku_kas`, `nota_lahan`, `acuan_harga`, `cek_lapangan`
- **Layar:** Kirim bagian pemilik; Periksa laporan; Uang belum diterima; Cek acak; Ringkasan 3 bulan

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | foto ada, hitungan cocok, uang belum dikonfirmasi | melihat status | Cukup bukti |
| K2 | bagian Rp665.000 dan setoran Rp665.000 diterima | melihat status | Terverifikasi |
| K3 | setoran Rp400.000 diterima | melihat laporan | sisa Rp265.000 dan status Cukup bukti |
| K4 | nota yang sama dilaporkan dua kali | laporan kedua masuk | keduanya diberi tanda kemungkinan ganda |
| K5 | satu nota dilaporkan penuh di dua kebun dengan pemilik berbeda | laporan kedua masuk | keduanya ditandai, tanpa membuka data kebun lain |
| K6 | bagian pemilik belum disetor setelah 4 hari dan batasnya 3 hari | pemilik membuka lahan | tampil "terlambat disetor 1 hari" |
| K7 | acuan Rp14.000 dan nota mencatat Rp10.500 | laporan masuk | harga ditandai, dan penggarap tidak melihat angka acuannya |
| K8 | file foto nota yang sama dipakai untuk dua laporan | laporan kedua masuk | keduanya ditandai |
| K9 | cek acak dipilih | penggarap membuka aplikasi | tidak ada tanda bahwa notanya sedang dicek |
| K10 | nota pengepul 95 kg dan catatan penggarap 95 kg untuk penjualan yang sama | pemilik membuka laporan | hasil bulan itu bertambah 95 kg, bukan 190 kg |
| K11 | pengepul membayar 10 hari setelah menimbang dan batas setor 3 hari | hari ke-11 | belum terlambat |
| K12 | uang ditandai diterima, lalu dibatalkan | membuka saldo | bagian pemilik kembali terutang dan kedua baris tetap terlihat |
| K13 | bagian Rp420.000 dan setoran Rp500.000 diterima | melihat laporan | nota terverifikasi dan kelebihan Rp80.000 tampil |
| K14 | hasil cek bulan ini "beda" | bulan berikutnya mulai | dua nota terpilih, dan penggarap tidak melihat yang mana |

## Tasklist

- [x] **UC-18-T1** Buat `HitungStatusBukti` untuk R13.
    - Tempat: `lib/fitur/kebun/domain/`
    - Selesai bila: uji keempat status dan urutannya.
- [x] **UC-18-T2** Buat pemeriksaan otomatis.
    - Tempat: `lib/fitur/kebun/domain/pemeriksaan.dart`
    - Selesai bila: satu uji cocok dan satu uji tidak cocok untuk tiap jenis; nota yang dibagi ke dua kebun tidak ditandai ganda.
- [x] **UC-18-T3** Buat setoran dan pembagiannya ke nota.
    - Tempat: `lib/fitur/setoran/{domain,data}/`
    - Selesai bila: ada uji untuk sebagian, penuh, berselisih, dan satu transfer untuk dua kebun.
- [x] **UC-18-T4** Buat layar kirim, periksa, dan konfirmasi.
    - Tempat: `lib/fitur/setoran/ui/`, `lib/fitur/kebun/ui/`
    - Selesai bila: tombol konfirmasi hanya ada pada pemilik.
- [x] **UC-18-T5** Jaga konfirmasi dan periksa nota ganda antar kebun di server.
    - Tempat: `supabase/migrations/`
    - Selesai bila: ada uji SQL bahwa penggarap tidak bisa menandai diterima dan pemilik tidak bisa membaca kebun lain lewat tanda ganda.
- [x] **UC-18-T6** Buat acuan harga dan cek acak.
    - Tempat: `lib/fitur/pengawasan/`, `supabase/migrations/`, `powersync/`
    - Selesai bila: satu nota terpilih per lahan per bulan; ada uji bahwa penggarap tidak menerima `acuan_harga` dan `cek_lapangan`.
- [x] **UC-18-T7** Buat batas hari setor dan ringkasan 3 bulan.
    - Tempat: `lib/fitur/setoran/domain/`, `lib/fitur/pengawasan/ui/`
    - Selesai bila: ada uji untuk tepat waktu, terlambat, dan disetor sebagian; ringkasan tidak memuat kata "curang".
- [x] **UC-18-T8** Buat penyelesaian nota ganda.
    - Tempat: `lib/fitur/kebun/`, `supabase/migrations/`
    - Selesai bila: uji pengepul dan penggarap, penggarap dua kali, dan memang penjualan berbeda; laporan UC-19 dan UC-23 hanya menghitung satu.
- [x] **UC-18-T9** Buat rekening pemilik.
    - Tempat: `lib/fitur/setoran/`, `supabase/migrations/`, `powersync/`
    - Selesai bila: penggarap tidak bisa menulis; label dan kabar pergantian muncul.
- [x] **UC-18-T10** Buat pembatalan konfirmasi, setoran berlebih, dan status belum dibayar pengepul.
    - Tempat: `lib/fitur/setoran/`
    - Selesai bila: uji keempat contoh di kriteria; saldo selalu berasal dari `buku_kas`.
- [x] **UC-18-T11** Buat cek dua nota setelah hasil beda, penjelasan yang belum diterima, dan saran langkah bertahap.
    - Tempat: `lib/fitur/pengawasan/`, `supabase/migrations/`
    - Selesai bila: uji cocok, beda, dan tidak terhubung; tidak ada langkah yang berjalan sendiri.
- [x] **UC-18-T12** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Batas 20%, 1 km, 7 hari belum dijual, dan 3 hari setor adalah usulan untuk memulai. Simpan sebagai konstanta bernama supaya mudah diganti setelah uji lapangan.

- Layar "Cek uang masuk" ditambahkan karena tombol "Uang diterima" sebelumnya tidak pernah muncul: tidak ada layar yang mengirimkan setorannya. Tersedia dari beranda pemilik, rincian lahan, dan kabar.
- Pemeriksaan otomatis kini berjalan saat laporan dibuka. Hasilnya tampil sebagai pertanyaan, belum disimpan ke `pemeriksaan`.
- Tanggal pengepul membayar diisi penggarap di layar setor. Batas hari setor dihitung dari tanggal itu.
- Nota ganda di lahan yang sama ditandai server (migrasi 11) dan dijawab pemilik di laporan, jadi `resolveSamePlotDuplicate` tidak perlu tombol sendiri.
- Pertanyaan: keadaan "belum dibayar pengepul" belum punya kolom. Yang ada hanya `nota_lahan.uang_diterima_pada`, sehingga nota tanpa tanggal tetap dihitung dari tanggal jual.

Tulis pertanyaan, keputusan, dan hal yang belum selesai di sini.
