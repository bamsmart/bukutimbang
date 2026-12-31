# BukuTimbang: skema data dan rumus

File ini adalah acuan tunggal untuk nama tabel, kolom, pilihan status, dan rumus. Bila dokumen lain berbeda, ikuti file ini.

## Aturan umum

- Setiap tabel punya `id` (UUID, dibuat di HP), `dibuat_pada` (jam HP, UTC ISO-8601), `dibuat_oleh` (id akun), dan `kode_hp`. Kolom ini tidak ditulis ulang di tabel bawah.
- Server menambah `diterima_server_pada`. Selisih lebih dari 10 menit antara jam HP dan jam server saat HP tersambung ditandai. Catatan yang terlambat karena tanpa sinyal bukan kesalahan jam.
- PowerSync menambah kolom `id` sendiri, jadi jangan ditulis di skema Dart. Tipe di SQLite hanya `text`, `integer`, dan `real`.
- `ya/tidak` disimpan sebagai `integer` 1 atau 0. Tanggal tanpa jam ditulis `YYYY-MM-DD`.
- Akhiran `_gram` = gram, `_bp` = basis poin (100% = 10000). Uang memakai rupiah bulat tanpa akhiran.
- Tanda `?` berarti boleh kosong.
- Tabel di HP tidak menjaga kunci unik atau relasi. Penjagaannya ada di domain dan di Postgres.

## Akun dan bisnis

| Tabel | Kolom |
| --- | --- |
| `akun` | `nama`, `nomor_wa?`, `kontak_pemulihan?`, `persetujuan_versi?`, `persetujuan_pada?`, `dihapus_pada?`. `id` sama dengan id di Supabase Auth |
| `perangkat` | `akun_id`, `token_kabar?`, `nama_hp?`, `terakhir_tersambung?`, `dikeluarkan_pada?`. `kode_hp` adalah 4 huruf atau angka acak, dibuat sekali per pemasangan |
| `bisnis` | `nama`, `komoditas` (karet, sawit), `pemilik_akun_id`, `pembulatan_gram` (0, 100, 1000), `boleh_ubah_potongan`, `batas_potongan_bp?`, `wajib_foto_di_atas_gram?` |
| `tempat` | `bisnis_id`, `nama`, `aktif` |
| `kualitas` | `bisnis_id`, `nama`, `aktif` |
| `peran_pengguna` | `bisnis_id`, `akun_id`, `peran` (pemilik_bisnis, petugas) |
| `anggota` | `bisnis_id`, `nama`, `julukan?`, `nomor_wa?`, `akun_id?`, `status_undangan` (belum_diundang, diundang, aktif), `keadaan_utang` (normal, dipersoalkan, dibekukan), `ahli_waris?`, `aktif` |
| `undangan` | `jenis` (anggota, penggarap), `target_id`, `token_hash`, `kedaluwarsa_pada`, `diterima_pada?` |
| `harga` | `bisnis_id`, `tempat_id?`, `kualitas_id`, `berlaku_dari`, `berlaku_sampai`, `harga_per_kg` |
| `aturan_potongan` | `bisnis_id`, `tempat_id?`, `kualitas_id?`, `anggota_id?`, `nama`, `cara` (persen, kg_per_timbangan, kg_per_karung), `nilai` (bp untuk persen, gram untuk lainnya), `berlaku_dari`, `berlaku_sampai?` |
| `riwayat_perubahan` | `bisnis_id?`, `lahan_id?`, `tabel`, `baris_id`, `kolom`, `nilai_lama?`, `nilai_baru?`, `alasan?` |
| `pemberitahuan` | `akun_id`, `jenis`, `judul`, `isi`, `rute`, `dibaca_pada?` |

## Timbang dan nota

