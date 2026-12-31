# BukuTimbang: rancangan mandor digital untuk pemilik lahan lepas tangan

31 Desember 2026

Dokumen ini memperluas [rancangan-aplikasi.md](rancangan-aplikasi.md) dan [kecurangan-penggarap.md](kecurangan-penggarap.md) untuk sasaran yang paling ketat di Mode Kebun: **pemilik lahan karet dan sawit yang 100% lepas tangan dari luar kota** — tidak punya mandor atau orang kepercayaan lokal, tidak kenal pengepul maupun toko tani setempat di awal, dan tidak pernah datang ke kebun.

> **Catatan acuan kerja:** Nama tabel, kolom, dan rumus yang berlaku untuk kode saat ini tetap mengacu pada [skema-data.md](skema-data.md). Bagian akhir dokumen ini memisahkan fitur yang **sudah tertampung** di skema sekarang dan fitur **usulan tambahan** yang memerlukan pembaruan skema atau use case sebelum dikodekan.
>
> **Disesuaikan dengan putusan Bams, 31 Desember 2026:**
> - Aplikasi tidak memakai layanan berbayar. Alat dan layanan yang perlu uang hanya saran ([alat-pemantauan.md](alat-pemantauan.md)).
> - Kebun tidak punya sinyal 4G. Semua bukti di kebun disimpan di HP dan diperiksa setelah terkirim, bukan saat itu juga.

---

## Ide besar tambahan

**Dari "penggarap melapor" menjadi "mandor digital berbasis rantai bukti silang".**

Bila pemilik 100% lepas tangan, dua syarat wajib terpenuhi sekaligus:

1. **Klaim penggarap tidak boleh berdiri sendiri.** Setiap angka panen, nota penjualan, alasan cuaca, dan biaya perawatan dikunci silang oleh fisik komoditas (karet dan sawit), pagar GPS, data cuaca server, atau pihak ketiga (pengepul dan toko tani).
2. **Pemilik tidak dibebani kerja mandor harian.** Sistem memeriksa otomatis di belakang layar setelah catatan dari HP penggarap terkirim. Selama semua bukti silang cocok, laporan berstatus hijau otomatis dan pemilik cukup melihat ringkasan serta uang masuk. Pemilik hanya dicolek ketika sistem menemukan selisih.

Tiga kebocoran utama yang ditutup oleh rancangan ini:

1. **Manipulasi hasil jual dan nota palsu** (nota kertas ditulis sendiri atau kongkalikong).
2. **Penggelapan panen di hulu sebelum ditimbang** (sebagian tandan sawit atau bokar karet dijual terpisah di jalan).
3. **Biaya operasional fiktif** (uang pupuk atau penyiangan diminta, kuitansi dipalsukan, tetapi barang dijual lagi atau tidak dikerjakan).

---

## Pondasi: Pagar Kebun GPS (Geofence Lahan)

Sekali saja saat garapan dimulai, penggarap berjalan mengelilingi batas kebun sambil menekan **Rekam Batas Kebun** di aplikasi (tetap jalan tanpa sinyal).

- **Validasi luas asli:** Aplikasi menghitung luas poligon GPS dan membandingkannya dengan `luas_m2` pada tabel `lahan`. Penggarap tidak bisa meminta dosis pupuk untuk 3 hektare bila kebun aktifnya hanya 1,8 hektare.
- **Kunci lokasi bukti:** Semua foto panen di hulu dan foto pekerjaan perawatan wajib berada di dalam poligon pagar kebun ini (bukan sekadar satu titik `lat`/`lng`), ditambah pemeriksaan `lokasi_tiruan` dari Android.

---

## 1. Menutup penggelapan sebelum ditimbang (Karet vs Sawit)

Penggelapan sebelum timbang terjadi di antara pohon, tempat kumpul kebun (TPH), dan lapak pengepul. Karena karet dan sawit berbeda sifat fisiknya, penguncian hulu-ke-hilir dibedakan per komoditas dengan memanfaatkan `jumlah_satuan` dan `berat_kebun_gram` pada tabel `panen`.

