# BukuTimbang: edge case dan solusinya

Ada 110 kasus yang perlu ditangani, dan 99 di antaranya wajib siap di rilis pertama. Sisanya, 11 kasus, bertanda (menyusul). Pemeriksaan kedua pada 28 Desember 2026 menambah 43 kasus, lalu poin rajin dan kasbon menambah 13 kasus. Semuanya ditulis di bagian bawah tiap tabel. Angka batas di bawah adalah usulan awal yang perlu diuji di lapangan.

## Sepuluh yang paling berbahaya

Kesepuluhnya bisa membuat uang salah hitung atau catatan hilang, jadi diuji paling dulu.

1. **Dua HP mencatat pembayaran yang sama saat tanpa sinyal.** Uang tercatat dibayar dua kali.
2. **Harga pabrik belum keluar saat menimbang.** Tanpa status khusus, pengepul akan mengisi harga asal.
3. **Satu setoran berisi dua kualitas atau dua lahan.** Satu harga per nota tidak cukup.
4. **Nota dibatalkan setelah dibayar.** Uang yang sudah keluar tidak boleh ikut hilang.
5. **HP hilang sebelum data terkirim.** Catatan hari itu tidak bisa dipulihkan dari server.
6. **Penjualan yang sama dicatat pengepul dan penggarap.** Penghasilan pemilik terlihat dua kali lipat.
7. **Berat 1.250 kg terbaca 1,25 kg.** Aturan lama membaca titik sebagai koma.
8. **Harga salah satu nol.** Semua nota hari itu ikut salah.
9. **Nota yang sama dikoreksi dari dua HP.** Nilai panen tercatat dua kali.
10. **Rekening pemilik diganti orang lain.** Uang terkirim ke orang yang salah.

## Timbang dan hitungan

| Kasus | Solusi |
| --- | --- |
| Salah ketik, 524 kg padahal 52,4 kg | Beri peringatan bila lebih dari 3 kali kebiasaan anggota; tampilkan angka besar sebelum dikunci |
| Tara lebih besar dari bruto, atau potongan melebihi berat | Tolak dan tunjukkan kolom yang salah |
| Salah pilih anggota, nota sudah terkunci | Batalkan lewat nota koreksi, lalu buat nota baru untuk anggota yang benar; keduanya tetap terlihat |
| Harga berubah saat sesi berjalan | Harga terkunci sejak timbangan pertama di nota itu; nota berikutnya memakai harga baru |
| Harga pabrik belum keluar | Status "harga menyusul": kg dikunci, pembayaran dicatat sebagai uang muka, total dihitung saat harga diisi |
| Dua kualitas dalam satu setoran | Kualitas, potongan, dan harga melekat pada tiap timbangan, bukan pada nota |
| Beberapa aturan potongan berlaku sekaligus | Untuk nama potongan yang sama, pakai yang paling khusus: anggota, kualitas, tempat, lalu bisnis |
| Aturan potongan diubah saat HP lain tanpa sinyal | Nota memakai aturan yang ada di HP itu dan ditandai saat terkirim; pemilik bisnis memilih membiarkan atau membuat koreksi |
| Satu setoran dari dua lahan | Kg dibagi per lahan; jumlahnya harus sama dengan total setoran, dan tiap pemilik hanya melihat bagiannya |
| Lahan karet dipindai di bisnis sawit, atau sebaliknya | Tolak hubungannya ke lahan dan tunjukkan penyebabnya; nota tetap bisa dibuat |
| Uang tunai dibulatkan | Total dihitung sampai rupiah; pembulatan dicatat di baris sendiri |
| Berat ribuan ditulis 1.250 | Titik yang diikuti tiga angka berarti ribuan, dan koma selalu desimal; hasil bacanya ditampilkan sebelum disimpan |
| Harga kelebihan atau kekurangan satu nol | Tanyakan bila berbeda lebih dari 20% dari harga terakhir, dengan kedua harga berdampingan |
| Harga atau timbangan salah dan banyak nota terkena | Koreksi beberapa nota sekaligus; setiap nota tetap punya nota koreksi sendiri |
| Satu orang mendapat harga khusus | Harga diubah hanya di nota itu, dengan alasan dan label "harga khusus" |
| Ongkos angkut dipotong, atau bonus ditambah, dalam rupiah | Dicatat di baris sendiri dengan keterangan; bagi hasil dihitung dari total setelahnya |
| Setoran atau karung yang sama tercatat dua kali | Berat yang sama dalam 1 menit ditanyakan; setoran kembar dari dua HP ditandai dan pengepul memutuskan |
| Nota kertas disalin belakangan, atau sesi melewati tengah malam | Pilih tanggal kejadian; harga dan potongan memakai yang berlaku pada tanggal itu |
| Nota yang sama dikoreksi dari dua HP, atau dibayar di satu HP dan dibatalkan di HP lain | Hanya koreksi pertama yang berlaku; uang yang sudah keluar ditawarkan menjadi titipan |
| Tautan nota lama dibuka setelah nota dikoreksi | Tampilkan nota penggantinya; jawaban "cocok" yang lama tidak ikut berlaku |
| Pengepul tidak setuju dengan sanggahan anggota | Pengepul membalas, dan kedua keterangan disimpan; angka tidak berubah |

