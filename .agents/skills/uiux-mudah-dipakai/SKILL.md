---
name: uiux-mudah-dipakai
description: Pakai saat membuat, mengubah, atau memeriksa layar, alur, formulir, dan teks BukuTimbang, supaya orang yang jarang memakai aplikasi bisa menyelesaikan tugasnya tanpa dibantu.
---

# UI/UX yang mudah dipakai: BukuTimbang

Skill ini mengatur **apa yang tampil dan urutannya**. Warna, ukuran, dan performa ada di `flutter-lightweight-ui`. Cara menulis teks ke `app_id.arb` ada di `flutter-localization`. Bila use case mewajibkan sesuatu, use case yang menang: pindahkan tempatnya, jangan hapus.

## Wajib dibaca sebelum mendesain

Setiap kali mendesain atau mengubah fitur, baca dulu:

1. [references/periksa-kemudahan.md](references/periksa-kemudahan.md): kesalahan yang sudah ditemukan di layar BukuTimbang dan perbaikannya. Jangan mengulanginya di fitur baru, dan perbaiki bila layar yang disentuh ada di daftar itu.
2. `docs/desain/README.md`: warna, ukuran, dan gambar layar acuan.
3. Use case fiturnya di `docs/usecase/`.

Sebutkan di laporan temuan mana yang dipakai sebagai acuan. Setelah layar diperbaiki atau ada temuan baru, perbarui `references/periksa-kemudahan.md` beserta tanggalnya. Isinya keadaan pada tanggal pemeriksaan, jadi cocokkan dengan kode terbaru.

## Pemakainya

| Pemakai | Keadaan saat memakai | Yang paling sering dikerjakan |
| --- | --- | --- |
| Pengepul | Berdiri, satu tangan, orang mengantre | Timbang, lalu bayar |
| Penggarap | Di kebun tanpa sinyal, tangan kotor, layar silau, jarang memakai aplikasi | Catat panen, catat jual, kirim uang |
| Pemilik kebun | Jauh dari kebun, membuka sesekali | Lihat uang dan hasil, jawab yang perlu diperiksa |

Rancang untuk pemakai yang paling kesulitan: penggarap yang baru pertama kali membuka layar itu dan tidak dibantu siapa pun.

## Langkah kerja

1. **Tulis tugasnya dalam satu kalimat**, dari mulut pemakai: "Saya baru panen dan mau mencatatnya." Bila butuh kata "dan" untuk dua pekerjaan, pecah menjadi dua layar.
2. **Hitung isi layar**: isian, pilihan, tombol, dan ketukan sampai selesai. Bandingkan dengan batas di bawah.
3. **Kurangi** dengan urutan di "Cara mengurangi".
4. **Tulis teksnya** menurut "Kata di layar".
5. **Periksa semua keadaan** di "Keadaan yang sering terlupa".
6. **Jalankan uji orang baru**, lalu laporkan dengan format di bagian akhir.

Saat diminta memeriksa saja, kerjakan langkah 1, 2, 5, dan 6, lalu berikan usulan tanpa mengubah kode.

## Batas isi layar

| Hal | Batas |
| --- | --- |
| Pertanyaan per layar | 1, ditulis sebagai judul: "Berapa kilo?" |
| Tombol utama (terisi penuh) | 1, di bawah layar |
| Tombol lain yang langsung terlihat | 2 |
| Tugas utama di beranda | 2, sisanya masuk menu bawah atau daftar "Yang harus dikerjakan" |
| Menu bawah | 4 |
| Isian ketik pada tugas harian | 1 per langkah |
| Langkah tugas harian | 3, tidak termasuk layar "sudah tersimpan" |

Formulir pengaturan yang jarang dibuka, misalnya daftar kebun atau atur harga, boleh sampai 3 isian per langkah. Layar rincian boleh panjang, tetapi jawabannya harus ada di bagian paling atas.

Bila batas terpaksa dilewati, tulis alasannya di laporan. Jangan melewatinya diam-diam.

## Cara mengurangi

Untuk setiap isian, pilihan, dan tombol, pakai jawaban pertama yang cocok:

1. **Sudah diketahui aplikasi?** Isi sendiri: tanggal hari ini, satu-satunya kebun, harga yang berlaku, pengepul terakhir. Tampilkan hasilnya supaya bisa diperiksa.
2. **Bisa dihitung?** Hitung, jangan ditanyakan. Berat bersih = berat kotor dikurangi potongan.
3. **Hanya kadang dipakai?** Pindahkan ke satu tombol yang menyebut keadaannya, misalnya "Ada ongkos atau bonus" atau "Hasilnya hilang".
4. **Bisa ditanyakan nanti?** Tawarkan setelah tersimpan, misalnya "Isi beratnya juga".
5. **Bisa ditekan, bukan diketik?** Pakai pilihan, papan angka besar, foto, atau pemilih tanggal.
6. Bila tidak ada yang cocok, isian itu tetap di layar utama.

