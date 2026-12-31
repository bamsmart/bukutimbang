# Peta cakupan use case BukuTimbang

31 Des 2026

Peta ini membandingkan kode di cabang `lengkapi-usecase-server` dengan 36 use case dan fondasi di `docs/usecase`. Cabang itu sudah ada di GitHub, tetapi belum digabung ke `main`.

## Yang sekarang sudah berfungsi

| Use case | Keadaan sebelumnya | Sekarang |
| --- | --- | --- |
| UC-18 | Tombol “Uang diterima” tidak pernah muncul, jadi setoran tidak bisa dikonfirmasi | Ada layar “Cek uang masuk” di beranda pemilik, rincian lahan, dan kabar |
| UC-18 | Pemeriksaan otomatis dan foto nota tidak pernah tampil | Tampil saat laporan dibuka |
| UC-15 | Luas, bagi hasil, akun penggarap, dan penggarap kedua tidak bisa diubah | Ada layar “Atur kebun”, dan penggarap bisa setuju atau menolak |
| UC-05, UC-15 | Tautan undangan penggarap menuju halaman yang tidak ada | Membuka halaman undangan yang menampilkan bagi hasil |
| UC-20 | Kabar setoran, kalender, dan berhenti membuka halaman kosong | Membuka layar yang tepat |
| UC-21 | Pengingat kebun tidak terdaftar di Android dan tidak mengikuti perubahan pemilik | Terdaftar dan ikut berubah. Belum dicoba di HP sungguhan |
| UC-01, UC-26 | HP yang dikeluarkan masih bisa membaca dan menulis data kebun | Ditutup untuk semua tabel |
| UC-02 | Setiap akun bisa membuka dan menimpa foto bukti orang lain | Hanya pihak yang boleh membaca catatannya |
| UC-02 sampai UC-24 | Sebagian kiriman HP ditolak server | Semua kiriman yang diuji diterima Postgres |

## Sudah ada di kode, tetapi belum punya tombol

Semua baris ini menyentuh layar yang sedang diperbaiki di cabang `perbaikan-kesiapan-uat-2`. Pengerjaannya dilanjutkan setelah cabang itu masuk GitHub.

| Use case | Yang belum bisa dilakukan dari layar |
| --- | --- |
| UC-08 | Menutup sesi, melanjutkan sesi kemarin, dan menghapus nota draf |
| UC-11 | Menyelesaikan nota yang dibayar lebih |
| UC-13 | Mengoreksi nota terkunci. Layar yang ada hanya bisa membatalkan |
| UC-17 | Memilih alasan “mentah”, memotret timbangan kebun, mengubah keadaan panen, dan menyetujui penjualan yang dicatat pemilik |
| UC-18 | Menandai kapan pengepul membayar dan menyelesaikan nota ganda di lahan yang sama |
| UC-22 | Anggaran tahunan dan membatalkan biaya. Dikerjakan thread biaya kebun |
| UC-24 | Mencatat penjualan hasil lama setelah berhenti, membayar penyelesaian, dan mengubah potongan pinjaman |
| UC-32 | Mengajukan dan menjawab alasan berhalangan |
| UC-33 | Kasbon yang dimulai pemilik, saldo awal, kasbon kertas, dan pembatalan kasbon |

## Belum selesai karena alasan lain

| Use case | Yang kurang |
| --- | --- |
| UC-02 | Peringatan memori HP hampir penuh |
| UC-03, UC-05 | Fungsi hapus akun dan terima undangan belum diuji berjalan di server |
| UC-04 | Mengganti komoditas belum perlu tombol, karena tahap 1 hanya karet |
| UC-15 | Titik kumpul, karena aplikasi belum memakai layanan lokasi |
| UC-20 | Kabar saat aplikasi tertutup memerlukan proyek Firebase |
| UC-22, UC-35, UC-36 | Data dan aturannya dikerjakan di cabang `lengkapi-biaya-kebun`. Layarnya belum ada |

## Tidak ditemukan fungsi yang tertinggal

UC-00, UC-01, UC-06, UC-07, UC-09, UC-10, UC-12, UC-14, UC-16, UC-19, UC-23, dan UC-25 sampai UC-31 serta UC-34. Pemeriksaannya mencari fungsi yang tidak dipanggil layar mana pun, jadi ini belum menggantikan uji di HP.

## Hasil pemeriksaan

| Pemeriksaan | Hasil |
| --- | --- |
| Uji Flutter setelah digabung dengan cabang biaya kebun | 506 lulus, 0 gagal |
| Uji Flutter di cabang ini saja | 1 gagal, karena dokumen sudah memuat 6 tabel dari cabang biaya kebun |
| `flutter analyze` | Bersih |
| Uji SQL di Postgres lokal setelah digabung | 30 migrasi dan 205 pemeriksaan lulus |
| Aturan sinkron | Diterima pemeriksa resmi PowerSync. Versi di `main` ditolak dengan 37 masalah |

## Sebelum dipakai sungguhan

- **Penggabungan ke `main`:** migrasi 26 langsung mengubah database Supabase yang aktif.
- **Edge Function:** tidak ikut terkirim otomatis saat penggabungan dan harus diterbitkan sendiri.
- **Halaman web:** `web_nota` perlu tempat hosting, lalu alamat server diisi di `web_nota/pengaturan.js`. Hosting atau domain bisa menimbulkan biaya.
- **Bentrok kecil:** `worker_home_screen.dart` bentrok dengan cabang `sederhanakan-layar`. Penyelesaiannya sudah disepakati dengan thread itu.
- **Aturan yang belum ditentukan:** berapa lama data disimpan setelah akun dihapus.