## Uang dan utang

| Kasus | Solusi |
| --- | --- |
| Potongan utang lebih besar dari nilai nota | Batasi sampai nilai nota, atau sampai bagian penggarap bila lahannya bagi hasil; sisanya tetap menjadi utang |
| Pengepul membayar lebih dari tagihan | Tanya: jadikan utang anggota atau titipan untuk nota berikutnya |
| Nota dibatalkan setelah dibayar | Buat catatan pembalik; uang yang sudah keluar menjadi kelebihan bayar, bukan dihapus |
| Nota dikoreksi setelah pemilik lahan mengonfirmasi uang, atau setelah penyelesaian akhir | Status kembali ke "cukup bukti" dan selisihnya ditampilkan; penyelesaian yang selesai tidak dibuka ulang, selisihnya dicatat sebagai tambahan |
| Utang lama dari sebelum memakai aplikasi | Isi saldo awal dengan foto buku lama dan minta persetujuan anggota |
| Anggota menyangkal utang | Status "dipersoalkan": tidak dipotong otomatis sampai kedua pihak sepakat |
| Panen dititipkan ke istri, anak, atau tetangga | Nota tetap atas nama anggota; nama pengantar dan penerima uang dicatat |
| Anggota meninggal dan masih punya utang | Bekukan saldo, catat ahli waris, hentikan potongan otomatis |
| Bagian pemilik lahan dibayar sebagian | Sisa bagian tetap tampil sampai pemilik mengonfirmasi seluruhnya |
| Satu pembayaran untuk beberapa nota | Uang dibagi mulai dari nota terlama dan dicatat sebagai satu pembayaran |
| Pembayaran salah catat, salah orang, atau transfer gagal | Batalkan seluruh pembayaran itu dengan pembalik; utang yang terpotong ikut kembali |
| Anggota dinonaktifkan, tetapi uangnya belum beres | Hilang dari pilihan menimbang, tetap tampil di Belum dibayar dan daftar utang |
| Pengepul belum membayar penggarap | Batas hari setor dihitung sejak penggarap menerima uang; setelah 14 hari pemilik disarankan bertanya ke pengepul |
| Rekening pemilik berganti, atau ada yang mengaku begitu | Hanya pemilik yang bisa mengganti; penggarap mendapat kabar dan melihat label "baru diganti" |
| Pemilik salah menekan "Uang diterima" | Konfirmasi bisa dibatalkan dengan alasan, dan jejaknya tetap ada |
| Setoran lebih besar dari bagian pemilik | Diterima; kelebihannya ditawarkan untuk nota berikutnya |
| Bagi tiga tidak pas bila ditulis 33,33% | Dihitung tepat sepertiga; bagi dua, tiga, empat, dan lima tersedia sebagai pilihan |
| Uang kasbon dicatat sudah diserahkan, tetapi penggarap belum menerimanya | Sisa kasbon baru bertambah setelah penggarap menekan "Uang diterima"; bila berbeda, statusnya "berselisih" |
| Permintaan kasbon tidak dijawab | Diingatkan pada hari ke-2, lalu ditutup setelah 7 hari; saldo tidak berubah |
| Punya kasbon ke pemilik lahan dan utang ke pengepul sekaligus | Dua saldo terpisah; pemilik dan pengepul tidak saling melihat, dan tidak ada yang dipotong dua kali |
| Cicilan kasbon lebih besar dari hasil bulan itu | Tawaran cicilan tidak melebihi bagian penggarap, dan boleh diisi 0 |
| Foto kesepakatan kasbon berbeda dengan angka yang dicatat | Angka tidak berubah sendiri; salah satu pihak menanyakan, lalu catatannya dibatalkan dan dibuat ulang bila salah |
| Penggarap tanpa HP meminjam ke pemilik | Tanda terima kertas difoto, dengan label "di kertas" |

