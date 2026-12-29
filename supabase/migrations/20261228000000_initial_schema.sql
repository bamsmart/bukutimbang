-- BukuTimbang: Initial Phase 1 Supabase schema migration
-- Source of truth: docs/skema-data.md
-- Default security posture: Row Level Security enabled on every table with NO
-- policies yet (deny all access for anon and authenticated roles by default).

-- ── Account and business ───────────────────────────────────────────────────

CREATE TABLE public.akun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  nama text NOT NULL,
  nomor_wa text,
  kontak_pemulihan text,
  persetujuan_versi text,
  persetujuan_pada timestamptz,
  dihapus_pada timestamptz
);
ALTER TABLE public.akun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.perangkat (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  akun_id uuid NOT NULL,
  token_kabar text,
  nama_hp text,
  terakhir_tersambung timestamptz,
  dikeluarkan_pada timestamptz
);
ALTER TABLE public.perangkat ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.bisnis (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  nama text NOT NULL,
  komoditas text NOT NULL,
  pemilik_akun_id uuid NOT NULL,
  pembulatan_gram integer NOT NULL DEFAULT 0,
  boleh_ubah_potongan smallint NOT NULL DEFAULT 0,
  batas_potongan_bp integer,
  wajib_foto_di_atas_gram bigint
);
ALTER TABLE public.bisnis ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.tempat (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  nama text NOT NULL,
  aktif smallint NOT NULL DEFAULT 1
);
ALTER TABLE public.tempat ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.kualitas (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  nama text NOT NULL,
  aktif smallint NOT NULL DEFAULT 1
);
ALTER TABLE public.kualitas ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.peran_pengguna (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  akun_id uuid NOT NULL,
  peran text NOT NULL
);
ALTER TABLE public.peran_pengguna ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.anggota (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  nama text NOT NULL,
  julukan text,
  nomor_wa text,
  akun_id uuid,
  status_undangan text NOT NULL,
  keadaan_utang text NOT NULL,
  ahli_waris text,
  aktif smallint NOT NULL DEFAULT 1
);
ALTER TABLE public.anggota ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.undangan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  jenis text NOT NULL,
  target_id uuid NOT NULL,
  token_hash text NOT NULL,
  kedaluwarsa_pada timestamptz NOT NULL,
  diterima_pada timestamptz
);
ALTER TABLE public.undangan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.harga (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  tempat_id uuid,
  kualitas_id uuid NOT NULL,
  berlaku_dari text NOT NULL,
  berlaku_sampai text NOT NULL,
  harga_per_kg bigint NOT NULL
);
ALTER TABLE public.harga ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.aturan_potongan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  tempat_id uuid,
  kualitas_id uuid,
  anggota_id uuid,
  nama text NOT NULL,
  cara text NOT NULL,
  nilai bigint NOT NULL,
  berlaku_dari text NOT NULL,
  berlaku_sampai text
);
ALTER TABLE public.aturan_potongan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.riwayat_perubahan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid,
  lahan_id uuid,
  tabel text NOT NULL,
  baris_id uuid NOT NULL,
  kolom text NOT NULL,
  nilai_lama text,
  nilai_baru text,
  alasan text
);
ALTER TABLE public.riwayat_perubahan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.pemberitahuan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  akun_id uuid NOT NULL,
  jenis text NOT NULL,
  judul text NOT NULL,
  isi text NOT NULL,
  rute text NOT NULL,
  dibaca_pada timestamptz
);
ALTER TABLE public.pemberitahuan ENABLE ROW LEVEL SECURITY;

-- ── Weighing and receipts ──────────────────────────────────────────────────

