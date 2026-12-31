# UC-24: Lahan berhenti dan penggarap diganti

**Tahap:** 1  
**Pelaku:** Pemilik lahan, penggarap  
**Prasyarat:** [UC-18](UC-18-periksa-laporan-dan-uang.md), [UC-22](UC-22-biaya-kebun.md), [UC-33](UC-33-kasbon-ke-pemilik-lahan.md)

> Baca `AGENTS.md` dan `docs/skema-data.md` lebih dulu. Kerjakan satu tugas dalam satu waktu.

## Tujuan

Akses ditutup dengan benar, hak kedua pihak dihitung, dan riwayat tidak hilang.

## Keadaan awal

- Lahan punya garapan aktif, atau ingin diubah statusnya.

## Alur utama

1. Pemilik membuka garapan dan memilih Berhentikan, Mengundurkan diri, atau Meninggal.
2. Pemilik mengisi tanggal berhenti. Alasan boleh kosong.
3. Kode lahan mati dan penggarap tidak bisa lagi mencatat panen baru.
4. Aplikasi mengumpulkan sisa bagian, penggantian, sisa kasbon, panen belum dijual, dan barang kebun.
5. Kedua pihak memeriksa dan menekan Setuju.
6. Pembayaran dicatat dan garapan menjadi selesai.
7. Pemilik mengundang penggarap baru dengan kode baru.

## Alur lain dan masalah

| Keadaan | Yang dilakukan aplikasi |
| --- | --- |
| Angka tidak disepakati | Status belum sepakat. Simpan keberatan kedua pihak dan jangan memutuskan siapa yang benar. |
| Penggarap masih menggarap kebun lain | Hanya garapan ini yang berhenti. Kode, akses, dan catatan kebun lain tidak berubah. |
| Penggarap libur atau sakit | Buat garapan pengganti dengan tanggal akhir. Garapan lama tetap ada. |
| Laporan tertahan di HP | Terima bila kejadiannya sebelum tanggal berhenti, dengan tanda "terkirim setelah berhenti". Tolak panen sesudahnya. |
| Lahan istirahat | Isi tanggal kembali. Penilaian dan pengingat berhenti sementara. |
| Lahan berhenti | Selesaikan semua garapan, matikan kode, dan simpan riwayat. |
| Lahan pindah pemilik | Pemilik baru membuat catatan baru. Riwayat lama hanya ikut bila pemilik lama menyetujui. |
| Koreksi datang setelah selesai | Catat selisih sebagai tambahan yang disetujui kedua pihak. |
| Panen lama baru dijual setelah tanggal berhenti | Selama penyelesaian, penggarap lama masih boleh mencatat penjualan dari panen sebelum tanggal berhenti. Bagi hasilnya memakai aturan pada waktu panen. Penggarap baru tidak mendapat bagian dari panen itu. |
| Masih ada nota yang menunggu harga | Penyelesaian boleh ditutup. Nota itu disebut di dalamnya, lalu bagiannya dicatat sebagai tambahan setelah harga keluar. |
| Bonus bulan yang sudah ditutup belum dibayar | Tampilkan di samping penyelesaian dan bayar lewat UC-32. Bonus tidak mengubah hitungan R14. |
| Permintaan kasbon masih terbuka | Tutup otomatis. Kasbon yang uangnya sudah diterima masuk ke pinjaman. |
| Penggarap yang ingin berhenti | Penggarap menekan Ajukan berhenti dan mengisi tanggalnya. Pemilik mendapat kabar. |
| Pemilik atau penggarap tidak menjawab | Ingatkan pada hari ke-3 dan ke-7. Setelah 14 hari, pihak yang mengajukan boleh menghentikan garapan. Angkanya tetap berstatus belum sepakat. |
| Salah satu pihak tanpa akun atau sudah meninggal | Keluarga atau pihak itu menyetujui di kertas. Fotonya disimpan bersama nama wakilnya, dengan label "di kertas". Aplikasi tidak memastikan siapa ahli warisnya. |

## Aturan

- Penyelesaian mengikuti R14 dan memakai aturan bagi hasil yang berlaku saat kejadian.
- Tidak ada nota, utang, atau riwayat yang dihapus.
- Penggarap lama tetap bisa membaca catatan masa kerjanya, bukan sesudahnya.
- Penggarap baru melihat riwayat lama hanya bila pemilik mengizinkan.
- Utang penggarap ke pengepul tidak ikut dihitung.
- Pengepul yang pernah memindai kode mendapat kabar kode berganti, tanpa alasannya.

## Data dan layar

- **Tabel:** `garapan`, `lahan`, `kode_lahan`, `penyelesaian`, `barang_kebun`, `buku_kas`
- **Layar:** Status lahan; Berhentikan penggarap; Penyelesaian akhir