| Tabel | Kolom |
| --- | --- |
| `sesi_timbang` | `bisnis_id`, `tempat_id`, `tanggal`, `status` (buka, tutup) |
| `nota` | `bisnis_id`, `sesi_id`, `anggota_id`, `nomor`, `status` (draf, harga_menyusul, terkunci, dibatalkan), `total_netto_gram`, `penyesuaian`, `keterangan_penyesuaian?`, `total_nilai?`, `nota_akar_id`, `mengoreksi_nota_id?`, `alasan_koreksi?`, `pengantar?`, `dikunci_pada?` |
| `timbangan` | `bisnis_id`, `nota_id`, `urutan`, `kualitas_id`, `bruto_gram`, `tara_gram`, `jumlah_karung`, `potongan_gram`, `netto_gram`, `harga_per_kg?`, `alasan_harga?`, `nilai?`, `foto_path?` |
| `potongan_timbangan` | `bisnis_id`, `timbangan_id`, `nama`, `cara`, `nilai`, `hasil_gram`, `alasan_diubah?` |
| `tautan_nota` | `bisnis_id`, `nota_id`, `token_hash`, `kedaluwarsa_pada`, `dimatikan_pada?` |
| `tanggapan_nota` | `bisnis_id`, `nota_id`, `tanggapan` (cocok, disanggah), `pesan?`, `balasan?`, `dibalas_pada?` |

- `nomor` = `<kode_hp>-<urutan 4 angka>`, misalnya `K7QD-0012`. Urutannya per HP.
- `nota_akar_id` = `id` nota itu sendiri. Nota koreksi untuk anggota yang sama memakai `nota_akar_id` nota lama, supaya pembayarannya ikut terbaca.
- Perubahan status yang sah: draf → harga_menyusul → terkunci, draf → terkunci, dan harga_menyusul atau terkunci → dibatalkan.

## Kebun