CREATE TABLE public.sesi_timbang (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  tempat_id uuid NOT NULL,
  tanggal text NOT NULL,
  status text NOT NULL
);
ALTER TABLE public.sesi_timbang ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.nota (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  sesi_id uuid NOT NULL,
  anggota_id uuid NOT NULL,
  nomor text NOT NULL,
  status text NOT NULL,
  total_netto_gram bigint NOT NULL,
  penyesuaian bigint NOT NULL DEFAULT 0,
  keterangan_penyesuaian text,
  total_nilai bigint,
  nota_akar_id uuid NOT NULL,
  mengoreksi_nota_id uuid,
  alasan_koreksi text,
  pengantar text,
  dikunci_pada timestamptz
);
ALTER TABLE public.nota ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.timbangan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  nota_id uuid NOT NULL,
  urutan integer NOT NULL,
  kualitas_id uuid NOT NULL,
  bruto_gram bigint NOT NULL,
  tara_gram bigint NOT NULL DEFAULT 0,
  jumlah_karung integer NOT NULL DEFAULT 0,
  potongan_gram bigint NOT NULL DEFAULT 0,
  netto_gram bigint NOT NULL,
  harga_per_kg bigint,
  alasan_harga text,
  nilai bigint,
  foto_path text
);
ALTER TABLE public.timbangan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.potongan_timbangan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  timbangan_id uuid NOT NULL,
  nama text NOT NULL,
  cara text NOT NULL,
  nilai bigint NOT NULL,
  hasil_gram bigint NOT NULL,
  alasan_diubah text
);
ALTER TABLE public.potongan_timbangan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.tautan_nota (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  nota_id uuid NOT NULL,
  token_hash text NOT NULL,
  kedaluwarsa_pada timestamptz NOT NULL,
  dimatikan_pada timestamptz
);
ALTER TABLE public.tautan_nota ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.tanggapan_nota (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  nota_id uuid NOT NULL,
  tanggapan text NOT NULL,
  pesan text,
  balasan text,
  dibalas_pada timestamptz
);
ALTER TABLE public.tanggapan_nota ENABLE ROW LEVEL SECURITY;

-- ── Plantation mode ────────────────────────────────────────────────────────

