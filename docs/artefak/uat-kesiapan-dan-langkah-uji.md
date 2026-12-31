# UAT BukuTimbang: kesiapan dan langkah uji

30 Des 2026 · @Bams

## Kesiapan

**UAT gelombang 1 hanya untuk APK perbaikan 30 Desember pukul 22.09 (commit 38c7b51): Mode Pengepul, satu HP, akun contoh, tanpa server. Jangan memakai APK dari main sebelum perbaikan ini digabung.** Mode Kebun antar-HP, login Google, dan kirim data belum siap.

| Pemeriksaan pada 30 Desember 2026 | Hasil |
| --- | --- |
| Tes otomatis | 465 lulus, 0 gagal |
| Pemeriksaan kode (`flutter analyze`) | 0 error, 2 catatan info |
| APK debug | Versi 1.0.0 (1), dibuat 30 Desember pukul 22.09, sekitar 207 MB |
| Angka uang dan berat di P06 dan P11–P23 | Cocok pada uji otomatis |
| Emulator Android 14 | Angka P06 dan P11–P15 cocok lewat layar |
| Aplikasi dibuka di HP sungguhan | Belum pernah |
| Server, sinkron, dan hak akses antar akun | Belum diuji |

Saat laptop sangat terbebani, emulator mencatat dua galat fatal yang asalnya belum diketahui. Galat itu tidak muncul saat diulang. Bila aplikasi tertutup sendiri di HP, catat sebagai temuan Kritis.

| Yang belum bisa | Akibat untuk UAT |
| --- | --- |
| Login Google selalu dianggap batal | Pakai akun contoh |
| Pengiriman data dan foto ke server | Uji antar-HP ditunda; data hanya ada di satu HP |
| Undangan anggota dan penggarap | Alur pemilik dan penggarap di HP berbeda ditunda |
| QR kebun dan pemindai kamera | Hanya kode ketik |
| Koreksi berat dan koreksi salah anggota | Batalkan nota, lalu timbang ulang |
| Harga khusus, tanggal mundur, dan ubah potongan per timbangan | Tidak diuji |
| Menu bagikan untuk PDF dan Excel | Tidak diuji |

## Persiapan

Pakai data contoh, bukan uang atau nama anggota sungguhan. Jalankan langkah menurut nomor, karena angka di langkah berikutnya bergantung pada langkah sebelumnya.

- [ ] Siapkan satu HP Android 7 atau lebih baru.
- [ ] Aktifkan Mode pengembang dan USB debugging, lalu sambungkan HP ke laptop.
- [ ] Dari folder proyek, jalankan `~/Library/Android/sdk/platform-tools/adb install -r build/app/outputs/flutter-apk/app-debug.apk`. Bisa juga mengirim `app-debug.apk` ke HP dan membukanya.
- [ ] Catat tipe HP, versi Android, dan waktu APK dibuat.
- [ ] Jangan menghapus aplikasi selama UAT, karena semua datanya ikut hilang.
- [ ] Atur jam HP otomatis dan isi baterai lebih dari 50%.
- [ ] Tunjuk satu orang yang menekan tombol dan satu orang yang mencatat hasil.

| Data awal | Isi |
| --- | --- |
| Bisnis | Karet UAT, komoditas karet |
| Tempat dan kualitas | Rumah Yu Sri, Umum |
| Harga | Rp14.000 per kg |
| Potongan bisnis | Air 5% |
| Potongan khusus Budi | Air 3% |
| Anggota | Darto, Budi, Sari |
| Kebun 1 | Kebun Simpang, karet, 2 ha, bagi dua |
| Kebun 2 | Kebun Sungai, karet, 1,5 ha, bagi tiga |

## Gelombang 1: Mode Pengepul

- Layar bayar otomatis mengisi potong utang paling banyak. Pada P14 dan P22, ketuk “Tidak dipotong” dulu.
- Setelah koreksi, layar tetap di nota lama. Ketuk “Nota baru #2” untuk membuka penggantinya.
- Setelah nota dikunci, pesan di bawah layar menutupi tombol sekitar 4 detik.
- Tulisan “catatan belum terkirim” wajar, karena server belum ada.

