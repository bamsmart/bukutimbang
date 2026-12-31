# BukuTimbang: potensi kecurangan penggarap dan penanganannya

Ada 41 cara yang mungkin dipakai penggarap untuk merugikan pemilik lahan. Aplikasi bisa membuat sebagian besar cepat terlihat, tetapi **tidak bisa mencegah semuanya**. Yang paling sulit adalah hasil yang dijual tanpa pernah dilaporkan dan kerja sama dengan pengepul.

Pemeriksaan 31 Desember 2026 menambah 12 modus, terutama pada biaya operasional. Saran untuk kebun tanpa sinyal ada di [alat-pemantauan.md](alat-pemantauan.md).

Kolom Dasar membedakan modus yang tercatat di penelitian atau putusan dari dugaan saya menurut alur aplikasi. Penelitiannya berupa wawancara di beberapa desa, jadi tidak menunjukkan seberapa sering hal itu terjadi. Di Turan Amis, penelitinya bahkan menulis kejadian seperti ini jarang. Kebanyakan penggarap bisa saja jujur, dan pemeriksaan yang sama juga melindungi mereka dari tuduhan.

## Hasil dan penjualan

| Modus | Dasar | Penanganan di aplikasi | Use case | Tertangani |
| --- | --- | --- | --- | --- |
| Menjual hasil diam-diam tanpa melapor | Ditemukan di [Kota Baru, PALI](https://jurnal.um-palembang.ac.id/marwah_hukum/article/download/6208/3599) dan [Aek Sundur, Padang Lawas Utara](https://repository.uir.ac.id/12301/1/172310102.pdf), juga [Pampangan, OKI](http://repository.radenfatah.ac.id/9836/1/SKRIPSI.pdf), [Rawas Ulu, Musi Rawas Utara](https://jim.stebisigm.ac.id/jimesha/article/download/973/445), dan [Turan Amis](https://idr.uin-antasari.ac.id/21940/7/7.%20BAB%204.pdf) | Kabar mingguan, hasil wajar dibanding realita, jadwal kosong, dan panen yang belum dijual ditanyakan | [UC-19](usecase/UC-19-hasil-wajar-dan-realita.md), [UC-20](usecase/UC-20-kabar-dan-jadwal-kosong.md), [UC-17](usecase/UC-17-laporkan-panen.md) | Sebagian |
| Melapor sebagian, sisanya dijual terpisah | Dugaan | Berat kebun dan jumlah tandan atau keping dibanding nota, capaian bulanan | [UC-17](usecase/UC-17-laporkan-panen.md), [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md), [UC-19](usecase/UC-19-hasil-wajar-dan-realita.md) | Sebagian |
| Harga di laporan lebih rendah dari harga asli | Dugaan | Foto nota, nilai tengah nota sebelumnya, dan acuan harga milik pemilik yang tidak terlihat penggarap | [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) |Ya, bila foto notanya asli |
| Potongan dibesarkan | Dugaan | Dibanding potongan nota sebelumnya | [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) |Sebagian |
| Nota palsu, diedit, atau pengepulnya tidak ada | Dugaan | Label foto dari galeri, label pengepul baru, dan cek acak lewat telepon | [UC-17](usecase/UC-17-laporkan-panen.md), [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Sebagian |
| Satu nota dipakai dua kali | Dugaan | Tanggal, kg, harga, dan file foto dicocokkan di semua kebun penggarap itu | [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Ya |
| Hasil kebun ini dicatat ke kebun lain | Dugaan | Kebun dipilih sebelum memotret, lokasi, dan catatan bila satu kebun turun saat kebun lain naik | [UC-17](usecase/UC-17-laporkan-panen.md), [UC-19](usecase/UC-19-hasil-wajar-dan-realita.md) | Sebagian |
| Tidak menyebut kebun bagi hasil saat menjual ke pengepul BukuTimbang | Dugaan | Pengepul ditanya asal panen sebelum nota dikunci | [UC-16](usecase/UC-16-hubungkan-nota-ke-lahan.md) | Sebagian |
| Bekerja sama dengan pengepul | Dugaan | Harga dan potongan dibanding pengepul lain, acuan harga, cek acak | [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Tidak penuh |
| Getah dicampur tanah, batu, atau kayu, atau direndam supaya berat | Ditemukan di [Pampangan, OKI](http://repository.radenfatah.ac.id/9836/1/SKRIPSI.pdf), [Halong, Balangan](https://idr.uin-antasari.ac.id/15854/8/BAB%20IV.pdf), dan [Saring Sungai Bubu, Tanah Bumbu](https://repository.iainpare.ac.id/id/eprint/13237/1/2120203860202105.pdf). Di Pampangan getahnya ditolak atau dibeli setengah harga, jadi pemilik ikut rugi | Foto getah dari dekat, alasan mutu di nota, harga dibanding acuan, dan larangan yang ditulis di perjanjian | [UC-17](usecase/UC-17-laporkan-panen.md), [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Sebagian |
| Hasil digelapkan orang yang mengangkut, atau mengaku dirampas | Kasus pekerja, bukan penggarap: [mandor dan sopir di Merawang, 2024](https://babelpos.bacakoran.co/read/8699/kongkalikong-pekerja-gelapkan-empat-ton-sawit-pupuk) dan [sopir di Sarolangun, 2026](https://jambi.tribunnews.com/jambi/1200536/rekayasa-perampokan-sopir-truk-sawit-di-sarolangun-ditangkap-polisi-jual-tbs-ke-ram) | Berat kebun dibanding nota, nama pengangkut, dan hasil hilang wajib disertai foto atau surat laporan | [UC-17](usecase/UC-17-laporkan-panen.md), [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Sebagian |
| Brondolan sawit dijual sendiri | Dugaan | Dicatat sebagai penjualan tersendiri dan ditanyakan bila tidak pernah ada | [UC-17](usecase/UC-17-laporkan-panen.md) | Tidak penuh |
| Panen sengaja dicatat setelah dijual, supaya beratnya bisa disesuaikan | Dugaan | Keterangan "dicatat belakangan", dan poin hanya untuk catatan pada hari panen | [UC-17](usecase/UC-17-laporkan-panen.md), [UC-32](usecase/UC-32-poin-rajin-penggarap.md) | Sebagian |
| Sebagian buah disembunyikan di kebun, lalu diangkut belakangan | Kasus buruh harian di kebun perorangan: [48 janjang, 676 kg, di Lamandau, 2026](https://prokalteng.jawapos.com/prohukrim/16/07/2026/gelapkan-676-kg-sawit-majikan-buruh-harian-di-lamandau-dituntut-1-tahun-3-bulan-penjara/). Ketahuan karena seorang saksi memotret mobilnya | Jumlah tandan saat panen dibanding nota. Kamera di jalan keluar hanya saran | [UC-17](usecase/UC-17-laporkan-panen.md) | Sebagian |
| Buah mentah ikut dipanen supaya berat | Ditemukan di [Koto Tinggi, Dharmasraya](https://ejurnals.com/ojs/index.php/jiek/article/download/4038/4901/15200) | Foto tandan saat panen, dan alasan mutu "mentah" di nota | [UC-17](usecase/UC-17-laporkan-panen.md) | Sebagian |
| Lahan ditanami, disewakan, atau kayunya dijual tanpa izin | Dugaan | Foto titik kebun yang dipilih acak, termasuk titik di batas kebun | [UC-36](usecase/UC-36-cek-titik-kebun.md) | Sebagian |

## Uang

| Modus | Dasar | Penanganan di aplikasi | Use case | Tertangani |
| --- | --- | --- | --- | --- |
| Uang penjualan dipakai sendiri, lalu pergi | Ditemukan di [Petar Dalam, Muara Enim](https://jom.unri.ac.id/index.php/JOMFHUKUM/article/download/35549/34012) | Batas hari setor, tanda terlambat, dan saran cara bayar terpisah setelah tiga kali terlambat | [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md), [UC-20](usecase/UC-20-kabar-dan-jadwal-kosong.md) | Ya, uangnya cepat diketahui |
| Mengaku pengepul belum membayar | Dugaan | Tanda "belum dibayar pengepul" terlihat pemilik, dan setelah 14 hari pemilik disarankan menelepon pengepulnya | [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Sebagian |
| Bukti transfer palsu | Dugaan | Hanya pemilik yang bisa menandai uang diterima, setelah memeriksa rekening | [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Ya |
| Mengambil kasbon besar, lalu pergi | Dugaan | Batas kasbon, serah terima yang dikonfirmasi kedua pihak, dan sisa yang selalu terlihat | [UC-33](usecase/UC-33-kasbon-ke-pemilik-lahan.md), [UC-24](usecase/UC-24-lahan-berhenti-dan-ganti-penggarap.md) | Sebagian |

## Biaya operasional

Yang paling menekan bagian ini: bayar toko langsung, dan bayar upah menurut hasil kerja yang terbukti. Tarif kerja, izin belanja, serah terima barang, dan daftar alat belum ada di aplikasi; tugasnya UC-22-T7 sampai T9.

| Modus | Dasar | Penanganan di aplikasi | Use case | Tertangani |
| --- | --- | --- | --- | --- |
| Nota belanja dibesarkan atau fiktif, misalnya nota kosong berstempel toko | Dugaan | Bayar langsung ke toko, foto nota, harga per satuan dibanding sebelumnya, foto ganda, dan persetujuan pemilik | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Pupuk atau racun diganti merek yang lebih murah | Dugaan | Foto serah terima yang memperlihatkan merek, isi, dan jumlah karung | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Nama pekerja fiktif di daftar upah | Kasus asisten kebun perusahaan: [empat nama fiktif, sekitar Rp52 juta, di Muara Kaman, 2026](https://korankaltim.com/read/patroli/93334/gunakan-absensi-fiktif-eks-pekerja-asisten-perkebunan-di-muara-kaman-gelapkan-gaji-rp52-juta) | Bayar per hasil kerja, bukan per orang. Bila harian, wajib isi nama, hari kerja, dan foto | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Luas atau jumlah kali kerja dilebihkan, misalnya semprot 1 ha ditagih 2 ha | Dugaan | Tarif dikali jumlah kerja dihitung ulang, dan luas kerja dibanding luas kebun serta kalender | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Upah panen atau angkut ditagih dua kali: dipotong di nota pengepul, lalu diminta lagi ke pemilik | Dugaan | Biaya panen dan angkut dicocokkan dengan ongkos yang sudah tertulis di nota | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Pemupukan atau penyemprotan hanya sebagian, atau takarannya tidak sesuai | Ditemukan di [Koto Tinggi, Dharmasraya](https://ejurnals.com/ojs/index.php/jiek/article/download/4038/4901/15200) | Foto di titik kebun yang dipilih acak setelah pekerjaan selesai, bukan hanya di pinggir jalan | [UC-36](usecase/UC-36-cek-titik-kebun.md), [UC-21](usecase/UC-21-kalender-kebun.md) | Sebagian |
| Pupuk, racun, atau alat pemilik dipakai di kebun lain | Dugaan | Stok dibeli dibanding dipakai, dan daftar alat | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Alat dilaporkan rusak atau hilang berulang kali | Dugaan | Daftar alat dengan foto, dicek tiap enam bulan. Alat pengganti menunjuk ke alat lama | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Mendapat komisi dari toko atau pengepul | Dugaan | Harga dibanding pembelian sebelumnya, dan pemilik menanyakan harga langsung ke toko lain | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Biaya mendadak yang sulit dicek, misalnya perbaikan jalan atau jembatan | Dugaan | Belanja di atas batas perlu izin dulu, dengan foto sebelum dan sesudah | [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |

## Perawatan kebun

| Modus | Dasar | Penanganan di aplikasi | Use case | Tertangani |
| --- | --- | --- | --- | --- |
| Pupuk dijual atau tidak ditebar | [Kasus pekerja di Pulang Pisau, 2026](https://www.dandapala.com/article/detail/gelapkan-pupuk-dengan-dalih-upah-rendah-pn-pulang-pisau-bukan-pembelaan-terpaksa), di kebun perusahaan. Penggarap mengambil dan menjual sisa pupuk serta racun juga ditemukan di [Koto Tinggi, Dharmasraya](https://ejurnals.com/ojs/index.php/jiek/article/download/4038/4901/15200) | Foto karung dan penebaran di lokasi, dengan jumlah yang dibeli dibanding yang ditebar | [UC-21](usecase/UC-21-kalender-kebun.md), [UC-22](usecase/UC-22-biaya-kebun.md) | Sebagian |
| Kebun tidak dirawat atau lama tidak digarap | Ditemukan di [Kota Baru, PALI](https://jurnal.um-palembang.ac.id/marwah_hukum/article/download/6208/3599) dan [Petar Dalam, Muara Enim](https://jom.unri.ac.id/index.php/JOMFHUKUM/article/download/35549/34012) | Kalender kerja, foto dari kamera di lokasi, dan tanda terlambat | [UC-20](usecase/UC-20-kabar-dan-jadwal-kosong.md), [UC-21](usecase/UC-21-kalender-kebun.md) | Ya |
| Mengaku kebun kena hama supaya tidak ada bagi hasil | Ditemukan di [Petar Dalam, Muara Enim](https://jom.unri.ac.id/index.php/JOMFHUKUM/article/download/35549/34012) | Alasan hama wajib disertai foto dari kebun, lalu diterima atau ditolak pemilik | [UC-19](usecase/UC-19-hasil-wajar-dan-realita.md) | Sebagian |
| Sadap berlebihan demi hasil sesaat | Risiko teknis: [kulit pulihan terganggu dan umur ekonomis memendek](https://jurnal.uisu.ac.id/index.php/agriland/article/download/3473/2390) | Capaian di atas 130% ditandai, foto bidang sadap tiap bulan | [UC-19](usecase/UC-19-hasil-wajar-dan-realita.md), [UC-21](usecase/UC-21-kalender-kebun.md) | Sebagian |
| Jarang menyadap karena sibuk di kebun lain | Jarang disadap: [Turan Amis](https://idr.uin-antasari.ac.id/21940/7/7.%20BAB%204.pdf). Bekerja di beberapa kebun demi kepentingan sendiri: [Rawas Ulu, Musi Rawas Utara](https://jim.stebisigm.ac.id/jimesha/article/download/973/445) | Kabar tiap minggu, alasan tidak panen, dan jumlah minggu tanpa panen | [UC-32](usecase/UC-32-poin-rajin-penggarap.md), [UC-19](usecase/UC-19-hasil-wajar-dan-realita.md) | Ya, cepat terlihat |

## Bukti di aplikasi

| Modus | Dasar | Penanganan di aplikasi | Use case | Tertangani |
| --- | --- | --- | --- | --- |
| Foto lama atau foto kebun lain | Dugaan | Foto panen hanya dari kamera aplikasi, dengan waktu dan lokasi | [UC-17](usecase/UC-17-laporkan-panen.md) | Ya |
| Lokasi dipalsukan dengan aplikasi | Dugaan | Tanda lokasi tiruan dari Android | [UC-17](usecase/UC-17-laporkan-panen.md), [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md) | Sebagian |
| Jam HP diubah | Dugaan | Jam HP dan jam server disimpan, dan selisihnya ditandai | [UC-02](usecase/UC-02-kerja-tanpa-sinyal.md) | Ya |
| Catatan lama diubah atau dihapus | Dugaan | Catatan hanya bisa ditambah; koreksi meninggalkan jejak | [UC-13](usecase/UC-13-koreksi-nota.md) | Ya |
| Mencatat setelah diberhentikan | Dugaan | Akses dan kode dimatikan; kiriman terlambat diperiksa tanggalnya | [UC-24](usecase/UC-24-lahan-berhenti-dan-ganti-penggarap.md) | Ya |
| Mengejar poin dengan jawaban atau catatan asal-asalan | Dugaan, tetapi [program penghargaan kehadiran](https://www.eurekalert.org/news-releases/738490) di sebuah pabrik memang diakali pekerjanya | Jumlah catatan tidak menaikkan poin, jawaban dicocokkan dengan nota pengepul, dan hasil kebun tampil di samping poin | [UC-32](usecase/UC-32-poin-rajin-penggarap.md) | Sebagian |

## Mengapa itu terjadi

Penelitian yang saya temukan lebih banyak menunjuk ke kebutuhan dan kesempatan, bukan watak orang:

- **Pendapatan rendah dan tidak tetap.** Ini penyebab utama menurut informan di [Rawas Ulu, Musi Rawas Utara](https://jim.stebisigm.ac.id/jimesha/article/download/973/445).
- **Butuh uang mendadak.** Ini dugaan pemilik lahan di [Turan Amis](https://idr.uin-antasari.ac.id/21940/7/7.%20BAB%204.pdf). Karena itu kasbon yang terbuka ikut mengurangi alasan menjual diam-diam.
- **Merasa dirugikan lebih dulu.** Sebagian penyadap di [Halong, Balangan](https://idr.uin-antasari.ac.id/15854/8/BAB%20IV.pdf) mencampur getah karena menganggap timbangan pengepul tidak benar dan harganya terlalu murah.
- **Kesepakatan hanya lisan.** Di [Nagari Siguntur, Dharmasraya](https://jes.stie-sak.ac.id/index.php/103044/article/download/348/214/1460), penjualan disampaikan lisan tanpa nota, sehingga tidak ada yang bisa diperiksa.

## Lima lapis untuk menekannya

| Lapis | Yang dilakukan | Alasan dan buktinya |
| --- | --- | --- |
| 1. Tutup kesempatan | Pengepul membayar bagian pemilik langsung, nota dari pengepul, dan rekening pemilik tidak bisa diganti orang lain | Paling kuat, karena uang pemilik tidak lewat tangan lain. Perlu pengepul yang bersedia |
| 2. Buat cepat terlihat | Kabar tiap minggu, foto kamera dengan waktu, dan hasil wajar dibanding realita | Di India, foto berwaktu yang terkait dengan gaji [menurunkan ketidakhadiran guru dari 42% ke 22%](https://www.nber.org/papers/w11880) |
| 3. Pastikan ada pemeriksaan | Satu nota dicek setiap bulan, menjadi dua setelah hasil beda | Pada proyek jalan desa di Indonesia, kepastian audit [mengurangi dana yang hilang sekitar 8 poin persen](https://www.nber.org/papers/w11753) |
| 4. Hargai yang rajin | Poin rajin, bonus, lalu kelonggaran setelah tiga bulan baik | Hadiah harus sebanding, bukan menang atau hangus. Lihat catatan di bawah |
| 5. Kurangi alasannya | Kasbon terbuka, bagi hasil yang layak, uang dan pertanyaan cepat dijawab pemilik | Dalam percobaan di Uganda, penyewa yang bagiannya naik dari 50% ke 75% [menghasilkan sekitar 60% lebih banyak](https://cepr.org/publications/dp12232) |

Penelitian di lapis 2, 3, dan 5 bukan tentang kebun karet atau sawit bagi hasil di Indonesia. Pakai arahnya, bukan angkanya.

## Poin rajin: yang dinilai dan yang tidak

Rinciannya ada di [UC-32](usecase/UC-32-poin-rajin-penggarap.md). Nilainya 0 sampai 100 setiap bulan:

| Dinilai | Bobot |
| --- | --- |
| Memberi kabar tiap minggu, termasuk "tidak panen" beserta alasannya | 20 |
| Panen dicatat pada hari panen, dengan foto | 15 |
| Penjualan dilaporkan paling lambat sehari kemudian, dengan foto nota | 25 |
| Bagian pemilik disetor sebelum batas hari | 25 |
| Pekerjaan kebun selesai tepat waktu, dengan foto | 10 |
| Pertanyaan dijawab dalam 2 hari | 5 |

- **Kg, harga, dan hasil penjualan tidak dinilai.** Bila hasil besar memberi poin, orang terdorong mengarang angka atau menyadap berlebihan.
- **Poin tinggi bukan bukti semua hasil dilaporkan.** Orang yang menjual diam-diam bisa tetap rajin mencatat sisanya. Karena itu poin selalu tampil bersama capaian kebun.
- **Bonus sebanding dengan nilai.** Pada [program penghargaan kehadiran di sebuah pabrik](https://www.eurekalert.org/news-releases/738490), sebagian pekerja kembali sering terlambat begitu hadiahnya hangus bulan itu. Pekerja yang sejak awal rajin malah kehilangan semangat, dan produktivitas harian turun 1,4%.
- **Pemilik juga punya janji.** Layar yang sama menunjukkan seberapa cepat pemilik mengonfirmasi uang dan menjawab pertanyaan.

## Bila ada kejadian berulang

1. Tanyakan dan simpan jawabannya.
2. Tawarkan bayar terpisah, dan cek dua nota pada bulan berikutnya.
3. Datangi kebun, lalu bicarakan ulang kesepakatan bersama saksi.
4. Bila tetap tidak selesai, hentikan garapan lewat [UC-24](usecase/UC-24-lahan-berhenti-dan-ganti-penggarap.md).

Aplikasi hanya menyarankan. Semua langkah diputuskan pemilik.

## Yang tetap bisa lolos

- **Panen yang tidak pernah dilaporkan** hanya terlihat sebagai hasil di bawah wajar. Penyebabnya bisa juga hujan, gugur daun, atau sakit tanaman.
- **Sejak awal melapor lebih rendah** membuat rata-rata kebun ikut rendah. Karena itu patokan per hektare selalu ditampilkan di sampingnya.
- **Pengepul yang ikut bekerja sama** bisa membuat nota dan jawaban telepon yang cocok.
- **Penggarap tanpa smartphone** menghasilkan bukti yang lebih sedikit.

## Yang perlu dilakukan di luar aplikasi

1. Buat perjanjian tertulis dengan saksi. Sebutkan juga larangan mencampur getah, lalu lampirkan fotonya di aplikasi. Di Aek Sundur, akadnya hanya lisan tanpa saksi.
2. Pilih cara bayar terpisah bila pengepul bersedia, sehingga bagian pemilik tidak melewati tangan penggarap.
3. Telepon pengepul untuk satu nota acak setiap bulan, memakai nomor yang dicari sendiri.
4. Minta orang kepercayaan menengok kebun beberapa kali setahun, tanpa jadwal tetap.

## Aturan untuk layar aplikasi

- Tanda selalu berupa pertanyaan, dan penggarap bisa menjelaskannya.
- Jangan memakai kata "curang", dan jangan memberi nilai kejujuran atau peringkat orang. Poin rajin hanya menilai kebiasaan melapor.
- Penggarap tahu sejak awal bahwa ada pemeriksaan otomatis dan cek acak, tetapi tidak tahu nota mana yang dicek.
- Beri tanda hanya bila ada tindakan yang bisa diambil. Terlalu banyak tanda membuat pemilik mengabaikan semuanya.

Kecurangan pengepul, seperti potongan berlebihan dan pembulatan ke bawah, tidak termasuk daftar ini.