| Tabel | Kolom |
| --- | --- |
| `lahan` | `pemilik_akun_id`, `nama`, `komoditas`, `luas_m2`, `tahun_tanam?`, `sudah_menghasilkan`, `batas_hari_kosong`, `batas_hari_setor`, `status` (aktif, istirahat, berhenti, pindah_pemilik), `istirahat_sampai?`, `lat?`, `lng?`, `lat_kumpul?`, `lng_kumpul?` |
| `garapan` | `lahan_id`, `penggarap_akun_id?`, `nama_penggarap`, `luas_m2?`, `cara_upah` (bagi_hasil, upah), `cara_bayar` (lewat_penggarap, terpisah), `batas_kasbon?`, `batas_belanja_tanpa_izin?`, `mulai`, `diajukan_berhenti_pada?`, `berhenti?`, `status` (menunggu, aktif, penyelesaian, belum_sepakat, selesai), `cara_berhenti?` (mundur, diberhentikan, meninggal, lahan_berhenti) |
| `aturan_bagi` | `lahan_id`, `garapan_id`, `bagian_pemilik_bp`, `berlaku_dari`, `disetujui_pemilik_pada?`, `disetujui_penggarap_pada?`, `cara_setuju_penggarap?` (aplikasi, kertas), `foto_persetujuan_path?` |
| `kode_lahan` | `lahan_id`, `garapan_id`, `kode`, `aktif`, `dimatikan_pada?` |
| `nota_luar` | `lahan_id`, `garapan_id`, `nama_pengepul`, `nomor_wa_pengepul?`, `tanggal`, `bruto_gram?`, `potongan_gram?`, `netto_gram`, `harga_per_kg?`, `penyesuaian`, `keterangan_penyesuaian?`, `total_di_nota?`, `foto_path?`, `disetujui_penggarap_pada?`, `alasan_mutu?` (basah, tercampur, mentah, lainnya), `kelompok_nota_id?`, `netto_nota_gram?`, `foto_asal?` (kamera, galeri), `foto_sha256?` |
| `nota_lahan` | `lahan_id`, `garapan_id`, `nota_id?`, `nota_luar_id?`, `tanggal`, `nama_pengepul`, `bruto_gram?`, `potongan_gram?`, `netto_gram`, `kg_perkiraan`, `harga_per_kg?`, `penyesuaian`, `keterangan_penyesuaian?`, `nilai?`, `bagian_pemilik?`, `bagian_penggarap?`, `label_sumber` (dari_pengepul, dibenarkan_pengepul, dicatat_sendiri), `pihak_sama`, `dihubungkan_susulan`, `ganda_dari_id?`, `uang_diterima_pada?`, `alasan_mutu?`, `foto_path?`, `ditolak_penggarap_pada?`, `dibatalkan_pada?` |
| `pemeriksaan` | `lahan_id`, `garapan_id`, `nota_lahan_id?`, `kabar_panen_id?`, `biaya_kebun_id?`, `cek_titik_id?`, `jenis`, `pesan`, `dijelaskan_pada?`, `penjelasan?`, `penjelasan_ditolak_pada?`, `alasan_ditolak?` |
| `panen` | `lahan_id`, `garapan_id`, `waktu`, `foto_path?`, `berat_kebun_gram?`, `foto_timbangan_path?`, `jumlah_satuan?` (tandan atau keping), `lat?`, `lng?`, `lokasi_tiruan`, `keadaan` (tersedia, ditahan, hilang), `alasan_belakangan?`, `catatan?` |
| `panen_nota` | `lahan_id`, `panen_id`, `nota_lahan_id`, `gram` |
| `patokan_hasil` | `lahan_id`, `bulan` (YYYY-MM), `wajar_gram?`, `asal` (awal, rata_kebun, tahun_lalu, diisi_pemilik), `alasan_rendah?`, `foto_alasan_path?`, `alasan_diterima` |
| `jadwal_kebun` | `lahan_id`, `pekerjaan`, `jarak_hari`, `tanggal_berikutnya`, `perkiraan_biaya?`, `aktif` |
| `kegiatan_kebun` | `lahan_id`, `jadwal_id?`, `pekerjaan`, `rencana`, `selesai?`, `status` (rencana, disetujui, selesai, ditunda, dilewati), `foto_path?`, `lat?`, `lng?`, `lokasi_tiruan`, `jumlah_pakai?`, `satuan?`, `alasan?` |
| `biaya_kebun` | `lahan_id`, `garapan_id?`, `kegiatan_id?`, `jenis`, `jumlah`, `porsi_pemilik_bp`, `dibayar_oleh` (pemilik, penggarap), `tanggal_bayar?`, `tanggal_pakai?`, `golongan` (operasional, investasi), `foto_path?`, `foto_sha256?`, `jumlah_beli?`, `satuan?`, `izin_pada?`, `ditolak_pada?`, `foto_terima_path?`, `diterima_barang_pada?`, `jumlah_kerja?`, `satuan_kerja?` (m2, gram, hari_orang, pokok), `harga_satuan?`, `disetujui_pada?`. `tanggal_bayar` kosong berarti baru minta izin: belum bisa disetujui dan tidak dihitung di mana pun |
| `tarif_kerja` | `lahan_id`, `pekerjaan`, `satuan_kerja` (m2, gram, hari_orang, pokok), `harga_satuan`, `berlaku_dari`, `disetujui_penggarap_pada?`. Hanya pemilik lahan yang boleh menulis, kecuali kolom persetujuan. Untuk m2 harganya per hektare, untuk gram per kg |
| `pekerja_biaya` | `lahan_id`, `garapan_id?`, `biaya_kebun_id`, `nama`, `hari_kerja`. Hanya untuk upah harian. Jangan menyimpan NIK atau foto KTP |
| `anggaran_kebun` | `lahan_id`, `tahun`, `jenis`, `jumlah` |
| `barang_kebun` | `lahan_id`, `garapan_id`, `nama`, `foto_path?`, `keadaan` (ada, rusak, hilang), `terakhir_dicek?`, `pengganti_dari_id?`, `biaya_kebun_id?`, `kembali_pada?` |
| `alat_kebun` (tahap 2) | `lahan_id`, `jenis` (kamera, pelacak_kendaraan, timbangan, lainnya), `nama`, `letak?`, `terpasang_pada`, `diberitahukan_pada`, `kuota_habis_pada?`, `terakhir_hidup?`, `dilepas_pada?` |
| `kejadian_alat` (tahap 2) | `lahan_id`, `alat_id`, `waktu`, `jenis` (hasil_keluar, kendaraan, orang, tidak_jelas), `foto_path?`, `catatan?`, `panen_id?`, `nota_lahan_id?`, `selesai_pada?`. Hanya untuk pemilik lahan |
| `titik_kebun` (tahap 2) | `lahan_id`, `nomor`, `lat?`, `lng?`, `aktif` |
| `cek_titik` (tahap 2) | `lahan_id`, `garapan_id`, `titik_id`, `kegiatan_id?`, `diminta_pada`, `batas_pada`, `waktu?`, `foto_path?`, `lat?`, `lng?`, `lokasi_tiruan`, `alasan?` |
| `acuan_harga` | `lahan_id`, `tanggal`, `harga_per_kg`, `catatan?`. Hanya untuk pemilik lahan |
| `rekening_pemilik` | `lahan_id`, `bank`, `nomor`, `atas_nama`. Hanya ditambah, dan baris terbaru yang berlaku. Hanya pemilik lahan yang boleh menulis |
| `cek_lapangan` | `lahan_id`, `nota_lahan_id?`, `jenis` (telepon_pengepul, kunjungan), `dipilih_pada`, `dikerjakan_pada?`, `hasil?` (cocok, beda, tidak_terhubung), `foto_path?`, `catatan?`. Hanya untuk pemilik lahan |
| `kabar_panen` | `lahan_id`, `garapan_id`, `minggu` (tanggal hari Senin), `alasan` (hujan, sakit, libur, gugur_daun, belum_matang, lainnya), `catatan?`. Hanya untuk minggu tanpa panen |
| `aturan_bonus` | `lahan_id`, `garapan_id`, `berlaku_dari` (YYYY-MM), `bonus_maks`. Hanya pemilik lahan yang boleh menulis; 0 berarti tanpa bonus |
| `pengecualian_poin` | `lahan_id`, `garapan_id`, `kebiasaan`, `tabel`, `baris_id`, `alasan`, `diterima_pada?`, `ditolak_pada?` |
| `poin_bulanan` | `lahan_id`, `garapan_id`, `bulan` (YYYY-MM), `rincian_json`, `nilai?`, `bonus_maks`, `bonus`, `status` (tanpa_bonus, menunggu, ditahan, dibayar, tidak_diberikan), `biaya_kebun_id?`, `alasan?`. Nilai hanya ditulis server saat bulan ditutup |
| `penyelesaian` | `lahan_id`, `garapan_id`, `sisa_bagian`, `penggantian`, `pinjaman`, `potong_pinjaman`, `dibayar_pemilik`, `disetujui_pemilik_pada?`, `disetujui_penggarap_pada?`, `cara_setuju_pemilik?`, `cara_setuju_penggarap?` (aplikasi, kertas), `wakil_penyetuju?`, `foto_persetujuan_path?`, `keberatan?` |