| No. | Langkah | Hasil yang benar | Acuan | Hasil |
| --- | --- | --- | --- | --- |
| P00 | Pasang dan buka aplikasi. Tekan Masuk dengan Google → Setuju, tutup, lalu buka lagi | Masuk memakai akun contoh dan aplikasi tidak tertutup sendiri. Bila gagal, hentikan UAT | UC-00, UC-01 | Belum diuji |
| P01 | Saya beli hasil kebun → Buat bisnis pertama → isi data awal → Simpan bisnis | Beranda pengepul tampil | UC-04 | Belum diuji |
| P02 | Orang → Tambah anggota → Simpan anggota, untuk Darto, Budi, dan Sari tanpa nomor WA | Ketiganya bisa dipilih saat menimbang | UC-05 | Belum diuji |
| P03 | Atur → Rencana harga → Atur harga. Isi Rp14.000 untuk 5 hari, lalu ulangi untuk 7 hari | 5 hari ditolak, 7 hari tersimpan | UC-06 | Belum diuji |
| P04 | Isi harga Rp1.400, lalu batalkan | Harga lama dan baru ditanyakan berdampingan | UC-06 | Belum diuji |
| P05 | Atur → Aturan potongan → Tambah potongan → Persen (%). Isi Air 5% untuk bisnis dan Air 3% untuk Budi, dengan “Berlaku untuk” Anggota | Contoh 100 kg menunjukkan potongan 5 kg dan 3 kg | UC-07 | Belum diuji |
| P06 | Timbang sekarang → Mulai timbang → Darto. Isi 52,4 lalu 47,6, masing-masing dengan Tambah timbangan | Netto 95 kg, total Rp1.330.000 | UC-08 | Belum diuji |
| P07 | Tutup paksa aplikasi, lalu buka lagi | Draf Darto dengan 2 timbangan bisa dilanjutkan | UC-08 | Belum diuji |
| P08 | Selesai & cek nota → ketuk Kunci nota dua kali cepat | Hanya ada satu nota terkunci, dan angkanya tidak bisa diubah | UC-09 | Belum diuji |
| P09 | Buat draf baru, ketik 1.250, lalu buang drafnya | Terbaca 1.250 kg, bukan 1,25 kg | UC-08 | Belum diuji |
| P10 | Buat draf dengan bruto 50 kg dan tara 60 kg, lalu buang | Ditolak dan kolom tara ditandai | UC-08 | Belum diuji |
| P11 | Orang → Darto → Lihat utang & riwayat. Tambah utang Rp500.000, lalu Bayar utang Rp200.000 | Sisa utang Rp300.000 | UC-10 | Belum diuji |
| P12 | Buka nota Darto → Bayar nota. Potong utang Rp300.000 dan sisanya tunai → Simpan pembayaran | Tunai Rp1.030.000, utang Rp0, nota lunas | UC-11 | Belum diuji |
| P13 | Riwayat pembayaran → Batalkan pembayaran → isi alasan → Batalkan sekarang | Nota belum dibayar, utang kembali Rp300.000, riwayat tetap ada | UC-11 | Belum diuji |
| P14 | Bayar nota → Tidak dipotong → tunai Rp1.430.000 → Jadikan titipan untuk nota berikutnya → Simpan pembayaran | Nota lunas dan titipan Rp100.000 | UC-11 | Belum diuji |
| P15 | Koreksi / Batalkan → Koreksi angka / anggota → alasan dan harga Rp13.000 → Simpan koreksi dan kunci. Buka Nota baru #2 → Jadikan titipan untuk nota berikutnya | Nota lama dibatalkan, nota baru Rp1.235.000, lebih bayar Rp95.000, titipan menjadi Rp195.000 | UC-13 | Belum diuji |
| P16 | Timbang dan kunci dua nota Budi: 100 kg dan 50 kg | Rp1.358.000 dan Rp679.000 | UC-07, UC-08 | Belum diuji |
| P17 | Orang → Budi → Bayar beberapa nota → ubah jumlah menjadi Rp1.500.000 → Bayar nota terpilih | Nota pertama lunas, nota kedua sisa Rp537.000 | UC-11 | Belum diuji |
| P18 | Timbang Sari 52,4 kg dan 47,6 kg → Selesai & cek nota → Harga menyusul → Beri uang muka Rp500.000 → Simpan pembayaran | Kg terkunci dan total tertulis menunggu harga, bukan Rp0 | UC-12 | Belum diuji |
| P19 | Simpan harga dan kunci nota → isi Rp14.000 → Simpan harga dan kunci nota | Total Rp1.330.000, sisa Rp830.000 | UC-12 | Belum diuji |
| P20 | Laporan → Rekap, lalu pilih sesi hari ini | 335,5 kg dan Rp4.602.000; nota yang dibatalkan tidak dihitung | UC-14 | Belum diuji |
| P21 | Laporan → Belum dibayar | Budi Rp537.000 dan Sari Rp830.000 | UC-14 | Belum diuji |
| P22 | Timbang Darto 20 kg dan kunci. Bayar nota → Tidak dipotong → Pakai titipan Rp195.000 dan tunai Rp71.000 → Simpan pembayaran | Netto 19 kg, total Rp266.000, lunas, titipan Rp0 | UC-11 | Belum diuji |
| P23 | Koreksi / Batalkan → Batalkan nota saja → isi alasan → Batalkan nota sekarang | Titipan Darto menjadi Rp266.000 | UC-13 | Belum diuji |
| P24 | Bagikan nota ke WhatsApp nomor penguji | WhatsApp terbuka dan isi nota benar. Tautan nota belum bisa dibuka tanpa server | UC-09 | Belum diuji |
| P25 | Tutup sesi timbang, lalu buka lagi dari daftar sesi | Semua nota hari itu masih ada | UC-08 | Belum diuji |