| Komoditas | Kunci fisik di hulu (di dalam GPS kebun) | Kunci di hilir (nota pengepul) | Pemeriksaan otomatis di sistem |
| --- | --- | --- | --- |
| **Sawit** *(siklus 10–14 hari)* | Foto seluruh tumpukan di TPH dalam satu bidikan kamera aplikasi (`lat_kumpul`/`lng_kumpul`) + isi **jumlah tandan (janjang)** dan karung brondolan sebelum diangkut. | Berat nota dibagi jumlah tandan = **BJR (Berat Janjang Rata-rata)** aktual. | 1. **Selisih tandan/BJR:** Jika `jumlah_satuan × BJR wajar menurut tahun_tanam` jauh di atas berat nota, tandai kemungkinan tandan diturunkan di jalan.<br>2. **Rasio brondolan:** Panen sawit matang normalnya menghasilkan brondolan sekitar 8–12%. Jika brondolan selalu nol atau tidak pernah tercatat, buat `pemeriksaan` kemungkinan brondolan dijual terpisah. |
| **Karet** *(sadap rutin, jual mingguan/2 mingguan)* | Cek-in kumpul sadapan di dalam GPS kebun: foto + hitung **jumlah keping bokar/slab** (atau ember lateks) beserta perkiraan berat awal bila kebetulan ada timbangan gantung (saran, tidak wajib). | Berat basah, potongan air, dan jumlah keping yang tiba di pengepul. | **Kurva susut air alami:** Karet basah menyusut menurut lamanya hari simpan antara waktu sadap (`panen.waktu`) dan tanggal jual (`nota_lahan.tanggal`). Jika jumlah keping berkurang atau berat turun melampaui batas susut biologis karet + potongan air, buat `pemeriksaan`. |

### Validasi otomatis alasan "hujan" atau "musim trek"

Alasan paling umum saat sebagian panen dijual diam-diam adalah melaporkan *"minggu ini hujan terus, tidak bisa menyadap"* pada `kabar_panen` atau memberi `alasan_rendah` pada `patokan_hasil`.

- Saat data tersinkron ke server, Edge Function menarik **riwayat curah hujan harian** berdasarkan koordinat `lat`/`lng` lahan (hanya dari layanan data cuaca yang gratis; bila tidak ada, pemeriksaan ini dilewati) serta membandingkan tren bulan itu dengan kebun sekitar secara anonim bila tersedia.
- Bila penggarap melaporkan hujan berturut-turut pada minggu yang tercatat kering di titik GPS lahan tersebut, sistem otomatis membuat baris `pemeriksaan` tanpa pemilik harus menebak dari kota lain.

---

## 2. Menutup celah nota palsu tanpa kenal pengepul lokal

Karena pemilik lepas tangan tidak mengenal pengepul di desa, aplikasi membangun kepercayaan bertingkat tanpa mengharuskan pemilik datang ke lokasi:

### A. Bukti foto "3-in-1" di GPS lapak pengepul

Untuk `nota_luar` (pengepul yang belum memakai BukuTimbang), penggarap tidak boleh hanya memotret kertas nota di meja rumah:

- Foto wajib diambil langsung dari kamera aplikasi (`foto_asal = kamera`) saat berada di **titik GPS lapak pengepul** (wajib berada di luar poligon kebun).
- Foto harus memuat **barang di atas timbangan, angka timbangan, dan kertas nota** (atau sepasang foto berurutan di titik dan menit yang sama), ditambah pencocokan `foto_sha256` lintas kebun agar satu foto tidak pernah dipakai dua kali.

### B. Profil GPS pengepul & deteksi pengepul fiktif

- Sistem mengelompokkan riwayat koordinat GPS dan `nomor_wa_pengepul` untuk setiap `nama_pengepul`.
- **Deteksi nomor WA kedua milik penggarap:** Bila penggarap mendaftarkan nomor WA lain miliknya sendiri untuk berpura-pura menjadi pengepul pada pembenaran WA (`UC-29`), sistem menandai kejanggalan bila titik GPS transaksi lapak selalu berimpitan dengan lokasi rumah/kebun penggarap atau harga/potongannya menyimpang dari `acuan_harga`.
- Setiap nota kertas baru dapat memicu tautan konfirmasi satu ketuk (`web_nota`) dari pemilik ke WA pengepul, sekaligus menawarkan **`cara_bayar = terpisah`** agar pengepul mentransfer `bagian_pemilik` langsung ke `rekening_pemilik`.

### C. Efek tarik ekosistem ke Mode Pengepul (Jalur Emas)

Pemilik lahan didorong menetapkan aturan sederhana kepada penggarap: *"Utamakan jual ke pengepul yang memakai BukuTimbang supaya bagi hasil dan bonus poin rajin langsung cair tanpa tunggu pemeriksaan."*

- Saat pengepul memakai Mode Pengepul dan memindai `kode_lahan` (`UC-16`), `nota_lahan` berlabel `dari_pengepul` tercipta otomatis dari nota terkunci pengepul. Celah nota kertas palsu tertutup penuh.