CREATE TABLE public.lahan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  pemilik_akun_id uuid NOT NULL,
  nama text NOT NULL,
  komoditas text NOT NULL,
  luas_m2 integer NOT NULL,
  tahun_tanam integer,
  sudah_menghasilkan smallint NOT NULL DEFAULT 1,
  batas_hari_kosong integer NOT NULL,
  batas_hari_setor integer NOT NULL,
  status text NOT NULL,
  istirahat_sampai text,
  lat double precision,
  lng double precision,
  lat_kumpul double precision,
  lng_kumpul double precision
);
ALTER TABLE public.lahan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.garapan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  penggarap_akun_id uuid,
  nama_penggarap text NOT NULL,
  luas_m2 integer,
  cara_upah text NOT NULL,
  cara_bayar text NOT NULL,
  batas_kasbon bigint,
  mulai text NOT NULL,
  diajukan_berhenti_pada timestamptz,
  berhenti text,
  status text NOT NULL,
  cara_berhenti text
);
ALTER TABLE public.garapan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.aturan_bagi (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  bagian_pemilik_bp integer NOT NULL,
  berlaku_dari text NOT NULL,
  disetujui_pemilik_pada timestamptz,
  disetujui_penggarap_pada timestamptz,
  cara_setuju_penggarap text,
  foto_persetujuan_path text
);
ALTER TABLE public.aturan_bagi ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.kode_lahan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  kode text NOT NULL,
  aktif smallint NOT NULL DEFAULT 1,
  dimatikan_pada timestamptz
);
ALTER TABLE public.kode_lahan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.nota_luar (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  nama_pengepul text NOT NULL,
  nomor_wa_pengepul text,
  tanggal text NOT NULL,
  bruto_gram bigint,
  potongan_gram bigint,
  netto_gram bigint NOT NULL,
  harga_per_kg bigint,
  penyesuaian bigint NOT NULL DEFAULT 0,
  keterangan_penyesuaian text,
  total_di_nota bigint,
  foto_path text,
  disetujui_penggarap_pada timestamptz,
  alasan_mutu text,
  kelompok_nota_id uuid,
  netto_nota_gram bigint,
  foto_asal text,
  foto_sha256 text
);
ALTER TABLE public.nota_luar ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.nota_lahan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  nota_id uuid,
  nota_luar_id uuid,
  tanggal text NOT NULL,
  nama_pengepul text NOT NULL,
  bruto_gram bigint,
  potongan_gram bigint,
  netto_gram bigint NOT NULL,
  kg_perkiraan smallint NOT NULL DEFAULT 0,
  harga_per_kg bigint,
  penyesuaian bigint NOT NULL DEFAULT 0,
  keterangan_penyesuaian text,
  nilai bigint,
  bagian_pemilik bigint,
  bagian_penggarap bigint,
  label_sumber text NOT NULL,
  pihak_sama smallint NOT NULL DEFAULT 0,
  dihubungkan_susulan smallint NOT NULL DEFAULT 0,
  ganda_dari_id uuid,
  uang_diterima_pada timestamptz,
  alasan_mutu text,
  foto_path text,
  ditolak_penggarap_pada timestamptz,
  dibatalkan_pada timestamptz
);
ALTER TABLE public.nota_lahan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.pemeriksaan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  nota_lahan_id uuid,
  kabar_panen_id uuid,
  jenis text NOT NULL,
  pesan text NOT NULL,
  dijelaskan_pada timestamptz,
  penjelasan text,
  penjelasan_ditolak_pada timestamptz,
  alasan_ditolak text
);
ALTER TABLE public.pemeriksaan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.panen (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  waktu timestamptz NOT NULL,
  foto_path text,
  berat_kebun_gram bigint,
  jumlah_satuan integer,
  lat double precision,
  lng double precision,
  lokasi_tiruan smallint NOT NULL DEFAULT 0,
  keadaan text NOT NULL,
  alasan_belakangan text,
  catatan text
);
ALTER TABLE public.panen ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.panen_nota (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  panen_id uuid NOT NULL,
  nota_lahan_id uuid NOT NULL,
  gram bigint NOT NULL
);
ALTER TABLE public.panen_nota ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.patokan_hasil (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  bulan text NOT NULL,
  wajar_gram bigint,
  asal text NOT NULL,
  alasan_rendah text,
  foto_alasan_path text,
  alasan_diterima smallint NOT NULL DEFAULT 0
);
ALTER TABLE public.patokan_hasil ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.jadwal_kebun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  pekerjaan text NOT NULL,
  jarak_hari integer NOT NULL,
  tanggal_berikutnya text NOT NULL,
  perkiraan_biaya bigint,
  aktif smallint NOT NULL DEFAULT 1
);
ALTER TABLE public.jadwal_kebun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.kegiatan_kebun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  jadwal_id uuid,
  pekerjaan text NOT NULL,
  rencana text NOT NULL,
  selesai text,
  status text NOT NULL,
  foto_path text,
  lat double precision,
  lng double precision,
  lokasi_tiruan smallint NOT NULL DEFAULT 0,
  jumlah_pakai double precision,
  satuan text,
  alasan text
);
ALTER TABLE public.kegiatan_kebun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.biaya_kebun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid,
  kegiatan_id uuid,
  jenis text NOT NULL,
  jumlah bigint NOT NULL,
  porsi_pemilik_bp integer NOT NULL,
  dibayar_oleh text NOT NULL,
  tanggal_bayar text NOT NULL,
  tanggal_pakai text,
  golongan text NOT NULL,
  foto_path text,
  foto_sha256 text,
  jumlah_beli double precision,
  satuan text,
  disetujui_pada timestamptz
);
ALTER TABLE public.biaya_kebun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.anggaran_kebun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  tahun integer NOT NULL,
  jenis text NOT NULL,
  jumlah bigint NOT NULL
);
ALTER TABLE public.anggaran_kebun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.barang_kebun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  nama text NOT NULL,
  kembali_pada timestamptz
);
ALTER TABLE public.barang_kebun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.acuan_harga (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  tanggal text NOT NULL,
  harga_per_kg bigint NOT NULL,
  catatan text
);
ALTER TABLE public.acuan_harga ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.rekening_pemilik (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  bank text NOT NULL,
  nomor text NOT NULL,
  atas_nama text NOT NULL
);
ALTER TABLE public.rekening_pemilik ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.cek_lapangan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  nota_lahan_id uuid,
  jenis text NOT NULL,
  dipilih_pada timestamptz NOT NULL,
  dikerjakan_pada timestamptz,
  hasil text,
  foto_path text,
  catatan text
);
ALTER TABLE public.cek_lapangan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.kabar_panen (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  minggu text NOT NULL,
  alasan text NOT NULL,
  catatan text
);
ALTER TABLE public.kabar_panen ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.aturan_bonus (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  berlaku_dari text NOT NULL,
  bonus_maks bigint NOT NULL
);
ALTER TABLE public.aturan_bonus ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.pengecualian_poin (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  kebiasaan text NOT NULL,
  tabel text NOT NULL,
  baris_id uuid NOT NULL,
  alasan text NOT NULL,
  diterima_pada timestamptz,
  ditolak_pada timestamptz
);
ALTER TABLE public.pengecualian_poin ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.poin_bulanan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  bulan text NOT NULL,
  rincian_json text NOT NULL,
  nilai integer,
  bonus_maks bigint NOT NULL,
  bonus bigint NOT NULL,
  status text NOT NULL,
  biaya_kebun_id uuid,
  alasan text
);
ALTER TABLE public.poin_bulanan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.penyelesaian (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  sisa_bagian bigint NOT NULL,
  penggantian bigint NOT NULL,
  pinjaman bigint NOT NULL,
  potong_pinjaman bigint NOT NULL,
  dibayar_pemilik bigint NOT NULL,
  disetujui_pemilik_pada timestamptz,
  disetujui_penggarap_pada timestamptz,
  cara_setuju_pemilik text,
  cara_setuju_penggarap text,
  wakil_penyetuju text,
  foto_persetujuan_path text,
  keberatan text
);
ALTER TABLE public.penyelesaian ENABLE ROW LEVEL SECURITY;