## Gelombang 2: Mode Kebun

Jangan jalankan bagian ini sekarang. Langkahnya membutuhkan server, login Google, dan undangan penggarap yang berfungsi. Tombol foto di layar panen, jual, biaya, pekerjaan kebun, dan penyelesaian juga belum mengambil foto sungguhan.

| No. | Pelaku | Langkah | Hasil yang benar | Acuan | Hasil |
| --- | --- | --- | --- | --- | --- |
| K01 | Pemilik | Daftarkan Kebun Simpang dan Kebun Sungai | Tanpa mengisi bagi hasil tidak bisa lanjut; kedua kebun tersimpan | UC-15 | Belum diuji |
| K02 | Penggarap | Setujui garapan kedua kebun | Kode kebun baru terbit setelah disetujui | UC-15 | Belum diuji |
| K03 | Penggarap | Tekan Panen | Harus memilih kebun sebelum memotret | UC-17 | Belum diuji |
| K04 | Penggarap | Catat panen Kebun Simpang dengan foto | Panen tersimpan dengan waktu dan foto | UC-17 | Belum diuji |
| K05 | Penggarap | Isi penjualan Simpang hari ini: 95 kg, Rp14.000, total nota Rp1.300.000 | Muncul tanda hitungan tidak cocok | UC-17 | Belum diuji |
| K06 | Penggarap | Perbaiki total menjadi Rp1.330.000 lalu kirim | Bagian pemilik dan penggarap masing-masing Rp665.000 | UC-17 | Belum diuji |
| K07 | Penggarap | Catat nota kemarin 95 kg senilai Rp1.330.000: Simpang 60 kg dan Sungai 35 kg | Nilai Rp840.000 dan Rp490.000; bagian pemilik Rp420.000 dan Rp163.333 | UC-17 | Belum diuji |
| K08 | Penggarap | Kirim uang Rp400.000 untuk nota K06 | Belum mengurangi sisa sebelum dikonfirmasi pemilik | UC-18 | Belum diuji |
| K09 | Pemilik | Konfirmasi uang K08 | Sisa Rp265.000, status Cukup bukti | UC-18 | Belum diuji |
| K10 | Pemilik | Batalkan konfirmasi dengan alasan, lalu konfirmasi lagi | Sisa kembali Rp665.000, lalu Rp265.000; jejaknya tetap ada | UC-18 | Belum diuji |
| K11 | Pemilik | Buka beranda dan rincian Kebun Simpang | Realita 155 kg bila kedua nota berada di bulan yang sama; hasil wajar menurut hari aktif | UC-19 | Belum diuji |
| K12 | Penggarap | Catat biaya Simpang Rp1.000.000, dibagi dua, dibayar penggarap | Belum masuk laporan sebelum disetujui | UC-22 | Belum diuji |
| K13 | Pemilik | Setujui biaya K12, lalu buka laporan bersih Simpang | Penggantian Rp500.000; bersih Rp585.000 | UC-22, UC-23 | Belum diuji |
| K14 | Pemilik | Tandai satu pekerjaan kebun selesai | Jadwal berikutnya dihitung dari tanggal selesai | UC-21 | Belum diuji |
| K15 | Keduanya | Ajukan kasbon Rp500.000, setujui Rp300.000, serahkan, lalu terima | Sisa kasbon Rp300.000 baru muncul setelah penggarap menerima | UC-33 | Belum diuji |
| K16 | Penggarap | Isi cicilan kasbon Rp350.000 | Ditolak; paling besar Rp300.000 | UC-33 | Belum diuji |
| K17 | Pemilik | Periksa semua layar pemilik | Utang penggarap ke pengepul tidak tampil | UC-18 | Belum diuji |
| K18 | Keduanya | Hentikan garapan Kebun Sungai | Kode Sungai mati; Kebun Simpang tetap bisa dipakai | UC-24 | Belum diuji |