---

## 3. Menutup biaya operasional fiktif dan penggelapan pupuk

Supaya pemilik di luar kota yakin uang pupuk, herbisida, dan penyiangan benar-benar menjadi perawatan kebun:

### A. Belanja langsung ke rekening/QRIS toko tani (`dibayar_oleh = pemilik`)

Uang pembelian barang bernilai besar (pupuk dan obat) **tidak lewat tangan penggarap**:

1. Penggarap datang ke toko pertanian setempat, memotret barang yang akan dibeli, rincian harga, serta **QRIS atau nomor rekening resmi atas nama toko tani** langsung dari kamera aplikasi (koordinat GPS toko otomatis tercatat). Bila toko juga tanpa sinyal, pengajuannya terkirim saat penggarap mendapat sinyal.
2. Pemilik menerima notifikasi di HP, memeriksa kesesuaian dosis dengan luas poligon lahan, lalu mentransfer **langsung ke rekening/QRIS toko tani** tersebut lewat aplikasi banknya sendiri. BukuTimbang hanya mencatat, tidak memproses pembayaran.
3. Penggarap tinggal membawa barang ke kebun. Modus kuitansi kosong warung dan *mark-up* harga tertutup.

### B. Misi "Titik Cek GPS Acak" untuk persetujuan upah kerja

Untuk memastikan pupuk benar-benar ditebar merata (tidak dijual kembali) dan penyiangan benar-benar dikerjakan di seluruh kebun (bukan hanya difoto di satu sudut dekat jalan), laporan `kegiatan_kebun` memakai 3 langkah bukti di dalam pagar GPS kebun. Semuanya bisa dikerjakan tanpa sinyal selama permintaan titiknya sudah terunduh di HP. Untuk titik acak, aturan yang berlaku adalah [UC-36](usecase/UC-36-cek-titik-kebun.md) (tahap 2) bila ada perbedaan.

1. **Bukti barang masuk kebun (1 layar):** Semua karung pupuk utuh wajib difoto berjejer dalam **satu frame** di dalam GPS kebun (mencegah 2 karung yang sama difoto berulang kali).
2. **Titik cek koordinat acak (Before–After):** Aplikasi memilih **3 titik koordinat acak** di dalam poligon lahan (misalnya blok utara, tengah, dan selatan). Tombol kamera untuk titik tersebut baru terbuka ketika GPS penggarap benar-benar berada di dekat titik itu, untuk memotret kondisi sebelum dan sesudah (piringan pohon bersih atau butiran pupuk tampak di piringan).
3. **Bukti kemasan rusak (anti jual ulang):** Di akhir pemupukan, penggarap memotret seluruh karung kosong dalam satu frame dalam keadaan **sudah dibelah memanjang dari atas ke bawah**, sehingga kemasan tidak bisa dipakai mengemas ulang atau dijual kembali sebagai pupuk utuh.

### C. Audit dampak agronomi (Biaya vs Kurva Hasil & Satelit)

- Aplikasi menandai setiap `biaya_kebun` pemupukan pada grafik `patokan_hasil` dan realita panen bulan-bulan berikutnya.
- Bila biaya pupuk rutin keluar penuh selama setahun tetapi kurva hasil bersih terus merosot jauh di bawah standar umur tanaman (`tahun_tanam`) padahal curah hujan normal, sistem memberi peringatan evaluasi garapan kepada pemilik.
- *(Tahap 3, hanya bila datanya gratis, untuk kebun luas ≥ 1 ha)*: Server dapat membandingkan poligon GPS lahan dengan indeks kehijauan citra satelit terbuka (seperti Sentinel-2 NDVI setiap beberapa minggu) untuk mendeteksi kebun yang dibiarkan menjadi semak belukar atau mengalami penebangan tanaman tanpa izin.

---

## Pengalaman pemilik yang 100% lepas tangan

Seluruh pemeriksaan di atas berjalan otomatis sehingga pemilik di luar kota cukup melakukan **tiga tindakan ringan**:

1. **Pantau satu layar status:** Selama hulu-hilir cocok, GPS valid, cuaca selaras, dan uang masuk, kebun tampil **Hijau** beserta waktu data terakhir terkirim. Terlambat terkirim karena tidak ada sinyal bukan kesalahan penggarap. Pemilik hanya membuka rincian ketika muncul kartu **Perlu diperiksa** yang sudah menyebutkan letak selisihnya secara spesifik.
2. **Bayar langsung ke toko tani (2–3 kali setahun):** Transfer langsung ke QRIS/rekening toko saat pengajuan pupuk muncul dan sudah sesuai anggaran tahunan.
3. **Konfirmasi uang masuk & beri insentif jujur:** Menekan konfirmasi `setoran` di rekening dan membiarkan sistem menghitung `poin_bulanan` serta bonus bagi penggarap yang disiplin dan jujur.