## Tanpa sinyal dan masalah HP

| Kasus | Solusi |
| --- | --- |
| Dua HP membayar nota yang sama | Simpan keduanya, tandai "mungkin dibayar dua kali", pemilik bisnis memutuskan; jangan menimpa salah satunya |
| Jam HP salah | Simpan jam HP dan jam server; tandai bila selisihnya lebih dari 10 menit |
| HP hilang sebelum data terkirim | Kirim otomatis begitu ada sinyal, tampilkan jumlah yang belum terkirim; nota di WA anggota menjadi cadangan |
| Aplikasi tertutup di tengah timbang | Simpan draf setiap satu timbangan, lalu tawarkan untuk melanjutkan |
| Memori HP penuh | Angka tetap tersimpan, foto dikecilkan, dan pengguna diperingatkan sebelum penuh |
| Nomor nota sama dari dua HP | Nomor memuat kode HP, misalnya A-0012 dan B-0012 |
| Server menolak kiriman, misalnya lahan sudah ditutup | Masuk ke daftar "perlu tindakan", tidak pernah dihapus diam-diam |
| Aplikasi versi lama | Server tetap menerima format lama; pembaruan wajib menunggu semua data terkirim |
| HP dicuri dan akunnya masih terbuka | Keluarkan HP itu dari HP lain; data yang telanjur tersimpan di sana tidak bisa dihapus dari jauh |
| Foto belum terkirim, tetapi catatannya sudah | Tampilkan "foto sedang dikirim", bukan "tanpa foto" |
| Server dijeda, penuh, atau gangguan | Pencatatan tetap jalan di HP; cadangan harian wajib ada sebelum data uang sungguhan masuk |
| Huruf HP dibesarkan | Semua layar diuji dengan huruf 2 kali lebih besar |
| WhatsApp tidak terpasang | Pakai menu berbagi bawaan HP |

## Akun dan akses

| Kasus | Solusi |
| --- | --- |
| Nomor WA anggota berganti atau dipakai orang lain | Tautan terikat ke data anggota, bukan nomor; tautan lama bisa dimatikan |
| Tautan nota diteruskan ke orang lain | Tautan acak, hanya menampilkan satu nota tanpa saldo utang, dan mati setelah 30 hari |
| Satu orang punya beberapa peran | Satu akun dengan tombol ganti peran |
| Pemilik menggarap kebunnya sendiri | Mode Kebun tanpa bagi hasil; seluruh nilai penjualan menjadi bagian pemilik |
| Pengepul sekaligus pemilik atau penggarap lahan itu | Nota diberi label "pihak yang sama", sehingga tidak dianggap pembenaran dari pihak luar |
| Nama anggota kembar | Tampilkan julukan dan empat angka terakhir nomor WA |
| Anggota tercatat dua kali | Fitur gabungkan, bisa dibatalkan (menyusul) |
| Satu HP dipakai bergantian | PIN per pengguna (menyusul) |
| Petugas yang berhenti masih menyimpan data di HP | Akses ditutup saat HP tersambung; aplikasi wajib tersambung minimal sekali dalam 7 hari (menyusul, bersama peran petugas) |
| Akun Google hilang atau lupa kata sandi | Masuk lewat akun Google cadangan yang sudah ditautkan |
| Undangan dibuka orang lain, atau anggota dan penggarap berganti akun | Lepaskan akun, lalu undang ulang; nota, utang, dan garapan tidak berubah |
| Pihak yang harus menyetujui tidak punya akun atau sudah meninggal | Persetujuan di kertas difoto, dengan nama wakil dan label "di kertas" |
| Usaha pengepul diteruskan keluarganya | Pemilik bisnis dialihkan ke akun baru dengan persetujuan (menyusul) |
| Pemilik lahan diwakili anak atau pasangannya | Akses wakil yang hanya bisa melihat, atau juga mengonfirmasi uang (menyusul) |

## Kebun dan bukti