**Satu pemilik boleh punya banyak `lahan`.** Satu akun juga boleh menjadi pemilik di satu lahan dan penggarap di lahan lain.

**Satu penggarap boleh punya banyak `garapan` aktif**, satu untuk tiap lahan, dan pemiliknya boleh berbeda. Bagi hasil, kode, setoran, dan penyelesaian selalu dihitung per garapan.

Bila satu nota kertas memuat hasil beberapa lahan, buat satu `nota_luar` untuk tiap lahan dengan `kelompok_nota_id` yang sama. Berat di baris itu hanya bagian lahan tersebut, sedangkan `netto_nota_gram` dan `total_di_nota` berisi angka seluruh nota.

`nota_lahan` sengaja menyalin hasil timbang. Pemilik lahan cukup menerima tabel ini, tanpa membaca `nota` atau pembayaran milik pengepul.

## Uang

| Tabel | Kolom |
| --- | --- |
| `buku_kas` | `buku` (pengepul_anggota, penggarap_pemilik), `bisnis_id?`, `anggota_id?`, `lahan_id?`, `garapan_id?`, `jenis`, `jumlah`, `efek_panen`, `efek_utang`, `efek_bagian`, `efek_ganti`, `efek_pinjam`, `nota_akar_id?`, `nota_lahan_id?`, `sumber` (tunai, transfer, titipan, bukan_uang), `membalik_id?`, `kelompok_bayar_id?`, `kasbon_id?`, `setoran_id?`, `jatuh_tempo?`, `foto_path?`, `catatan?` |
| `kasbon` | `pihak` (pemilik_lahan, pengepul), `lahan_id?`, `garapan_id?`, `bisnis_id?`, `anggota_id?`, `diajukan_oleh` (peminjam, pemberi), `saldo_awal`, `jumlah_diminta`, `jumlah_disetujui?`, `keperluan?`, `cicilan?`, `jatuh_tempo?`, `status` (diajukan, disetujui, ditolak, dibatalkan, kedaluwarsa, diserahkan, berselisih, diterima), `dijawab_pada?`, `alasan_jawaban?`, `diserahkan_pada?`, `diterima_pada?`, `bukti_path?`, `cara_setuju` (aplikasi, kertas) |
| `foto_kesepakatan` | `kasbon_id?`, `buku_kas_id?`, `lahan_id?`, `garapan_id?`, `bisnis_id?`, `anggota_id?`, `foto_path`, `foto_asal` (kamera, galeri), `catatan?`. Isi salah satu: `kasbon_id`, atau `buku_kas_id` untuk utang yang dicatat langsung. Hanya bisa ditambah |
| `setoran` | `lahan_id`, `garapan_id`, `pengirim` (penggarap, pengepul), `jumlah`, `untuk_pinjaman`, `bukti_path?`, `cara` (tunai, transfer), `status` (dikirim, diterima, berselisih, dibatalkan), `dikonfirmasi_pada?`, `catatan?` |
| `setoran_nota` | `lahan_id`, `setoran_id`, `nota_lahan_id`, `jumlah` |