---

## Peta keselarasan dengan skema dan use case saat ini

Tabel ini menjadi panduan agar pengembangan kode tetap tertib mengikuti [skema-data.md](skema-data.md) dan daftar tugas di [usecase/README.md](usecase/README.md).

| Bagian rancangan ini | Yang sudah ada di `skema-data.md` & Use Case | Usulan tambahan (perlu pembaruan skema & UC baru/revisi) |
| --- | --- | --- |
| **Pagar Kebun GPS** | Titik `lat`, `lng`, `lat_kumpul`, `lng_kumpul`, `luas_m2` pada `lahan`; bendera `lokasi_tiruan` pada `panen` & `kegiatan_kebun` ([UC-15](usecase/UC-15-daftarkan-lahan.md), [UC-17](usecase/UC-17-laporkan-panen.md)). | Kolom poligon batas kebun (`batas_geojson` + `luas_ukur_m2`) pada `lahan` dan layar rekam keliling batas kebun tanpa sinyal. |
| **Kunci hulu-hilir Sawit & Karet** | `berat_kebun_gram`, `jumlah_satuan` (tandan/keping) pada `panen`; penghubung `panen_nota`; tabel `pemeriksaan` ([UC-17](usecase/UC-17-laporkan-panen.md), [UC-18](usecase/UC-18-periksa-laporan-dan-uang.md)). | Kolom terpisah untuk brondolan sawit di hulu, rumus BJR menurut `tahun_tanam`, dan rumus batas susut air alami karet menurut selisih hari sadap → jual. |
| **Validasi cuaca otomatis** | `kabar_panen` dengan `alasan = hujan`; `patokan_hasil` dengan `alasan_rendah` ([UC-19](usecase/UC-19-hasil-wajar-dan-realita.md), [UC-20](usecase/UC-20-kabar-dan-jadwal-kosong.md)). | Edge Function penarik curah hujan harian pada `lat`/`lng` lahan dari layanan gratis + pembuatan baris `pemeriksaan` otomatis saat klaim hujan bertentangan dengan data cuaca. |
| **Anti-nota palsu & pengepul fiktif** | `foto_asal`, `foto_sha256`, `nomor_wa_pengepul` pada `nota_luar`; `acuan_harga`; `cara_bayar = terpisah`; `rekening_pemilik`; pembenaran WA ([UC-18](usecase/UC-18-periksa-laporan-dan-uang.md), [UC-29](usecase/UC-29-pembenaran-nota-luar.md)). | Penyimpanan `lat`/`lng` saat memotret `nota_luar`, panduan kamera 3-in-1 (barang + timbangan + nota), dan deteksi tumpang-tindih GPS lapak pengepul dengan lokasi penggarap. |
| **Bayar langsung ke toko tani** | `dibayar_oleh = pemilik`, `jumlah_beli`, `satuan`, `foto_path`, `foto_sha256`, `disetujui_pada`, `izin_pada`, dan `foto_terima_path` pada `biaya_kebun` ([UC-22](usecase/UC-22-biaya-kebun.md), izin dan serah terima di T8). | Status alur *"Pengajuan belanja toko"* lengkap dengan foto QRIS/rekening toko dan `lat`/`lng` lokasi toko sebelum pemilik mentransfer. |
| **Titik cek GPS acak & karung dibelah** | `kegiatan_kebun` dengan `foto_path`, `lat`, `lng`, `lokasi_tiruan`, `jumlah_pakai` ([UC-21](usecase/UC-21-kalender-kebun.md)); titik acak di `titik_kebun` dan `cek_titik` ([UC-36](usecase/UC-36-cek-titik-kebun.md), tahap 2). | Tabel anak `bukti_kegiatan` untuk menyimpan multi-foto bertahap (karung utuh 1 layar dan karung kosong dibelah). |
| **Pantauan satelit kebun luas** | Grafik perbandingan hasil wajar, realita, dan penanda pemupukan ([UC-19](usecase/UC-19-hasil-wajar-dan-realita.md), [UC-23](usecase/UC-23-laporan-penghasilan-bersih.md)). | Integrasi indeks kehijauan satelit (NDVI) berkala dari data gratis di server untuk poligon kebun ≥ 1 ha (Tahap 3). |