-- ── Ledger and money ───────────────────────────────────────────────────────

CREATE TABLE public.buku_kas (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  buku text NOT NULL,
  bisnis_id uuid,
  anggota_id uuid,
  lahan_id uuid,
  garapan_id uuid,
  jenis text NOT NULL,
  jumlah bigint NOT NULL CHECK (jumlah > 0),
  efek_panen bigint NOT NULL DEFAULT 0,
  efek_utang bigint NOT NULL DEFAULT 0,
  efek_bagian bigint NOT NULL DEFAULT 0,
  efek_ganti bigint NOT NULL DEFAULT 0,
  efek_pinjam bigint NOT NULL DEFAULT 0,
  nota_akar_id uuid,
  nota_lahan_id uuid,
  sumber text NOT NULL,
  membalik_id uuid,
  kelompok_bayar_id uuid,
  kasbon_id uuid,
  setoran_id uuid,
  jatuh_tempo text,
  foto_path text,
  catatan text
);
ALTER TABLE public.buku_kas ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.kasbon (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  pihak text NOT NULL,
  lahan_id uuid,
  garapan_id uuid,
  bisnis_id uuid,
  anggota_id uuid,
  diajukan_oleh text NOT NULL,
  saldo_awal smallint NOT NULL DEFAULT 0,
  jumlah_diminta bigint NOT NULL,
  jumlah_disetujui bigint,
  keperluan text,
  cicilan bigint,
  jatuh_tempo text,
  status text NOT NULL,
  dijawab_pada timestamptz,
  alasan_jawaban text,
  diserahkan_pada timestamptz,
  diterima_pada timestamptz,
  bukti_path text,
  cara_setuju text NOT NULL
);
ALTER TABLE public.kasbon ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.foto_kesepakatan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  kasbon_id uuid,
  buku_kas_id uuid,
  lahan_id uuid,
  garapan_id uuid,
  bisnis_id uuid,
  anggota_id uuid,
  foto_path text NOT NULL,
  foto_asal text NOT NULL,
  catatan text
);
ALTER TABLE public.foto_kesepakatan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.setoran (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  pengirim text NOT NULL,
  jumlah bigint NOT NULL,
  untuk_pinjaman bigint NOT NULL DEFAULT 0,
  bukti_path text,
  cara text NOT NULL,
  status text NOT NULL,
  dikonfirmasi_pada timestamptz,
  catatan text
);
ALTER TABLE public.setoran ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.setoran_nota (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  setoran_id uuid NOT NULL,
  nota_lahan_id uuid NOT NULL,
  jumlah bigint NOT NULL
);
ALTER TABLE public.setoran_nota ENABLE ROW LEVEL SECURITY;