Arti lima kolom efek, semuanya bisa plus atau minus:

- `efek_panen`: uang hasil panen yang masih harus dibayar pengepul ke anggota.
- `efek_utang`: utang anggota ke pengepul.
- `efek_bagian`: bagian pemilik lahan yang masih harus dikirim penggarap.
- `efek_ganti`: uang penggarap yang harus diganti pemilik lahan.
- `efek_pinjam`: pinjaman penggarap ke pemilik lahan.

`jumlah` selalu positif, dan kolom efek diisi menurut tabel ini:

| `jenis` | Kapan | Efek |
| --- | --- | --- |
| `nilai_panen` | Nota terkunci | `efek_panen` + |
| `bayar_tunai` | Pengepul membayar nota | `efek_panen` − |
| `uang_muka` | Dibayar sebelum harga keluar | `efek_panen` − |
| `titipan` | Kelebihan bayar disimpan untuk nota berikutnya | `efek_panen` − |
| `pakai_titipan` | Titipan dipakai; selalu disertai `bayar_tunai` dengan `sumber` titipan | `efek_panen` + |
| `pembulatan_turun` | Uang tunai dibulatkan ke bawah | `efek_panen` − |
| `pembulatan_naik` | Uang tunai dibulatkan ke atas | `efek_panen` + |
| `bayar_pemilik` | Pengepul membayar bagian pemilik terpisah | `efek_panen` − |
| `utang_baru` | Anggota meminjam, atau kelebihan bayar dijadikan utang | `efek_utang` + |
| `potong_utang` | Utang dipotong dari nota | `efek_panen` − dan `efek_utang` − |
| `cicilan_tunai` | Anggota membayar utang tunai | `efek_utang` − |
| `bagian_pemilik` | Nota lahan punya nilai | `efek_bagian` + |
| `setoran_diterima` | Pemilik mengonfirmasi setoran | `efek_bagian` − |
| `biaya_ditanggung_penggarap` | Pemilik membayar biaya yang sebagian menjadi tanggungan penggarap | `efek_bagian` + |
| `penggantian` | Penggarap menalangi biaya tanggungan pemilik | `efek_ganti` + |
| `bayar_penggantian` | Pemilik mengganti talangan | `efek_ganti` − |
| `pinjaman` | Uang kasbon dari pemilik sudah diterima penggarap | `efek_pinjam` + |
| `bayar_pinjaman` | Pinjaman dibayar atau dipotong | `efek_pinjam` − |
| `pembalik` | Membatalkan satu baris; `membalik_id` wajib | Kebalikan dari baris yang dibatalkan |

## Rumus

