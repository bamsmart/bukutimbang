# BukuTimbang: edge case dan use case-nya

Setiap kasus di [edge-cases.md](../edge-cases.md) wajib punya satu uji di use case berikut. Delapan kasus belum punya use case, karena ditunda setelah rilis pertama.

## Timbang dan hitungan

| Kasus | Use case |
| --- | --- |
| Salah ketik, 524 kg padahal 52,4 kg | [UC-08](UC-08-catat-timbang.md) |
| Tara lebih besar dari bruto, atau potongan melebihi berat | [UC-08](UC-08-catat-timbang.md) |
| Salah pilih anggota, nota sudah terkunci | [UC-13](UC-13-koreksi-nota.md) |
| Harga berubah saat sesi berjalan | [UC-06](UC-06-rencana-harga.md), [UC-08](UC-08-catat-timbang.md) |
| Harga pabrik belum keluar | [UC-12](UC-12-harga-menyusul.md) |
| Dua kualitas dalam satu setoran | [UC-08](UC-08-catat-timbang.md) |
| Beberapa aturan potongan berlaku sekaligus | [UC-07](UC-07-atur-potongan.md) |
| Aturan potongan diubah saat HP lain tanpa sinyal | [UC-07](UC-07-atur-potongan.md) |
| Satu setoran dari dua lahan | [UC-16](UC-16-hubungkan-nota-ke-lahan.md) |
| Lahan karet dipindai di bisnis sawit, atau sebaliknya | [UC-16](UC-16-hubungkan-nota-ke-lahan.md) |
| Uang tunai dibulatkan | [UC-11](UC-11-bayar-nota.md) |
| Berat ribuan ditulis 1.250 | [UC-08](UC-08-catat-timbang.md), [UC-17](UC-17-laporkan-panen.md) |
| Harga kelebihan atau kekurangan satu nol | [UC-06](UC-06-rencana-harga.md) |
| Harga atau timbangan salah dan banyak nota terkena | [UC-13](UC-13-koreksi-nota.md) |
| Satu orang mendapat harga khusus | [UC-08](UC-08-catat-timbang.md) |
| Ongkos angkut dipotong, atau bonus ditambah, dalam rupiah | [UC-08](UC-08-catat-timbang.md), [UC-17](UC-17-laporkan-panen.md) |
| Setoran atau karung yang sama tercatat dua kali | [UC-08](UC-08-catat-timbang.md) |
| Nota kertas disalin belakangan, atau sesi melewati tengah malam | [UC-08](UC-08-catat-timbang.md) |
| Nota yang sama dikoreksi dari dua HP, atau dibayar di satu HP dan dibatalkan di HP lain | [UC-13](UC-13-koreksi-nota.md) |
| Tautan nota lama dibuka setelah nota dikoreksi | [UC-09](UC-09-kunci-dan-bagikan-nota.md) |
| Pengepul tidak setuju dengan sanggahan anggota | [UC-09](UC-09-kunci-dan-bagikan-nota.md) |

## Uang dan utang

| Kasus | Use case |
| --- | --- |
| Potongan utang lebih besar dari nilai nota | [UC-11](UC-11-bayar-nota.md) |
| Pengepul membayar lebih dari tagihan | [UC-11](UC-11-bayar-nota.md) |
| Nota dibatalkan setelah dibayar | [UC-13](UC-13-koreksi-nota.md) |
| Nota dikoreksi setelah pemilik lahan mengonfirmasi uang, atau setelah penyelesaian akhir | [UC-13](UC-13-koreksi-nota.md), [UC-18](UC-18-periksa-laporan-dan-uang.md), [UC-24](UC-24-lahan-berhenti-dan-ganti-penggarap.md) |
| Utang lama dari sebelum memakai aplikasi | [UC-10](UC-10-utang-dan-cicilan.md) |
| Anggota menyangkal utang | [UC-10](UC-10-utang-dan-cicilan.md) |
| Panen dititipkan ke istri, anak, atau tetangga | [UC-08](UC-08-catat-timbang.md), [UC-11](UC-11-bayar-nota.md) |
| Anggota meninggal dan masih punya utang | [UC-10](UC-10-utang-dan-cicilan.md) |
| Bagian pemilik lahan dibayar sebagian | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Satu pembayaran untuk beberapa nota | [UC-11](UC-11-bayar-nota.md) |
| Pembayaran salah catat, salah orang, atau transfer gagal | [UC-11](UC-11-bayar-nota.md) |
| Anggota dinonaktifkan, tetapi uangnya belum beres | [UC-05](UC-05-kelola-dan-undang-anggota.md) |
| Pengepul belum membayar penggarap | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Rekening pemilik berganti, atau ada yang mengaku begitu | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Pemilik salah menekan "Uang diterima" | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Setoran lebih besar dari bagian pemilik | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Bagi tiga tidak pas bila ditulis 33,33% | [UC-15](UC-15-daftarkan-lahan.md) |
| Uang kasbon dicatat sudah diserahkan, tetapi penggarap belum menerimanya | [UC-33](UC-33-kasbon-ke-pemilik-lahan.md) |
| Permintaan kasbon tidak dijawab | [UC-33](UC-33-kasbon-ke-pemilik-lahan.md) |
| Punya kasbon ke pemilik lahan dan utang ke pengepul sekaligus | [UC-33](UC-33-kasbon-ke-pemilik-lahan.md), [UC-11](UC-11-bayar-nota.md) |
| Cicilan kasbon lebih besar dari hasil bulan itu | [UC-33](UC-33-kasbon-ke-pemilik-lahan.md) |
| Foto kesepakatan kasbon berbeda dengan angka yang dicatat | [UC-33](UC-33-kasbon-ke-pemilik-lahan.md), [UC-10](UC-10-utang-dan-cicilan.md) |
| Penggarap tanpa HP meminjam ke pemilik | [UC-33](UC-33-kasbon-ke-pemilik-lahan.md) |

