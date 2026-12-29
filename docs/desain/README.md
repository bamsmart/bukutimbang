# BukuTimbang: desain layar

Desain yang dipakai adalah **versi 2**, sebanyak 25 layar berukuran 390 × 844. Buka [index.html](index.html) di browser untuk melihat semuanya dan mencoba tombolnya, juga tanpa internet.

Angka, nama orang, dan nama kebun di layar hanya contoh. Bila desain berbeda dengan `docs/skema-data.md` atau use case, ikuti dokumennya.

## Isi folder

| Tempat | Isi |
| --- | --- |
| [index.html](index.html) | Semua layar dalam satu halaman |
| `gambar/` | Gambar PNG tiap layar, 780 × 1688, bisa diberikan ke LLM sebagai acuan |
| `layar/` | Sumber HTML tiap layar versi 2, untuk membaca ukuran dan warna yang tepat |
| `huruf/` | Huruf untuk tampilan ini, berlisensi OFL |
| `support.js` | Penampil kecil untuk membuka layar di browser. Jangan disalin ke aplikasi |
| `arsip-v1/` | 18 layar versi 1. Sudah diganti dan jangan dipakai |

Versi yang bisa diedit bersama ada di [kanvas online](https://claude.ai/artifact/Aa58pwdeeYcqdLybqWKxBt).

## Warna

| Pemakaian | Warna |
| --- | --- |
| Latar layar | `#F1F5F2` |
| Kartu | `#FFFFFF` |
| Tulisan utama | `#0C1F17` |
| Tulisan pendukung | `#52655B` |
| Garis pemisah | `#E4EBE6` |
| Hijau utama: tombol dan menu aktif | `#0A6843` |
| Hijau tua: kartu angka besar | `#07472F` |
| Tulisan redup di atas hijau tua | `#A9CDBB` |
| Hijau muda: latar ikon | `#E2F3E9` |
| Penanda terang | `#C8F169` |
| Perlu perhatian | latar `#FFF3D6`, tulisan `#7A4B00` |
| Bermasalah | latar `#FDECEA`, tulisan `#B42318` |

## Ukuran

- **Huruf:** Geist, dengan angka selebar sama (tabular). Pertanyaan 29, judul layar 19, isi 16 sampai 18, dan keterangan 15. Angka timbang 72.
- **Jarak:** sisi layar 16, dan antar kartu 10.
- **Sudut:** kartu 20, kartu angka 24, dan tombol 16.
- **Tombol utama:** tinggi 58, selebar layar, di bagian bawah. Tombol lain minimal 48.
- **Satu layar satu pertanyaan**, dengan satu tombol utama. Status memakai kata dan warna, bukan warna saja.

## Daftar layar

### Pengepul

| Layar | Gambar | Use case |
| --- | --- | --- |
| [1. Pilih pekerjaan](layar/V2-Mulai.dc.html) | [lihat](gambar/01-pengepul-Mulai.png) | [UC-01](../usecase/UC-01-masuk-dan-pilih-peran.md) |
| [2. Beranda pengepul](layar/V2-BerandaPengepul.dc.html) | [lihat](gambar/02-pengepul-BerandaPengepul.png) | [UC-14](../usecase/UC-14-rekap-dan-grafik.md) |
| [3. Timbang 1: siapa](layar/V2-TimbangSiapa.dc.html) | [lihat](gambar/03-pengepul-TimbangSiapa.png) | [UC-08](../usecase/UC-08-catat-timbang.md) |
| [4. Timbang 2: berapa kilo](layar/V2-TimbangBerat.dc.html) | [lihat](gambar/04-pengepul-TimbangBerat.png) | [UC-08](../usecase/UC-08-catat-timbang.md) |
| [5. Timbang 3: cek](layar/V2-TimbangCek.dc.html) | [lihat](gambar/05-pengepul-TimbangCek.png) | [UC-08](../usecase/UC-08-catat-timbang.md), [UC-09](../usecase/UC-09-kunci-dan-bagikan-nota.md) |
| [6. Bayar](layar/V2-Bayar.dc.html) | [lihat](gambar/06-pengepul-Bayar.png) | [UC-11](../usecase/UC-11-bayar-nota.md) |
| [7. Selesai dibayar](layar/V2-Selesai.dc.html) | [lihat](gambar/07-pengepul-Selesai.png) | [UC-09](../usecase/UC-09-kunci-dan-bagikan-nota.md), [UC-11](../usecase/UC-11-bayar-nota.md) |
| [8. Nota di WhatsApp](layar/V2-NotaAnggota.dc.html) | [lihat](gambar/08-pengepul-NotaAnggota.png) | [UC-09](../usecase/UC-09-kunci-dan-bagikan-nota.md) |
| [9. Atur potongan](layar/V2-Potongan.dc.html) | [lihat](gambar/09-pengepul-Potongan.png) | [UC-07](../usecase/UC-07-atur-potongan.md) |

### Penggarap

| Layar | Gambar | Use case |
| --- | --- | --- |
| [10. Beranda penggarap](layar/V2-BerandaPenggarap.dc.html) | [lihat](gambar/10-penggarap-BerandaPenggarap.png) | [UC-17](../usecase/UC-17-laporkan-panen.md) |
| [11. Panen 1: kebun mana](layar/V2-PilihKebun.dc.html) | [lihat](gambar/11-penggarap-PilihKebun.png) | [UC-17](../usecase/UC-17-laporkan-panen.md) |
| [12. Panen 2: foto](layar/V2-FotoPanen.dc.html) | [lihat](gambar/12-penggarap-FotoPanen.png) | [UC-17](../usecase/UC-17-laporkan-panen.md) |
| [13. Panen tersimpan](layar/V2-PanenSelesai.dc.html) | [lihat](gambar/13-penggarap-PanenSelesai.png) | [UC-17](../usecase/UC-17-laporkan-panen.md) |
| [14. Jual 1: isi angka nota](layar/V2-JualIsi.dc.html) | [lihat](gambar/14-penggarap-JualIsi.png) | [UC-17](../usecase/UC-17-laporkan-panen.md) |
| [15. Jual 2: bagi ke kebun](layar/V2-JualBagi.dc.html) | [lihat](gambar/15-penggarap-JualBagi.png) | [UC-17](../usecase/UC-17-laporkan-panen.md) |
| [16. Kirim uang ke pemilik](layar/V2-KirimUang.dc.html) | [lihat](gambar/16-penggarap-KirimUang.png) | [UC-18](../usecase/UC-18-periksa-laporan-dan-uang.md) |

### Pemilik kebun

| Layar | Gambar | Use case |
| --- | --- | --- |
| [17. Beranda pemilik](layar/V2-BerandaPemilik.dc.html) | [lihat](gambar/17-pemilik-BerandaPemilik.png) | [UC-19](../usecase/UC-19-hasil-wajar-dan-realita.md) |
| [18. Rincian kebun](layar/V2-RincianKebun.dc.html) | [lihat](gambar/18-pemilik-RincianKebun.png) | [UC-19](../usecase/UC-19-hasil-wajar-dan-realita.md) |
| [19. Tanya pembeli](layar/V2-CekPembeli.dc.html) | [lihat](gambar/19-pemilik-CekPembeli.png) | [UC-18](../usecase/UC-18-periksa-laporan-dan-uang.md) |
| [20. Periksa uang masuk](layar/V2-PeriksaUang.dc.html) | [lihat](gambar/20-pemilik-PeriksaUang.png) | [UC-18](../usecase/UC-18-periksa-laporan-dan-uang.md) |
| [21. Laporan tahunan](layar/V2-Laporan.dc.html) | [lihat](gambar/21-pemilik-Laporan.png) | [UC-23](../usecase/UC-23-laporan-penghasilan-bersih.md) |
| [22. Jadwal kebun](layar/V2-Jadwal.dc.html) | [lihat](gambar/22-pemilik-Jadwal.png) | [UC-21](../usecase/UC-21-kalender-kebun.md) |
| [23. Kebun baru 1: kebunnya](layar/V2-KebunBaru.dc.html) | [lihat](gambar/23-pemilik-KebunBaru.png) | [UC-15](../usecase/UC-15-daftarkan-lahan.md) |
| [24. Kebun baru 2: penggarap](layar/V2-KebunSiapa.dc.html) | [lihat](gambar/24-pemilik-KebunSiapa.png) | [UC-15](../usecase/UC-15-daftarkan-lahan.md) |
| [25. Kebun baru 3: bagian](layar/V2-KebunBagian.dc.html) | [lihat](gambar/25-pemilik-KebunBagian.png) | [UC-15](../usecase/UC-15-daftarkan-lahan.md) |

## Yang belum ada desainnya

- [UC-32](../usecase/UC-32-poin-rajin-penggarap.md): poin rajin dan bonus penggarap
- [UC-33](../usecase/UC-33-kasbon-ke-pemilik-lahan.md) dan [UC-34](../usecase/UC-34-kasbon-ke-pengepul.md): kasbon
- Sebagian besar dari 56 edge case yang ditambahkan pada 28 Desember 2026, misalnya koreksi banyak nota dan label rekening "baru diganti"
- Layar pendukung seperti utang ([UC-10](../usecase/UC-10-utang-dan-cicilan.md)), harga ([UC-06](../usecase/UC-06-rencana-harga.md)), dan penyelesaian akhir ([UC-24](../usecase/UC-24-lahan-berhenti-dan-ganti-penggarap.md))

Untuk layar yang belum ada, pakai warna, ukuran, dan susunan di atas.