`bulat(a, b)` = pembagian a/b dengan pembulatan setengah ke atas. Untuk a ≥ 0: `(2 × a + b) ~/ (2 × b)`.

**R1. Berat setelah tara** = `bruto_gram − tara_gram`. Harus lebih dari 0.

**R2. Potongan satu timbangan.** Untuk tiap nama potongan, ambil satu aturan yang berlaku pada tanggal sesi, dengan urutan: anggota, kualitas, tempat, lalu bisnis. Bila satu aturan mengisi beberapa kolom, pakai kolom paling khusus. Bila masih sama, pakai `berlaku_dari` terbaru, lalu `dibuat_pada` terbaru.

- persen: `bulat(berat_setelah_tara × nilai, 10000)`
- kg_per_timbangan: `nilai`
- kg_per_karung: `nilai × jumlah_karung`

Jumlahkan semuanya. Bila `pembulatan_gram` lebih dari 0, bulatkan jumlahnya ke kelipatan itu: `bulat(jumlah, p) × p`. Hasilnya tidak boleh lebih besar dari berat setelah tara.

**R3. Netto** = berat setelah tara − potongan. **Nilai timbangan** = `bulat(netto_gram × harga_per_kg, 1000)`. **Total nota** = jumlah nilai timbangan + `penyesuaian`. Penyesuaian adalah rupiah yang tertulis di nota di luar berat dan harga: minus untuk ongkos angkut, plus untuk bonus. Bila tidak 0, `keterangan_penyesuaian` wajib diisi. Total tidak boleh di bawah 0. Utang tidak boleh dicatat sebagai penyesuaian.

Harga rata-rata selalu dihitung dari nilai timbangan, sebelum penyesuaian.

**R4. Bagi hasil.** `bagian_pemilik = bulat(nilai × bagian_pemilik_bp, 10000)` dan `bagian_penggarap = nilai − bagian_pemilik`. Pakai aturan yang disetujui kedua pihak dan berlaku pada tanggal nota. Untuk panen yang waktunya sebelum aturan atau penggarap berganti, pakai aturan yang berlaku pada waktu panen.

Nilai 3333 dan 6667 berarti tepat 1/3 dan 2/3: `bulat(nilai, 3)` dan `bulat(nilai × 2, 3)`. Aturan ini juga dipakai di R8.

**R5. Satu nota untuk beberapa lahan.** Jumlah kg harus sama dengan total netto. Nilai tiap lahan = `bulat(total_nilai × gram_lahan, total_netto_gram)`, dan lahan terakhir menerima sisanya supaya jumlahnya tepat. Bruto, potongan, dan penyesuaian dibagi dengan cara yang sama.

**R6. Batas potong utang** = yang terkecil dari: sisa utang anggota, sisa tagihan nota, dan `total_nilai − jumlah bagian_pemilik`.

**R7. Status bayar nota.** `sisa` = jumlah `efek_panen` untuk `nota_akar_id` itu. Tanpa pembayaran = belum dibayar; `sisa` > 0 dengan pembayaran = dibayar sebagian; 0 = lunas; di bawah 0 = lebih bayar.

**R8. Biaya kebun.** Porsi pemilik = `bulat(jumlah × porsi_pemilik_bp, 10000)`. Nilai `porsi_pemilik_bp`: ditanggung pemilik 10000, ditanggung penggarap 0, dibagi sesuai kesepakatan. **Dipotong sebelum bagi hasil** memakai nilai `bagian_pemilik_bp`, karena hasil akhirnya sama. Karena itu biaya ini tidak pernah dikurangkan dua kali.

**R9. Penghasilan bersih pemilik** = jumlah `bagian_pemilik` − jumlah porsi pemilik dari biaya operasional yang disetujui. Investasi ditampilkan terpisah. Nota yang dibatalkan, ditolak penggarap, atau menunggu harga tidak dihitung. Begitu juga nota yang `ganda_dari_id`-nya terisi.

**R10. Sudah di tangan** = setoran berstatus diterima − uang yang benar-benar dibayar pemilik untuk biaya operasional dan penggantian.

**R11. Hasil wajar satu bulan**