## Tanpa sinyal dan keadaan HP

Pada gelombang 1, jalankan S01, S02, dan S06 saja. S03, S04, S05, S07, dan S08 masuk gelombang 2.

| No. | Langkah | Hasil yang benar | Acuan | Hasil |
| --- | --- | --- | --- | --- |
| S01 | Nyalakan mode pesawat, lalu timbang, kunci, dan bayar satu nota | Semua tersimpan di HP dan nota bisa dibuka lagi | UC-02 | Belum diuji |
| S02 | Mulai ulang HP dalam mode pesawat | Mode terakhir terbuka dan nota S01 masih ada | UC-01, UC-02 | Belum diuji |
| S03 | Matikan mode pesawat | Catatan terkirim sekali; jumlah belum terkirim kembali nol | UC-02 | Belum diuji |
| S04 | Buka data yang sama di HP kedua | Angka di kedua HP sama | UC-02 | Belum diuji |
| S05 | Bayar nota yang sama dari dua HP tanpa sinyal, lalu sambungkan | Keduanya tersimpan dan ditandai “mungkin dibayar dua kali” | UC-11 | Belum diuji |
| S06 | Besarkan huruf HP 2 kali, lalu ulangi P06, P08, dan P12 | Angka dan tombol utama tidak terpotong | UC-00 | Belum diuji |
| S07 | Tolak izin kamera dan lokasi saat mencatat panen | Aplikasi tidak tertutup; panen bisa disimpan dengan alasan | UC-17 | Belum diuji |
| S08 | Tekan Keluar saat masih ada catatan belum terkirim | Muncul peringatan berisi jumlah catatan | UC-01 | Belum diuji |

## Cara mencatat temuan

Isi kolom Hasil dengan Lulus, Gagal, atau Tidak bisa diuji. Untuk hasil Gagal, tambahkan satu baris di bawah beserta tangkapan layar.

| Tingkat | Artinya |
| --- | --- |
| Kritis | Uang atau berat salah, catatan hilang atau ganda, atau data terlihat oleh orang yang tidak berhak |
| Tinggi | Pekerjaan utama tidak bisa diselesaikan |
| Sedang | Pekerjaan selesai, tetapi membingungkan atau perlu jalan lain |
| Rendah | Tulisan atau tampilan kurang rapi |

| No. langkah | HP dan versi | Yang terjadi | Yang seharusnya | Tingkat | Status |
| --- | --- | --- | --- | --- | --- |
|  |  |  |  |  |  |

## Syarat lulus UAT

UAT lulus bila semua syarat ini terpenuhi:

- Tidak ada temuan Kritis atau Tinggi yang masih terbuka.
- Semua angka uang dan berat sama persis dengan kolom Hasil yang benar.
- Setiap temuan Sedang punya keputusan: diperbaiki sekarang atau setelah rilis.
- Langkah yang gagal sudah diulang pada build perbaikan, beserta langkah lain yang memakai angka yang sama.
- Langkah “Tidak bisa diuji” disebutkan alasannya dan tidak dihitung lulus.

Keputusan akhir dibuat Bams.
