# BukuTimbang: panduan untuk LLM

Baca file ini dulu sebelum mengerjakan tugas apa pun. Isinya berlaku untuk semua LLM: Gemini, Claude, GPT, dan lainnya.

## Tentang aplikasi

BukuTimbang mencatat timbangan karet dan sawit. Ide besarnya: **setiap kilogram yang dijual tercatat sekali, dengan angka yang sama bagi pengepul, penggarap, dan pemilik lahan.** Aplikasi punya Mode Pengepul dan Mode Kebun, dan keduanya wajib jalan tanpa sinyal.

## Dokumen dan urutan membacanya

1. `docs/usecase/README.md`: daftar use case, urutan kerja, dan statusnya.
2. File use case yang sedang dikerjakan, misalnya `docs/usecase/UC-07-atur-potongan.md`.
3. `docs/skema-data.md`: nama tabel, kolom, dan rumus. **File ini yang benar bila dokumen lain berbeda.**
4. `docs/contoh-hitungan.json`: angka masukan dan hasil yang wajib dipakai sebagai uji.
5. `docs/edge-cases.md` dan `docs/rancangan-aplikasi.md`: latar belakang, dibaca bila perlu.
6. `docs/desain/README.md`: warna, ukuran, dan gambar tiap layar. Baca sebelum membuat layar.
7. `.agents/skills/uiux-mudah-dipakai/SKILL.md` dan `references/periksa-kemudahan.md` di folder yang sama: wajib dibaca setiap kali mendesain atau mengubah fitur yang punya layar.

## Cara mengerjakan

1. Kerjakan **satu tugas** dalam satu waktu, menurut nomor, misalnya `UC-07-T1`.
2. Pastikan tugas aplikasi di use case prasyarat sudah selesai. Tugas yang tempatnya di `supabase/`, `powersync/`, atau `web_nota/` boleh menyusul. Bila belum terpenuhi, berhenti dan katakan.
3. Baca kode yang sudah ada sebelum menulis. Pakai ulang fungsi yang tersedia.
4. Tulis uji bersama kodenya. Cek juga `docs/usecase/peta-edge-case.md` untuk kasus khusus yang wajib diuji, dan `docs/kecurangan-penggarap.md` bila mengerjakan Mode Kebun.
5. Jalankan `flutter analyze` dan `flutter test`. Keduanya harus bersih. Bila tidak bisa menjalankannya, katakan terus terang.
6. Centang tugas di file use case, lalu tulis ringkasan singkat: file yang berubah dan hasil uji.
7. Berhenti. Jangan lanjut ke tugas berikutnya tanpa diminta.

Bila dokumen tidak menjawab sesuatu, **jangan mengarang aturan uang, berat, atau hak akses**. Tanyakan, atau tulis sebagai pertanyaan di bagian "Catatan pengerjaan" pada file use case.

## Teknologi

| Bagian | Pilihan |
| --- | --- |
| Aplikasi | Flutter, Android dulu. ID aplikasi `com.yubana.bukutimbang` |
| Data di HP | SQLite lewat paket `powersync` |
| Server | Supabase: Auth Google, Postgres, Storage, Edge Functions |
| State | `flutter_riverpod` |
| Navigasi | `go_router` |
| Kabar | `firebase_messaging` dan `flutter_local_notifications` |
| Halaman nota | Halaman statis di `web_nota/`, memanggil Edge Function yang membalas JSON |

- Pasang paket dengan `flutter pub add <nama>`, supaya versinya cocok dengan SDK di komputer ini. Jangan menulis nomor versi dari ingatan.
- Periksa dokumentasi resmi paket sesuai versi di `pubspec.lock`, karena API-nya bisa berbeda dari yang Anda ingat.
- Jangan menambah paket lain tanpa menyebut alasannya.
- Edge Function Supabase tidak bisa menampilkan HTML di domain bawaan. Karena itu halaman nota berada di `web_nota/`.

## Susunan folder

```text
lib/
  main.dart
  app/            tema, rute, pembungkus aplikasi
  inti/           db, sinkron, uang, berat, waktu, foto, kabar
  fitur/<nama>/
    domain/       hitungan dan aturan, Dart murni tanpa Flutter
    data/         repository, satu-satunya tempat menulis SQL
    ui/           layar dan widget
  l10n/           app_id.arb
test/             susunannya sama dengan lib/
supabase/
  migrations/     SQL, aturan akses, trigger
  functions/      Edge Functions
powersync/        aturan sinkron
web_nota/         halaman nota untuk anggota
```