## Kriteria penerimaan

| No. | Bila | Ketika | Maka |
| --- | --- | --- | --- |
| K1 | sisa bagian Rp665.000, penggantian Rp150.000, pinjaman dipotong Rp200.000 | membuka penyelesaian | pemilik membayar Rp615.000 |
| K2 | berhenti 10 Juli, laporan panen 9 Juli terkirim 12 Juli | server menerimanya | diterima dengan tanda |
| K3 | garapan selesai | kode lama dipindai | ditolak |
| K4 | penggarap punya dua kebun dan diberhentikan dari satu | mencatat panen di kebun lain | tetap bisa |
| K5 | berhenti 10 Juli dan panen 9 Juli dijual 13 Juli | penggarap lama mencatat penjualannya | diterima dan memakai bagi hasil lama |
| K6 | pemilik tidak menjawab selama 14 hari | penggarap menghentikan garapan | garapan tidak lagi aktif, tetapi angkanya belum sepakat |

## Tasklist

- [x] **UC-24-T1** Buat perpindahan status lahan dan garapan.
    - Tempat: `lib/fitur/lahan/domain/`
    - Selesai bila: uji semua perpindahan yang sah dan yang ditolak.
- [x] **UC-24-T2** Buat `HitungPenyelesaian`.
    - Tempat: `lib/fitur/penyelesaian/domain/`
    - Selesai bila: `R14_penyelesaian` lulus.
- [x] **UC-24-T3** Buat layar berhentikan, barang kebun, dan penyelesaian.
    - Tempat: `lib/fitur/penyelesaian/ui/`
    - Selesai bila: tidak selesai sebelum kedua pihak setuju.
- [x] **UC-24-T4** Tutup akses dan matikan kode di server.
    - Tempat: `supabase/migrations/`, `powersync/`
    - Selesai bila: ada uji untuk laporan sebelum dan sesudah tanggal berhenti, dan garapan lain milik penggarap yang sama tetap aktif.
- [x] **UC-24-T5** Buat penggarap pengganti dan penggarap baru.
    - Tempat: `lib/fitur/lahan/ui/`
    - Selesai bila: akses pengganti berakhir otomatis.
- [x] **UC-24-T6** Buat status istirahat, berhenti, dan pindah pemilik.
    - Tempat: `lib/fitur/lahan/ui/`
    - Selesai bila: pengingat dan penilaian ikut berhenti.
- [x] **UC-24-T7** Buat Ajukan berhenti dan batas waktu menjawab.
    - Tempat: `lib/fitur/penyelesaian/`, `supabase/functions/`
    - Selesai bila: uji dijawab, tidak dijawab, dan dibatalkan sebelum 14 hari.
- [x] **UC-24-T8** Buat penjualan panen lama dan persetujuan kertas.
    - Tempat: `lib/fitur/penyelesaian/`, `supabase/migrations/`
    - Selesai bila: uji panen sebelum dan sesudah tanggal berhenti; label "di kertas" tampil.
- [x] **UC-24-T9** Periksa seluruh use case.
    - Tempat: `test/`
    - Selesai bila: semua kriteria penerimaan punya uji, `flutter analyze` dan `flutter test` bersih, dan status di `docs/usecase/README.md` diganti menjadi Selesai.

## Catatan pengerjaan

Perhitungan R14 sudah membaca saldo pinjaman dari `buku_kas.efek_pinjam` (siap langsung terhubung saat UI pengajuan kasbon di UC-33 dikerjakan).

- Layar Penyelesaian akhir sekarang bisa mengubah potongan pinjaman, mencatat penjualan panen lama, dan mencatat pembayaran akhir.
- Angka penyelesaian dihitung ulang saat pemilik membuka layar. Bila angkanya berubah, persetujuan kedua pihak dikosongkan. Server menjaga aturan yang sama (migrasi 29).
- Persetujuan kertas dicatat pemilik untuk penggarap tanpa akun atau yang meninggal, dan butuh nama wakil serta foto. Persetujuan kertas untuk pemilik yang meninggal belum ada.
- Garapan pengganti diakhiri oleh Edge Function `cek-berhenti`, jadi `expireTemporaryReplacements` tidak perlu tombol.
- Bila pemilik masih memegang bagian penggarap (`sisa_bagian` plus), pembayarannya dicatat sebagai `bayar_bagian_penggarap` dengan `efek_bagian` plus, sehingga saldonya menjadi nol. Jenis ini belum ada di tabel `docs/skema-data.md` dan perlu ditambahkan di sana. Uang ini belum mengurangi "Sudah di tangan" pemilik, karena R10 hanya menyebut biaya operasional dan penggantian.