Angka besar jangan hanya diubah dengan tombol − dan +. Angkanya harus bisa ditekan untuk diketik.

Yang **tidak boleh** dikurangi atau disembunyikan:

- potongan, harga, pembagian uang, dan sisa utang sebelum seseorang menyetujuinya;
- bukti dan tanda yang diwajibkan `docs/kecurangan-penggarap.md`, seperti foto, waktu, dan "dicatat belakangan";
- pemberitahuan bahwa lokasi diambil atau foto dilihat orang lain.

## Kata di layar

- Pakai kata yang diucapkan orang di kebun. Kalimat paling panjang 12 kata.
- Tombol menyebut hasilnya: "Simpan panen", "Bayar Rp1.030.000". Jangan "OK", "Kirim", atau "Proses" saja.
- Sebut nama orang dan kebun: "Kirim ke Ratna", bukan "Kirim bagian pemilik".
- Tanggal ditulis "10 Januari 2027", "hari ini", atau "besok". Tidak pernah `2027-01-10` atau `YYYY-MM-DD`.
- Istilah yang sama dipakai di semua layar.

| Jangan di layar | Pakai |
| --- | --- |
| Bruto | Berat timbangan |
| Netto | Berat yang dibayar |
| Tara | Berat wadah |
| Sesi timbang | Timbangan hari ini |
| Draf | Belum selesai |
| Penyesuaian rupiah | Ongkos atau bonus |
| Setoran, bila maksudnya uang | Uang untuk [nama pemilik] |
| Penyelesaian akhir | Hitungan terakhir |
| Capaian, realita | Hasil bulan ini |
| (opsional) | Pindahkan ke tombol tambahan, atau tulis "boleh dikosongkan" |

Istilah di kode dan tabel tetap mengikuti `docs/skema-data.md`. Kata "kasbon", "nota", dan "potongan" sudah dikenal dan boleh dipakai.

## Pesan salah

Pesan salah berisi dua hal: apa yang kurang, dan apa yang harus ditekan. Letaknya tepat di dekat isian yang salah.

- Baik: "Berat belum diisi. Ketik angka di timbangan."
- Buruk: "Jumlah kg kebun harus sama dengan netto di nota (0 kg)" ketika beratnya memang belum diisi.
- Jangan menampilkan pesan dari kode, misalnya `e.toString()`.

Pertanyaan "Yakin?" hanya untuk yang tidak bisa dibatalkan atau angka yang janggal. Sebutkan angkanya dan beri dua jawaban yang jelas: "Benar 524 kg" dan "Ubah angkanya".

## Keadaan yang sering terlupa

- [ ] **Masih kosong:** ada satu kalimat dan satu tombol untuk memulai.
- [ ] **Tanpa sinyal:** tetap bisa disimpan, dan tertulis "Tersimpan di HP. Dikirim saat ada sinyal."
- [ ] **Kamera atau lokasi tidak bisa dipakai:** ada penjelasan dan jalan lain. Tombol tidak boleh diam saja setelah ditekan, dan tulisan "terlampir" hanya muncul bila fotonya benar-benar ada.
- [ ] **Tertutup di tengah jalan:** isian tidak hilang.
- [ ] **Salah tekan:** ada jalan kembali di setiap langkah tanpa mengulang dari awal.
- [ ] **Berhasil:** ada layar atau tanda yang jelas, beserta langkah berikutnya.
- [ ] **HP kecil dan huruf besar:** lebar 360 dp dengan huruf 1,3x dan 2x. Tombol utama tetap terlihat.
- [ ] **Lebih dari satu kebun:** nama kebun selalu tampil besar.

## Uji orang baru

Telusuri layarnya sebagai orang yang baru pertama kali melihatnya. Untuk setiap langkah, jawab dari yang terlihat di layar saja:

1. Apa yang diminta layar ini? Harus terjawab dalam 5 detik.
2. Apa yang harus saya tekan?
3. Setelah ditekan, bagaimana saya tahu itu berhasil?
4. Kalau salah, bagaimana saya memperbaikinya?

Satu jawaban "tidak tahu" berarti layar belum lulus. Penelusuran ini bukan pengganti orang sungguhan. Untuk alur harian, sarankan Bams meminta satu penggarap atau pengepul mencobanya tanpa dibantu, lalu catat di layar mana ia berhenti.

## Format laporan

| Layar | Isian | Tombol | Ketukan | Bingung di mana | Perbaikan | Prioritas |
| --- | --- | --- | --- | --- | --- | --- |

- **P1:** tugas tidak bisa selesai, atau orang bisa salah uang atau berat.
- **P2:** bisa selesai, tetapi kemungkinan perlu bertanya.
- **P3:** bisa lebih rapi.

Tutup laporan dengan yang belum diperiksa, misalnya "belum dicoba di HP sungguhan". Bila mengubah layar, pertahankan `Key` yang dipakai uji, dan perbarui uji alurnya.