## Aturan yang tidak boleh dilanggar

**Uang dan berat**

- Uang adalah `int` rupiah. Berat adalah `int` gram. Persen adalah `int` basis poin, jadi 5% = 500. Jangan memakai `double` untuk ketiganya.
- Pembulatan memakai setengah ke atas, lewat fungsi di `lib/inti/`.
- Nota berstatus `terkunci` tidak boleh diubah atau dihapus. Kesalahan diperbaiki dengan nota koreksi.
- Baris `buku_kas` hanya boleh ditambah. Pembatalan memakai baris pembalik.
- Saldo selalu dihitung dari `buku_kas`, tidak disimpan sebagai angka tersendiri.
- Harga dan potongan disalin ke timbangan. Aturan baru tidak mengubah nota lama.

**Tanpa sinyal**

- Layar membaca dan menulis ke SQLite di HP, bukan langsung ke server. Pengecualiannya hanya masuk pertama kali dan menerima undangan.
- `id` adalah UUID yang dibuat di HP.
- Satu tindakan yang menulis beberapa tabel wajib berada dalam satu transaksi.
- Kiriman yang ditolak server masuk ke daftar "Perlu tindakan", tidak dibuang diam-diam.

**Hak akses**

- Aturan akses ditulis di dua tempat: aturan baris Supabase untuk data yang dikirim, dan aturan sinkron PowerSync untuk data yang turun ke HP.
- Pemilik lahan tidak boleh menerima `buku_kas` antara pengepul dan penggarap, atau tabel `nota` dan `timbangan`. Ia hanya menerima `nota_lahan`.
- Kunci rahasia tidak boleh masuk ke kode atau Git. Kunci `service_role` hanya dipakai di Edge Function.

**Lain-lain**

- Teks layar berbahasa Indonesia, disimpan di `lib/l10n/app_id.arb`, singkat, dan memakai kata yang dikenal petani.
- Tombol utama minimal setinggi 56 dp. Angka timbang tampil besar dan terbaca di bawah matahari.
- Nama tabel, kolom, dan istilah usaha memakai bahasa Indonesia, sama persis dengan `docs/skema-data.md`.
- Jangan mengaktifkan layanan berbayar, menghapus data, atau menerbitkan aplikasi tanpa persetujuan Bams.
- Layanan dan alat yang menimbulkan biaya hanya boleh ditulis sebagai saran. Fitur aplikasi tidak boleh bergantung padanya. Aturan ini tentang biaya menjalankan aplikasi, bukan tentang fitur biaya kebun (UC-22), yang tetap dibuat.
- Kebun tidak punya sinyal 4G. Semua yang dicatat di kebun harus bisa disimpan dulu di HP.
- Jangan mengubah file di `docs/`, kecuali centang tugas, "Catatan pengerjaan", dan status di daftar use case.

## Istilah

| Istilah | Arti |
| --- | --- |
| Pengepul | Pembeli hasil kebun, disebut juga toke atau tengkulak |
| Anggota | Orang yang menjual ke pengepul |
| Penggarap | Orang yang mengerjakan lahan milik orang lain |
| Pemilik lahan | Pemilik kebun, sering tinggal di kota lain |
| Bruto, tara, netto | Berat kotor, berat wadah atau kendaraan, berat bersih |
| Potongan | Pengurang berat, misalnya air atau karung |
| Sesi timbang | Satu kali buka timbang di satu tempat |
| Nota | Catatan satu setoran milik satu anggota |
| Garapan | Hubungan satu penggarap dengan satu lahan dalam satu masa |
| Capaian | Realita dibagi hasil wajar, dalam persen |

## Tugas dianggap selesai bila

- [ ] Semua "Selesai bila" pada tugas itu terpenuhi.
- [ ] Ada uji untuk alur utama dan setiap aturan uang, berat, atau akses yang disentuh.
- [ ] `flutter analyze` dan `flutter test` bersih.
- [ ] Layarnya tetap jalan dalam mode pesawat.
- [ ] Tidak ada teks layar yang ditulis langsung di widget.