1. Lahan belum menghasilkan: kosong, tanpa persentase dan tanpa status.
2. Angka yang diisi pemilik selalu didahulukan.
3. Ada data bulan yang sama tahun lalu: pakai angka itu.
4. Ada minimal 3 bulan data: nilai tengah 3 bulan terakhir.
5. Selain itu: luas dalam hektare × patokan awal, karet 165.000 gram dan sawit 1.250.000 gram per hektare per bulan.

Bulan merah tidak dipakai untuk poin 3 dan 4, kecuali pemilik menerima alasannya. Hasil wajar dikalikan `hari aktif / jumlah hari bulan itu`. Hari aktif adalah hari yang sudah lewat, saat lahan berstatus aktif dan ada garapan yang berjalan. Pada bulan penuh hasilnya sama dengan 1. Bulan yang hari aktifnya kurang dari setengah tidak dipakai untuk poin 3 dan 4.

**R12. Capaian** = `bulat(realita_gram × 100, wajar_gram)`. Status dari angka bulat itu: di atas 130 = terlalu tinggi, 85–130 = sesuai, 65–84 = perlu ditanya, di bawah 65 = jauh di bawah. Realita memakai netto. Bila satu lahan punya beberapa garapan dengan `luas_m2`, capaian juga dihitung per garapan memakai luas bagiannya.

**R13. Status bukti `nota_lahan`**, dihitung dan tidak disimpan. Periksa berurutan:

1. **Perlu diperiksa:** tidak ada bukti (bukan nota dari pengepul dan `foto_path` kosong), atau ada `pemeriksaan` yang belum dijelaskan atau penjelasannya ditolak.
2. **Menunggu harga:** `nilai` kosong.
3. **Terverifikasi:** setoran untuk nota itu berstatus diterima dan jumlahnya, tanpa `untuk_pinjaman`, minimal sama dengan bagian pemilik. Garapan tanpa bagi hasil langsung terverifikasi.
4. **Cukup bukti:** selain itu.

`foto_path` diisi saat foto diambil, sebelum fotonya terkirim. Bila filenya belum ada di server, tampilkan "foto sedang dikirim" dan jangan anggap tanpa bukti. Setelah 7 hari belum juga ada, buat `pemeriksaan`.

**R14. Penyelesaian akhir.** Sisa bagian = kebalikan dari saldo `efek_bagian`, jadi positif bila pemilik masih memegang hak penggarap. Yang dibayar pemilik = sisa bagian + penggantian biaya − pinjaman yang disepakati dipotong. Hasil minus berarti penggarap yang membayar.

**R15. Panen yang belum dijual.** Bila capaian bulan itu di bawah 65, hitung sekali lagi dengan menambahkan `berat_kebun_gram` dari panen bulan itu yang belum terhubung ke nota. Bila hasilnya 65 atau lebih, statusnya "menunggu dijual". Angka capaian aslinya tetap ditampilkan.

**R16. Poin rajin per garapan per bulan.** Bobot: `kabar` 20, `panen` 15, `jual` 25, `setor` 25, `kerja` 10, `jawab` 5. Untuk tiap kebiasaan yang punya kewajiban, `bp = bulat(tepat × 10000, wajib)`. Lalu `nilai = bulat(jumlah(bobot × bp), jumlah(bobot) × 100)`. Kebiasaan tanpa kewajiban dilewati, termasuk dari jumlah bobot.

- Minggu dihitung Senin sampai Minggu menurut waktu lokasi lahan. Hanya minggu yang seluruhnya aktif yang menjadi kewajiban.
- Kewajiban masuk ke bulan tempat batas waktunya jatuh.
- Kewajiban yang alasannya diterima pemilik tidak ikut `wajib`. Yang masih menunggu penjelasan ikut `wajib`, tetapi belum `tepat`.
- Bila kewajiban `kabar` kurang dari 2, `nilai` kosong.
- `bonus = bulat(bonus_maks × nilai, 100)`. Statusnya ditahan bila ada `pemeriksaan` yang belum dijelaskan, atau capaian bulan itu di bawah 65 tanpa alasan yang diterima. Status "menunggu dijual" pada R15 tidak menahan bonus.
- Bulan ditutup pada tanggal 8 bulan berikutnya. Sesudah itu `nilai` tidak berubah.

