# Pemeriksaan kemudahan pakai

Diperiksa 31 Desember 2026 memakai skill `uiux-mudah-dipakai`. Yang diperiksa: kode empat layar harian dan layar biaya kebun di `main` (`d58aa00`), tombol foto di semua layar, dan teks 25 layar desain versi 2. Yang sudah diperbaiki ditandai **Selesai**.

**Kesimpulan:** desainnya sudah sederhana, tetapi layar aplikasinya belum mengikuti desain itu. Perbaikan utamanya adalah menyamakan aplikasi dengan desain.

## Layar aplikasi

| Layar | Isi sekarang | Bingung di mana | Perbaikan | Prioritas |
| --- | --- | --- | --- | --- |
| Catat panen | 4 isian, 4 tombol pilihan (3 keadaan dan 1 sakelar), 2 tombol utama | Di `main`, kamera layar ini belum disambungkan: tombol "Potret hasil panen" tidak berbuat apa-apa dan tidak memberi pesan | Sambungkan ke layanan foto yang sudah dipakai layar Timbang. Bila kamera gagal, tawarkan "Catat tanpa foto" | P1 |
| Catat penjualan | 6 isian, 4 pilihan, 3 tombol | Tombol foto kamera dan galeri juga belum disambungkan. Bila berat atau nama pengepul kosong, pesannya "Jumlah kg kebun harus sama dengan netto di nota (0 kg)" | Sambungkan foto. Beri pesan sendiri untuk berat kosong dan untuk pengepul kosong | P1 |
| Catat penjualan | Sama | Semua pertanyaan tampil sekaligus | Dua langkah seperti desain 14 dan 15. Ongkos, brondolan, mutu, dan kebun lain masuk "Ada yang lain di nota" | P2 |
| Catat panen | Sama | Berat, jumlah, keadaan, dan catatan ditanyakan sebelum disimpan | Foto lalu simpan, seperti desain 12 dan 13. "Isi beratnya juga" sesudah tersimpan. Hasil hilang masuk tombol sendiri | P2 |
| Beranda penggarap | 2 tombol besar, daftar pekerjaan, dan menu Beranda, Uang, Kebun, Riwayat | Dulu 10 tombol berderet | **Selesai** di cabang `sederhanakan-layar`. Menu lama pindah ke Uang dan Kebun | P2 |
| Tambah biaya kebun | 6 isian, 2 pilihan ganda, 4 pilihan penanggung, 2 tombol | Tombol "Lampirkan foto nota belanja" tidak membuka kamera, tetapi menulis "Foto nota terlampir". Pemilik mengira ada bukti, padahal tidak ada | **Selesai** di cabang `layar-biaya-kebun`. Sambungkan ke layanan foto. Tulis "terlampir" hanya bila fotonya benar-benar ada | P1 |
| Tambah biaya kebun | Sama | Bila jumlah kosong, tombol Simpan diam tanpa pesan | **Selesai** di cabang `layar-biaya-kebun`. Tulis "Jumlah belum diisi" di dekat isiannya | P1 |
| Pekerjaan kebun, Penyelesaian akhir, Daftar kebun | Tombol foto | Sama seperti biaya: foto dianggap ada tanpa kamera dibuka | Sambungkan ke layanan foto | P1 |
| Kirim bagian pemilik | 4 isian, 1 pilihan, 1 tombol | "Bukti kirim" berupa isian ketik, bukan foto | Ganti dengan tombol "Foto bukti kirim", seperti desain 16 | P1 |
| Tambah biaya kebun | Sama | Penggarap ditanya golongan "Operasional" atau "Investasi", dan melihat 4 pilihan penanggung yang tidak bisa ia ubah | **Selesai** di cabang `layar-biaya-kebun`. Tiga langkah: "Beli apa?" (Pupuk, Obat, Upah, Alat, Lainnya), "Berapa rupiah?", lalu foto nota. Penanggung diisi dari aturan kebun dan ditampilkan sebagai kalimat. Golongan, tanggal pakai, dan jumlah barang masuk tombol tambahan | P2 |
| Biaya kebun | Daftar, 1 sampai 2 tombol per biaya | Tidak tertulis siapa menanggung berapa sebelum pemilik menekan "Setujui". Tombol tambah ada di ujung daftar | **Selesai** di cabang `layar-biaya-kebun`. Tulis "Anda menanggung Rp..., penggarap Rp...". Yang menunggu jawaban di atas, dan tombol "Catat biaya" tetap di bawah layar | P2 |
| Anggaran dan realisasi | 5 sampai 6 angka sejajar | Kata "realisasi" dan "selisih" sulit, dan tidak ada kesimpulannya | **Selesai** di cabang `layar-biaya-kebun`. Satu kalimat di atas: "Sudah terpakai Rp... dari Rp...". Rinciannya di bawah | P2 |
| Catat timbang | 5 isian, papan angka, 3 tombol | "Tambah timbangan" dan "Selesai & cek nota" sama-sama tombol utama. Tara, karung, pengantar, dan penyesuaian selalu tampil | Papan angka dan satu tombol utama. Sisanya masuk "Ada karung, ongkos, atau foto" | P2 |

## Tanggal dan kata

- **Selesai** di cabang `sederhanakan-layar`: 12 isian tanggal di 9 formulir memakai `AppDateField` (harga, potongan, utang, jawaban kebun kosong, jadwal, pekerjaan baru, tera, jual ke pabrik, status kebun). Pakai widget ini untuk isian tanggal baru.
- Masih ada 4 label yang meminta tanggal diketik sebagai `YYYY-MM-DD`, yaitu di tunda pekerjaan, tanggal bayar biaya, berhenti garapan, dan kasbon. Ganti dengan pemilih tanggal. **P2**
- Sebagian daftar menampilkan tanggal mentah seperti `2027-01-10`, termasuk riwayat. Pakai `formatDateForPeople` supaya tertulis "10 Januari 2027". **P2**
- Kata bruto, netto, tara, sesi, draf, dan penyesuaian masih muncul di layar. Gantinya ada di skill. **P3**

## Desain versi 2

| Layar | Temuan | Perbaikan | Prioritas |
| --- | --- | --- | --- |
| 12. Panen 2: foto | Tidak ada jalan lain bila kamera rusak, padahal UC-17 mewajibkannya | Tambah tombol kecil "Kamera tidak bisa dipakai" | P1 |
| 15. Jual 2: bagi ke kebun | Berat hanya bisa diubah 1 kg setiap tekan. Dari 0 ke 60 kg perlu 60 tekanan | Angkanya bisa ditekan untuk diketik | P2 |
| Biaya kebun | Belum ada desain untuk mencatat, menyetujui, dan mengganti biaya | Buat desainnya sebelum layarnya diubah | P2 |

## Urutan mengerjakan

1. Semua P1.
2. Beranda penggarap, Catat panen, dan Catat penjualan.
3. Tambah biaya dan Biaya kebun.
4. Catat timbang.
5. Tanggal dan kata di semua layar.

Kerjakan setelah branch `perbaikan-kesiapan-uat-2` masuk, karena branch itu juga mengubah layar penggarap.

## Belum diperiksa

- Belum dicoba di HP dan belum dicoba oleh penggarap atau pengepul sungguhan.
- Perbaikan `38c7b51` belum ada di salinan yang diperiksa, jadi sebagian temuan P1 mungkin sudah ditangani di sana.
- Layar aplikasi lain baru dihitung isiannya, belum ditelusuri. Yang paling padat berikutnya: daftar kebun (9 isian), kasbon kebun (7), jual ke pabrik (7), dan bayar nota (5).