| Kasus | Solusi |
| --- | --- |
| Pengepul tidak memberi nota | Laporan berstatus merah; pemilik boleh menerima dengan alasan, tetapi labelnya tetap "tanpa nota" |
| Foto nota buram | Minta foto ulang sebelum dikirim; pemilik bisa mengisi angka yang terbaca |
| Harga belum keluar, padahal pemilik menunggu laporan | Kg tetap dilaporkan; nilainya "menunggu harga", bukan nol, dan tidak ikut penghasilan bersih |
| Penggarap tidak punya smartphone | Foto nota dikirim lewat WA; pemilik mencatatnya, dan nama pencatat ditampilkan |
| Kode lahan dipakai untuk panen yang bukan dari lahan itu | Penggarap mendapat kabar dan bisa menolak; nota tidak dihitung sampai pengepul menjelaskan |
| Penggarap membenarkan notanya sendiri lewat tautan pengepul | Tautan hanya dikirim pemilik, ke nomor yang sudah ia hubungi (menyusul, bersama fitur pembenaran) |
| Nota yang sama dilaporkan dua kali | Cocokkan foto, tanggal, kg, dan harga; tandai kemungkinan ganda |
| Satu pemilik punya banyak lahan, komoditasnya bisa berbeda | Satu akun tanpa batas jumlah lahan; rupiah dijumlahkan, kg karet dan sawit dipisah, dan laporan bisa per lahan atau gabungan |
| Satu penggarap menggarap beberapa kebun, pemiliknya bisa berbeda | Satu akun dengan beberapa garapan; kebun dipilih sebelum mencatat, bagi hasil dihitung per kebun, dan tiap pemilik hanya melihat kebunnya |
| Satu nota dilaporkan penuh di dua kebun | Server mencocokkan nota di semua kebun penggarap itu; keduanya ditandai tanpa membuka data kebun lain |
| Satu nota berisi hasil beberapa kebun atau orang | Bagi kg per lahan; jumlahnya tidak boleh melebihi nota |
| Panen dijual bertahap, atau beberapa panen dijual sekaligus | Panen dan nota boleh saling terhubung lebih dari satu; sisa yang belum terjual tetap tampil |
| Panen ditahan karena harga turun, atau hasil dicuri | Penggarap mengisi "ditahan" atau "hilang" dengan foto; pengingat menyesuaikan, pemilik tetap melihatnya |
| Tanaman belum menghasilkan | Hasil wajar kosong, tanpa persentase dan tanpa tanda merah, sampai panen pertama |
| Lahan milik beberapa ahli waris | Tiap pemilik punya porsi, jumlahnya harus 100% (menyusul) |
| Satu lahan berisi karet dan sawit | Pisahkan menjadi dua blok, masing-masing dengan patokan sendiri (menyusul) |
| Pemilik tinggal di zona waktu lain | Waktu selalu ditampilkan menurut lokasi lahan (menyusul) |
| Penjualan yang sama dicatat pengepul dan penggarap | Hanya satu yang dihitung, dan nota dari pengepul didahulukan |
| Lupa memindai kode kebun sebelum nota dikunci | Nota bisa dihubungkan susulan; berat, harga, dan pembayaran tidak berubah |
| Panen lama baru dijual setelah penggarap diganti | Tetap menjadi hak penggarap lama, dengan bagi hasil pada waktu panen |
| Penggarap ingin berhenti, tetapi pemilik tidak menjawab | Penggarap bisa mengajukan sendiri; setelah 14 hari garapan boleh dihentikan dan angkanya tetap belum sepakat |
| Pemilik lahan meninggal | Riwayat dibekukan sampai ahli waris disepakati; pengalihannya dikerjakan manual dulu (menyusul) |
| Dua penggarap dalam satu lahan, dan hanya satu yang bekerja | Capaian dan pengingat dihitung per penggarap menurut luas bagiannya |
| Penggarap mulai atau lahan istirahat di tengah bulan | Hasil wajar dihitung menurut hari aktif, sehingga tidak otomatis merah |
| Panen bulan ini dijual bulan depan | Status "menunggu dijual", dan kg yang belum terjual ditampilkan |
| Hasil beberapa kebun tercampur sebelum ditimbang | Pembagiannya diusulkan aplikasi dan diberi label "kg perkiraan" |
| Getah menyusut karena disimpan | Dibandingkan dengan susut yang biasa di kebun itu; tidak langsung merah |
| Kamera rusak atau HP mati saat panen | Boleh dicatat belakangan dengan alasan dan label "tanpa foto"; jumlahnya terlihat di ringkasan 3 bulan |
| Hasil ditimbang atau difoto jauh dari kebun | Pemilik menambah titik tempat kumpul; foto di sekitarnya tidak ditandai |
| Luas kebun diubah | Berlaku mulai bulan berjalan; penilaian bulan lama tidak berubah |
| Penggarap dibayar upah, bukan bagi hasil | Bagian pemilik 100%, dan upah dicatat sebagai biaya kebun |
| Lahan disewa dengan harga tetap, atau yang dibagi getahnya | Perlu cara hitung tersendiri (menyusul) |
| Pemilik lama mengonfirmasi uang, sehingga setoran terlihat terlambat | Poin memakai hari penggarap mengirim, bukan hari pemilik mengonfirmasi |
| Tidak ada panen seminggu karena hujan atau sakit | Jawaban "tidak panen" dengan alasan tetap dihitung tepat |
| Poin tinggi, tetapi hasil kebun jauh di bawah wajar | Keduanya tampil berdampingan, dan bonus ditahan sampai alasannya diterima |
| Penggarap memecah satu panen menjadi banyak catatan demi poin | Yang dinilai adalah bagian yang tepat waktu, jadi nilainya tidak naik |
| Aturan bonus diubah di tengah bulan | Berlaku mulai bulan berikutnya |
| Catatan dikoreksi setelah bulan poin ditutup | Nilai dan bonus yang sudah ditutup tidak berubah |
| Hasil panen hilang atau dirampas di perjalanan ke pengepul | Kg yang hilang dicatat dengan foto atau surat laporan, dan pemilik mendapat kabar hari itu juga |