**R17. Tawaran cicilan kasbon** = yang terkecil dari: `cicilan` yang disepakati, sisa kasbon, dan jumlah `bagian_penggarap` dari nota yang sedang disetor. Sisa kasbon ke pemilik = jumlah `efek_pinjam` untuk garapan itu.

**R18. Upah menurut hasil kerja.** Hitungan upah = `bulat(jumlah_kerja × harga_satuan, pembagi)`. Pembagi: m2 = 10000 (harga per hektare), gram = 1000 (harga per kg), hari_orang dan pokok = 1. Tandai biaya bila `jumlah` lebih besar dari hitungan itu, `harga_satuan` lebih besar dari `tarif_kerja` yang berlaku pada tanggal kerja, atau `jumlah_kerja` m2 lebih besar dari `luas_m2` lahan. Untuk hari_orang, `jumlah_kerja` harus sama dengan jumlah `hari_kerja` di `pekerja_biaya`.

**R19. Kejadian alat dan panen (tahap 2).** `kejadian_alat` jenis hasil_keluar dianggap cocok bila ada `panen` atau `nota_lahan` di lahan itu dari 2 hari sebelum sampai 2 hari sesudah tanggal kejadian. Bila tidak ada setelah 2 hari, tawarkan pertanyaan ke penggarap. Tanggal memakai waktu lokasi lahan.

**Batas biaya aplikasi** (keputusan Bams, 31 Desember 2026): pencatatan biaya kebun dibuat lengkap, tetapi tidak ada tabel, fungsi, atau kolom yang boleh bergantung pada layanan berbayar. `alat_kebun` dan `kejadian_alat` hanya dipakai UC-35, dan fitur lain harus berjalan tanpa keduanya.

## Penjualan ke pabrik (Tahap 2)

Tabel berikut hanya boleh dibaca dan ditulis oleh pemilik bisnis (`pemilik_bisnis`). Petugas, anggota, penggarap, dan pemilik lahan tidak pernah menerimanya.

| Tabel | Kolom |
| --- | --- |
| `penjualan` | `bisnis_id`, `pabrik`, `tanggal`, `diterima_pabrik_gram`, `harga_jual_per_kg`, `nilai_jual`, `catatan?` |
| `penjualan_sesi` | `bisnis_id`, `penjualan_id`, `sesi_id`, `gram_dijual` |
| `biaya_usaha` | `bisnis_id`, `penjualan_id?`, `jenis`, `jumlah`, `tanggal`, `catatan?` |

## Tabel yang hanya ada di HP

Tabel ini tidak pernah dikirim ke server.

| Tabel | Kolom |
| --- | --- |
| `kiriman_ditolak` | `tabel`, `baris_id`, `isi_json`, `alasan`, `ditolak_pada`, `selesai_pada?` |
| `antrean_foto` | `tabel`, `baris_id`, `path_hp`, `path_server`, `percobaan`, `terkirim_pada?` |

## Data yang boleh turun ke HP

| Peran | Menerima |
| --- | --- |
| Pemilik bisnis | Semua tabel dengan `bisnis_id` miliknya |
| Petugas (tahap 2) | Tabel bisnis itu, kecuali penjualan dan laba |
| Anggota (tahap 2) | Nota, timbangan, dan buku kas atas namanya sendiri |
| Penggarap | Semua tabel dengan `garapan_id` miliknya, dan tabel tanpa `garapan_id` untuk setiap lahan yang digarapnya. Hanya untuk masa garapannya, dan tanpa `acuan_harga`, `cek_lapangan`, serta `kejadian_alat`. `alat_kebun` tetap turun, supaya penggarap tahu alat apa yang terpasang. Baris `kasbon` dan `foto_kesepakatan` hanya untuk kasbon ke pemilik lahan |
| Pemilik lahan | Semua tabel dengan `lahan_id` miliknya, tanpa `kasbon` dan `foto_kesepakatan` antara anggota dan pengepul |

Pengepul yang memindai kode hanya mengirim `nota_lahan`. Ia tidak menerima riwayat lahan itu.