## Tanpa sinyal dan masalah HP

| Kasus | Use case |
| --- | --- |
| Dua HP membayar nota yang sama | [UC-11](UC-11-bayar-nota.md) |
| Jam HP salah | [UC-02](UC-02-kerja-tanpa-sinyal.md) |
| HP hilang sebelum data terkirim | [UC-02](UC-02-kerja-tanpa-sinyal.md) |
| Aplikasi tertutup di tengah timbang | [UC-08](UC-08-catat-timbang.md) |
| Memori HP penuh | [UC-02](UC-02-kerja-tanpa-sinyal.md) |
| Nomor nota sama dari dua HP | [UC-09](UC-09-kunci-dan-bagikan-nota.md) |
| Server menolak kiriman, misalnya lahan sudah ditutup | [UC-02](UC-02-kerja-tanpa-sinyal.md) |
| Aplikasi versi lama | [UC-02](UC-02-kerja-tanpa-sinyal.md) |
| HP dicuri dan akunnya masih terbuka | [UC-01](UC-01-masuk-dan-pilih-peran.md) |
| Foto belum terkirim, tetapi catatannya sudah | [UC-02](UC-02-kerja-tanpa-sinyal.md), [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Server dijeda, penuh, atau gangguan | [UC-02](UC-02-kerja-tanpa-sinyal.md) |
| Huruf HP dibesarkan | [UC-00](UC-00-fondasi.md) |
| WhatsApp tidak terpasang | [UC-09](UC-09-kunci-dan-bagikan-nota.md) |

## Akun dan akses

| Kasus | Use case |
| --- | --- |
| Nomor WA anggota berganti atau dipakai orang lain | [UC-05](UC-05-kelola-dan-undang-anggota.md) |
| Tautan nota diteruskan ke orang lain | [UC-09](UC-09-kunci-dan-bagikan-nota.md) |
| Satu orang punya beberapa peran | [UC-01](UC-01-masuk-dan-pilih-peran.md) |
| Pemilik menggarap kebunnya sendiri | [UC-15](UC-15-daftarkan-lahan.md) |
| Pengepul sekaligus pemilik atau penggarap lahan itu | [UC-16](UC-16-hubungkan-nota-ke-lahan.md) |
| Nama anggota kembar | [UC-05](UC-05-kelola-dan-undang-anggota.md) |
| Anggota tercatat dua kali | Belum ada, menyusul |
| Satu HP dipakai bergantian | [UC-26](UC-26-petugas-timbang.md) |
| Petugas yang berhenti masih menyimpan data di HP | [UC-26](UC-26-petugas-timbang.md) |
| Akun Google hilang atau lupa kata sandi | [UC-01](UC-01-masuk-dan-pilih-peran.md) |
| Undangan dibuka orang lain, atau anggota dan penggarap berganti akun | [UC-05](UC-05-kelola-dan-undang-anggota.md), [UC-15](UC-15-daftarkan-lahan.md) |
| Pihak yang harus menyetujui tidak punya akun atau sudah meninggal | [UC-15](UC-15-daftarkan-lahan.md), [UC-24](UC-24-lahan-berhenti-dan-ganti-penggarap.md) |
| Usaha pengepul diteruskan keluarganya | Belum ada, menyusul |
| Pemilik lahan diwakili anak atau pasangannya | Belum ada, menyusul |

## Kebun dan bukti

| Kasus | Use case |
| --- | --- |
| Pengepul tidak memberi nota | [UC-17](UC-17-laporkan-panen.md), [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Foto nota buram | [UC-17](UC-17-laporkan-panen.md) |
| Harga belum keluar, padahal pemilik menunggu laporan | [UC-17](UC-17-laporkan-panen.md), [UC-23](UC-23-laporan-penghasilan-bersih.md) |
| Penggarap tidak punya smartphone | [UC-15](UC-15-daftarkan-lahan.md), [UC-17](UC-17-laporkan-panen.md) |
| Kode lahan dipakai untuk panen yang bukan dari lahan itu | [UC-16](UC-16-hubungkan-nota-ke-lahan.md) |
| Penggarap membenarkan notanya sendiri lewat tautan pengepul | [UC-29](UC-29-pembenaran-nota-luar.md) |
| Nota yang sama dilaporkan dua kali | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Satu pemilik punya banyak lahan, komoditasnya bisa berbeda | [UC-15](UC-15-daftarkan-lahan.md), [UC-19](UC-19-hasil-wajar-dan-realita.md), [UC-23](UC-23-laporan-penghasilan-bersih.md) |
| Satu penggarap menggarap beberapa kebun, pemiliknya bisa berbeda | [UC-15](UC-15-daftarkan-lahan.md), [UC-17](UC-17-laporkan-panen.md), [UC-18](UC-18-periksa-laporan-dan-uang.md), [UC-24](UC-24-lahan-berhenti-dan-ganti-penggarap.md) |
| Satu nota dilaporkan penuh di dua kebun | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Satu nota berisi hasil beberapa kebun atau orang | [UC-17](UC-17-laporkan-panen.md) |
| Panen dijual bertahap, atau beberapa panen dijual sekaligus | [UC-17](UC-17-laporkan-panen.md) |
| Panen ditahan karena harga turun, atau hasil dicuri | [UC-17](UC-17-laporkan-panen.md), [UC-20](UC-20-kabar-dan-jadwal-kosong.md) |
| Tanaman belum menghasilkan | [UC-19](UC-19-hasil-wajar-dan-realita.md) |
| Lahan milik beberapa ahli waris | Belum ada, menyusul |
| Satu lahan berisi karet dan sawit | Belum ada, menyusul |
| Pemilik tinggal di zona waktu lain | Belum ada, menyusul |
| Penjualan yang sama dicatat pengepul dan penggarap | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Lupa memindai kode kebun sebelum nota dikunci | [UC-16](UC-16-hubungkan-nota-ke-lahan.md) |
| Panen lama baru dijual setelah penggarap diganti | [UC-24](UC-24-lahan-berhenti-dan-ganti-penggarap.md) |
| Penggarap ingin berhenti, tetapi pemilik tidak menjawab | [UC-24](UC-24-lahan-berhenti-dan-ganti-penggarap.md) |
| Pemilik lahan meninggal | Belum ada, menyusul |
| Dua penggarap dalam satu lahan, dan hanya satu yang bekerja | [UC-19](UC-19-hasil-wajar-dan-realita.md), [UC-20](UC-20-kabar-dan-jadwal-kosong.md) |
| Penggarap mulai atau lahan istirahat di tengah bulan | [UC-19](UC-19-hasil-wajar-dan-realita.md) |
| Panen bulan ini dijual bulan depan | [UC-19](UC-19-hasil-wajar-dan-realita.md) |
| Hasil beberapa kebun tercampur sebelum ditimbang | [UC-17](UC-17-laporkan-panen.md) |
| Getah menyusut karena disimpan | [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Kamera rusak atau HP mati saat panen | [UC-17](UC-17-laporkan-panen.md) |
| Hasil ditimbang atau difoto jauh dari kebun | [UC-15](UC-15-daftarkan-lahan.md), [UC-18](UC-18-periksa-laporan-dan-uang.md) |
| Luas kebun diubah | [UC-15](UC-15-daftarkan-lahan.md) |
| Penggarap dibayar upah, bukan bagi hasil | [UC-15](UC-15-daftarkan-lahan.md), [UC-22](UC-22-biaya-kebun.md) |
| Lahan disewa dengan harga tetap, atau yang dibagi getahnya | Belum ada, menyusul |
| Pemilik lama mengonfirmasi uang, sehingga setoran terlihat terlambat | [UC-32](UC-32-poin-rajin-penggarap.md) |
| Tidak ada panen seminggu karena hujan atau sakit | [UC-32](UC-32-poin-rajin-penggarap.md), [UC-20](UC-20-kabar-dan-jadwal-kosong.md) |
| Poin tinggi, tetapi hasil kebun jauh di bawah wajar | [UC-32](UC-32-poin-rajin-penggarap.md) |
| Penggarap memecah satu panen menjadi banyak catatan demi poin | [UC-32](UC-32-poin-rajin-penggarap.md) |
| Aturan bonus diubah di tengah bulan | [UC-32](UC-32-poin-rajin-penggarap.md) |
| Catatan dikoreksi setelah bulan poin ditutup | [UC-32](UC-32-poin-rajin-penggarap.md) |
| Hasil panen hilang atau dirampas di perjalanan ke pengepul | [UC-17](UC-17-laporkan-panen.md) |