Tiga keadaan lain juga harus diputuskan sikapnya. Bila lokasi HP tidak terbaca, laporan ditandai "lokasi tidak tersedia" tetapi tidak otomatis merah. Bila pemilik tidak merespons, statusnya tetap kuning dan pengingat dikirim pada hari ke-3 dan ke-7. Bila pemilik berkata uang belum diterima padahal ada bukti transfer, statusnya "berselisih" dan kedua bukti disimpan.

Kasus lahan berhenti, penggarap diganti, dan penyelesaian akhir ada di rancangan utama.

## Yang berubah di rancangan data

- Kualitas, potongan, dan harga pindah dari nota ke tiap timbangan.
- Nota dan lahan dihubungkan lewat nota\_lahan, sehingga satu nota bisa dibagi ke beberapa lahan.
- Aturan potongan disimpan sebagai pengaturan, dan rinciannya disalin ke tiap timbangan.
- Buku kas mencatat dua pasangan pihak: pengepul dan anggota, serta penggarap dan pemilik lahan.
- Nota mendapat status: draf, harga menyusul, terkunci, dibatalkan.
- Satu panen bisa terhubung ke beberapa nota, dan sebaliknya.
- Buku kas menerima jenis baru: uang muka, titipan, cicilan tunai, bagian pemilik, penggantian biaya, pinjaman, pembulatan, dan pembalik.
- Setiap catatan menyimpan jam HP, jam server, dan kode HP.
- Nota bisa memuat penyesuaian rupiah, misalnya ongkos angkut atau bonus.
- Rekening pemilik disimpan di aplikasi, dan hanya pemilik yang bisa menggantinya.
- Nota kebun yang ganda menunjuk ke nota aslinya dan tidak ikut dihitung.
- Penggarap bisa dibayar dengan bagi hasil atau upah.
- Kasbon punya tahap sendiri: diajukan, dijawab, diserahkan, lalu diterima.
- Poin rajin disimpan per garapan per bulan dan tidak berubah setelah bulan ditutup.

Setiap kasus wajib dijadikan satu uji sebelum rilis pertama, kecuali yang bertanda (menyusul).

## Yang masih dugaan

- **Ongkos angkut dan bonus di nota** belum saya temukan buktinya di penelitian. Tanyakan ke satu pengepul karet dan satu pengepul sawit.
- **Batas 20%, 3 hari, 7 hari, 14 hari, dan 30 hari** adalah usulan untuk memulai.
- **Pilihan bagi dua sampai bagi lima** berasal dari [penelitian di Kampar, Riau](https://ejournal.uin-suska.ac.id/index.php/al-iqtishad/article/viewFile/6810/3908). Daerah lain bisa berbeda.
