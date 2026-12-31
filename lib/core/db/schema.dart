import 'package:powersync/powersync.dart';

/// Common audit columns present on every table (excluding `id`, which
/// PowerSync adds automatically).
const List<Column> commonColumns = [
  Column.text('dibuat_pada'),
  Column.text('dibuat_oleh'),
  Column.text('kode_hp'),
];

Table _syncedTable(
  String name,
  List<Column> columns, {
  List<Index> indexes = const [],
}) {
  return Table(
    name,
    [...commonColumns, ...columns],
    indexes: indexes,
  );
}

Table _localTable(
  String name,
  List<Column> columns, {
  List<Index> indexes = const [],
}) {
  return Table.localOnly(
    name,
    [...commonColumns, ...columns],
    indexes: indexes,
  );
}

/// PowerSync schema for all Phase 1 tables matching `docs/skema-data.md`.
///
/// Note: SQL table and column names stay in Indonesian to match
/// `docs/skema-data.md` and Supabase/PowerSync sync rules.
final Schema appSchema = Schema([
  // ── Account and business ─────────────────────────────────────────────────
  _syncedTable('akun', const [
    Column.text('nama'),
    Column.text('nomor_wa'),
    Column.text('kontak_pemulihan'),
    Column.text('persetujuan_versi'),
    Column.text('persetujuan_pada'),
    Column.text('dihapus_pada'),
  ]),
  _syncedTable(
    'perangkat',
    const [
      Column.text('akun_id'),
      Column.text('token_kabar'),
      Column.text('nama_hp'),
      Column.text('terakhir_tersambung'),
      Column.text('dikeluarkan_pada'),
    ],
    indexes: [
      Index.ascending('perangkat_akun_id', ['akun_id']),
    ],
  ),
  _syncedTable(
    'bisnis',
    const [
      Column.text('nama'),
      Column.text('komoditas'),
      Column.text('pemilik_akun_id'),
      Column.integer('pembulatan_gram'),
      Column.integer('boleh_ubah_potongan'),
      Column.integer('batas_potongan_bp'),
      Column.integer('wajib_foto_di_atas_gram'),
    ],
    indexes: [
      Index.ascending('bisnis_pemilik_akun_id', ['pemilik_akun_id']),
    ],
  ),
  _syncedTable(
    'tempat',
    const [
      Column.text('bisnis_id'),
      Column.text('nama'),
      Column.integer('aktif'),
    ],
    indexes: [
      Index.ascending('tempat_bisnis_id', ['bisnis_id']),
    ],
  ),
  _syncedTable(
    'kualitas',
    const [
      Column.text('bisnis_id'),
      Column.text('nama'),
      Column.integer('aktif'),
    ],
    indexes: [
      Index.ascending('kualitas_bisnis_id', ['bisnis_id']),
    ],
  ),
  _syncedTable(
    'peran_pengguna',
    const [
      Column.text('bisnis_id'),
      Column.text('akun_id'),
      Column.text('peran'),
    ],
    indexes: [
      Index.ascending('peran_pengguna_bisnis_akun', ['bisnis_id', 'akun_id']),
    ],
  ),
  _syncedTable(
    'anggota',
    const [
      Column.text('bisnis_id'),
      Column.text('nama'),
      Column.text('julukan'),
      Column.text('nomor_wa'),
      Column.text('akun_id'),
      Column.text('status_undangan'),
      Column.text('keadaan_utang'),
      Column.text('ahli_waris'),
      Column.integer('aktif'),
    ],
    indexes: [
      Index.ascending('anggota_bisnis_id', ['bisnis_id']),
    ],
  ),
  _syncedTable(
    'undangan',
    const [
      Column.text('jenis'),
      Column.text('target_id'),
      Column.text('token_hash'),
      Column.text('kedaluwarsa_pada'),
      Column.text('diterima_pada'),
    ],
    indexes: [
      Index.ascending('undangan_target_id', ['target_id']),
    ],
  ),
  _syncedTable(
    'harga',
    const [
      Column.text('bisnis_id'),
      Column.text('tempat_id'),
      Column.text('kualitas_id'),
      Column.text('berlaku_dari'),
      Column.text('berlaku_sampai'),
      Column.integer('harga_per_kg'),
    ],
    indexes: [
      Index.ascending('harga_bisnis_kualitas', ['bisnis_id', 'kualitas_id']),
    ],
  ),
  _syncedTable(
    'aturan_potongan',
    const [
      Column.text('bisnis_id'),
      Column.text('tempat_id'),
      Column.text('kualitas_id'),
      Column.text('anggota_id'),
      Column.text('nama'),
      Column.text('cara'),
      Column.integer('nilai'),
      Column.text('berlaku_dari'),
      Column.text('berlaku_sampai'),
    ],
    indexes: [
      Index.ascending('aturan_potongan_bisnis_id', ['bisnis_id']),
    ],
  ),
  _syncedTable(
    'riwayat_perubahan',
    const [
      Column.text('bisnis_id'),
      Column.text('lahan_id'),
      Column.text('tabel'),
      Column.text('baris_id'),
      Column.text('kolom'),
      Column.text('nilai_lama'),
      Column.text('nilai_baru'),
      Column.text('alasan'),
    ],
    indexes: [
      Index.ascending('riwayat_tabel_baris', ['tabel', 'baris_id']),
    ],
  ),
  _syncedTable(
    'pemberitahuan',
    const [
      Column.text('akun_id'),
      Column.text('jenis'),
      Column.text('judul'),
      Column.text('isi'),
      Column.text('rute'),
      Column.text('dibaca_pada'),
    ],
    indexes: [
      Index.ascending('pemberitahuan_akun_id', ['akun_id']),
    ],
  ),

  // ── Weighing and receipts ────────────────────────────────────────────────
  _syncedTable(
    'sesi_timbang',
    const [
      Column.text('bisnis_id'),
      Column.text('tempat_id'),
      Column.text('tanggal'),
      Column.text('status'),
    ],
    indexes: [
      Index.ascending('sesi_timbang_bisnis_tanggal', ['bisnis_id', 'tanggal']),
    ],
  ),
  _syncedTable(
    'nota',
    const [
      Column.text('bisnis_id'),
      Column.text('sesi_id'),
      Column.text('anggota_id'),
      Column.text('nomor'),
      Column.text('status'),
      Column.integer('total_netto_gram'),
      Column.integer('penyesuaian'),
      Column.text('keterangan_penyesuaian'),
      Column.integer('total_nilai'),
      Column.text('nota_akar_id'),
      Column.text('mengoreksi_nota_id'),
      Column.text('alasan_koreksi'),
      Column.text('pengantar'),
      Column.text('dikunci_pada'),
    ],
    indexes: [
      Index.ascending('nota_sesi_id', ['sesi_id']),
      Index.ascending('nota_anggota_id', ['anggota_id']),
      Index.ascending('nota_akar_id', ['nota_akar_id']),
    ],
  ),
  _syncedTable(
    'timbangan',
    const [
      Column.text('bisnis_id'),
      Column.text('nota_id'),
      Column.integer('urutan'),
      Column.text('kualitas_id'),
      Column.integer('bruto_gram'),
      Column.integer('tara_gram'),
      Column.integer('jumlah_karung'),
      Column.integer('potongan_gram'),
      Column.integer('netto_gram'),
      Column.integer('harga_per_kg'),
      Column.text('alasan_harga'),
      Column.integer('nilai'),
      Column.text('foto_path'),
    ],
    indexes: [
      Index.ascending('timbangan_nota_id', ['nota_id']),
    ],
  ),
  _syncedTable(
    'potongan_timbangan',
    const [
      Column.text('bisnis_id'),
      Column.text('timbangan_id'),
      Column.text('nama'),
      Column.text('cara'),
      Column.integer('nilai'),
      Column.integer('hasil_gram'),
      Column.text('alasan_diubah'),
    ],
    indexes: [
      Index.ascending('potongan_timbangan_timbangan_id', ['timbangan_id']),
    ],
  ),
  _syncedTable(
    'tautan_nota',
    const [
      Column.text('bisnis_id'),
      Column.text('nota_id'),
      Column.text('token_hash'),
      Column.text('kedaluwarsa_pada'),
      Column.text('dimatikan_pada'),
    ],
    indexes: [
      Index.ascending('tautan_nota_nota_id', ['nota_id']),
    ],
  ),
  _syncedTable(
    'tanggapan_nota',
    const [
      Column.text('bisnis_id'),
      Column.text('nota_id'),
      Column.text('tanggapan'),
      Column.text('pesan'),
      Column.text('balasan'),
      Column.text('dibalas_pada'),
    ],
    indexes: [
      Index.ascending('tanggapan_nota_nota_id', ['nota_id']),
    ],
  ),

  // ── Plantation mode ──────────────────────────────────────────────────────
  _syncedTable(
    'lahan',
    const [
      Column.text('pemilik_akun_id'),
      Column.text('nama'),
      Column.text('komoditas'),
      Column.integer('luas_m2'),
      Column.integer('tahun_tanam'),
      Column.integer('sudah_menghasilkan'),
      Column.integer('batas_hari_kosong'),
      Column.integer('batas_hari_setor'),
      Column.text('status'),
      Column.text('istirahat_sampai'),
      Column.real('lat'),
      Column.real('lng'),
      Column.real('lat_kumpul'),
      Column.real('lng_kumpul'),
    ],
    indexes: [
      Index.ascending('lahan_pemilik_akun_id', ['pemilik_akun_id']),
    ],
  ),
  _syncedTable(
    'garapan',
    const [
      Column.text('lahan_id'),
      Column.text('penggarap_akun_id'),
      Column.text('nama_penggarap'),
      Column.integer('luas_m2'),
      Column.text('cara_upah'),
      Column.text('cara_bayar'),
      Column.integer('batas_kasbon'),
      Column.integer('batas_belanja_tanpa_izin'),
      Column.text('mulai'),
      Column.text('diajukan_berhenti_pada'),
      Column.text('berhenti'),
      Column.text('status'),
      Column.text('cara_berhenti'),
    ],
    indexes: [
      Index.ascending('garapan_lahan_id', ['lahan_id']),
      Index.ascending('garapan_penggarap_akun_id', ['penggarap_akun_id']),
    ],
  ),
  _syncedTable(
    'aturan_bagi',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.integer('bagian_pemilik_bp'),
      Column.text('berlaku_dari'),
      Column.text('disetujui_pemilik_pada'),
      Column.text('disetujui_penggarap_pada'),
      Column.text('cara_setuju_penggarap'),
      Column.text('foto_persetujuan_path'),
    ],
    indexes: [
      Index.ascending('aturan_bagi_garapan_id', ['garapan_id']),
    ],
  ),
  _syncedTable(
    'kode_lahan',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('kode'),
      Column.integer('aktif'),
      Column.text('dimatikan_pada'),
    ],
    indexes: [
      Index.ascending('kode_lahan_garapan_id', ['garapan_id']),
      Index.ascending('kode_lahan_kode', ['kode']),
    ],
  ),
  _syncedTable(
    'nota_luar',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('nama_pengepul'),
      Column.text('nomor_wa_pengepul'),
      Column.text('tanggal'),
      Column.integer('bruto_gram'),
      Column.integer('potongan_gram'),
      Column.integer('netto_gram'),
      Column.integer('harga_per_kg'),
      Column.integer('penyesuaian'),
      Column.text('keterangan_penyesuaian'),
      Column.integer('total_di_nota'),
      Column.text('foto_path'),
      Column.text('disetujui_penggarap_pada'),
      Column.text('alasan_mutu'),
      Column.text('kelompok_nota_id'),
      Column.integer('netto_nota_gram'),
      Column.text('foto_asal'),
      Column.text('foto_sha256'),
    ],
    indexes: [
      Index.ascending('nota_luar_lahan_garapan', ['lahan_id', 'garapan_id']),
    ],
  ),
  _syncedTable(
    'nota_lahan',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('nota_id'),
      Column.text('nota_luar_id'),
      Column.text('tanggal'),
      Column.text('nama_pengepul'),
      Column.integer('bruto_gram'),
      Column.integer('potongan_gram'),
      Column.integer('netto_gram'),
      Column.integer('kg_perkiraan'),
      Column.integer('harga_per_kg'),
      Column.integer('penyesuaian'),
      Column.text('keterangan_penyesuaian'),
      Column.integer('nilai'),
      Column.integer('bagian_pemilik'),
      Column.integer('bagian_penggarap'),
      Column.text('label_sumber'),
      Column.integer('pihak_sama'),
      Column.integer('dihubungkan_susulan'),
      Column.text('ganda_dari_id'),
      Column.text('uang_diterima_pada'),
      Column.text('alasan_mutu'),
      Column.text('foto_path'),
      Column.text('ditolak_penggarap_pada'),
      Column.text('dibatalkan_pada'),
    ],
    indexes: [
      Index.ascending('nota_lahan_lahan_tanggal', ['lahan_id', 'tanggal']),
      Index.ascending('nota_lahan_garapan_id', ['garapan_id']),
    ],
  ),
  _syncedTable(
    'pemeriksaan',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('nota_lahan_id'),
      Column.text('kabar_panen_id'),
      Column.text('biaya_kebun_id'),
      Column.text('cek_titik_id'),
      Column.text('jenis'),
      Column.text('pesan'),
      Column.text('dijelaskan_pada'),
      Column.text('penjelasan'),
      Column.text('penjelasan_ditolak_pada'),
      Column.text('alasan_ditolak'),
    ],
    indexes: [
      Index.ascending('pemeriksaan_lahan_garapan', ['lahan_id', 'garapan_id']),
    ],
  ),
  _syncedTable(
    'panen',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('waktu'),
      Column.text('foto_path'),
      Column.integer('berat_kebun_gram'),
      Column.text('foto_timbangan_path'),
      Column.integer('jumlah_satuan'),
      Column.real('lat'),
      Column.real('lng'),
      Column.integer('lokasi_tiruan'),
      Column.text('keadaan'),
      Column.text('alasan_belakangan'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('panen_lahan_garapan', ['lahan_id', 'garapan_id']),
    ],
  ),
  _syncedTable(
    'panen_nota',
    const [
      Column.text('lahan_id'),
      Column.text('panen_id'),
      Column.text('nota_lahan_id'),
      Column.integer('gram'),
    ],
    indexes: [
      Index.ascending('panen_nota_panen_id', ['panen_id']),
      Index.ascending('panen_nota_nota_lahan_id', ['nota_lahan_id']),
    ],
  ),
  _syncedTable(
    'patokan_hasil',
    const [
      Column.text('lahan_id'),
      Column.text('bulan'),
      Column.integer('wajar_gram'),
      Column.text('asal'),
      Column.text('alasan_rendah'),
      Column.text('foto_alasan_path'),
      Column.integer('alasan_diterima'),
    ],
    indexes: [
      Index.ascending('patokan_hasil_lahan_bulan', ['lahan_id', 'bulan']),
    ],
  ),
  _syncedTable(
    'jadwal_kebun',
    const [
      Column.text('lahan_id'),
      Column.text('pekerjaan'),
      Column.integer('jarak_hari'),
      Column.text('tanggal_berikutnya'),
      Column.integer('perkiraan_biaya'),
      Column.integer('aktif'),
    ],
    indexes: [
      Index.ascending('jadwal_kebun_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'kegiatan_kebun',
    const [
      Column.text('lahan_id'),
      Column.text('jadwal_id'),
      Column.text('pekerjaan'),
      Column.text('rencana'),
      Column.text('selesai'),
      Column.text('status'),
      Column.text('foto_path'),
      Column.real('lat'),
      Column.real('lng'),
      Column.integer('lokasi_tiruan'),
      Column.real('jumlah_pakai'),
      Column.text('satuan'),
      Column.text('alasan'),
    ],
    indexes: [
      Index.ascending('kegiatan_kebun_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'biaya_kebun',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('kegiatan_id'),
      Column.text('jenis'),
      Column.integer('jumlah'),
      Column.integer('porsi_pemilik_bp'),
      Column.text('dibayar_oleh'),
      Column.text('tanggal_bayar'),
      Column.text('tanggal_pakai'),
      Column.text('golongan'),
      Column.text('foto_path'),
      Column.text('foto_sha256'),
      Column.real('jumlah_beli'),
      Column.text('satuan'),
      Column.text('izin_pada'),
      Column.text('ditolak_pada'),
      Column.text('foto_terima_path'),
      Column.text('diterima_barang_pada'),
      Column.integer('jumlah_kerja'),
      Column.text('satuan_kerja'),
      Column.integer('harga_satuan'),
      Column.text('disetujui_pada'),
    ],
    indexes: [
      Index.ascending('biaya_kebun_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'tarif_kerja',
    const [
      Column.text('lahan_id'),
      Column.text('pekerjaan'),
      Column.text('satuan_kerja'),
      Column.integer('harga_satuan'),
      Column.text('berlaku_dari'),
      Column.text('disetujui_penggarap_pada'),
    ],
    indexes: [
      Index.ascending('tarif_kerja_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'pekerja_biaya',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('biaya_kebun_id'),
      Column.text('nama'),
      Column.integer('hari_kerja'),
    ],
    indexes: [
      Index.ascending('pekerja_biaya_biaya_kebun_id', ['biaya_kebun_id']),
    ],
  ),
  _syncedTable(
    'anggaran_kebun',
    const [
      Column.text('lahan_id'),
      Column.integer('tahun'),
      Column.text('jenis'),
      Column.integer('jumlah'),
    ],
    indexes: [
      Index.ascending('anggaran_kebun_lahan_tahun', ['lahan_id', 'tahun']),
    ],
  ),
  _syncedTable(
    'barang_kebun',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('nama'),
      Column.text('foto_path'),
      Column.text('keadaan'),
      Column.text('terakhir_dicek'),
      Column.text('pengganti_dari_id'),
      Column.text('biaya_kebun_id'),
      Column.text('kembali_pada'),
    ],
    indexes: [
      Index.ascending('barang_kebun_garapan_id', ['garapan_id']),
    ],
  ),
  _syncedTable(
    'alat_kebun',
    const [
      Column.text('lahan_id'),
      Column.text('jenis'),
      Column.text('nama'),
      Column.text('letak'),
      Column.text('terpasang_pada'),
      Column.text('diberitahukan_pada'),
      Column.text('kuota_habis_pada'),
      Column.text('terakhir_hidup'),
      Column.text('dilepas_pada'),
    ],
    indexes: [
      Index.ascending('alat_kebun_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'kejadian_alat',
    const [
      Column.text('lahan_id'),
      Column.text('alat_id'),
      Column.text('waktu'),
      Column.text('jenis'),
      Column.text('foto_path'),
      Column.text('catatan'),
      Column.text('panen_id'),
      Column.text('nota_lahan_id'),
      Column.text('selesai_pada'),
    ],
    indexes: [
      Index.ascending('kejadian_alat_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'titik_kebun',
    const [
      Column.text('lahan_id'),
      Column.integer('nomor'),
      Column.real('lat'),
      Column.real('lng'),
      Column.integer('aktif'),
    ],
    indexes: [
      Index.ascending('titik_kebun_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'cek_titik',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('titik_id'),
      Column.text('kegiatan_id'),
      Column.text('diminta_pada'),
      Column.text('batas_pada'),
      Column.text('waktu'),
      Column.text('foto_path'),
      Column.real('lat'),
      Column.real('lng'),
      Column.integer('lokasi_tiruan'),
      Column.text('alasan'),
    ],
    indexes: [
      Index.ascending('cek_titik_garapan_id', ['garapan_id']),
    ],
  ),
  _syncedTable(
    'acuan_harga',
    const [
      Column.text('lahan_id'),
      Column.text('tanggal'),
      Column.integer('harga_per_kg'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('acuan_harga_lahan_tanggal', ['lahan_id', 'tanggal']),
    ],
  ),
  _syncedTable(
    'rekening_pemilik',
    const [
      Column.text('lahan_id'),
      Column.text('bank'),
      Column.text('nomor'),
      Column.text('atas_nama'),
    ],
    indexes: [
      Index.ascending('rekening_pemilik_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'cek_lapangan',
    const [
      Column.text('lahan_id'),
      Column.text('nota_lahan_id'),
      Column.text('jenis'),
      Column.text('dipilih_pada'),
      Column.text('dikerjakan_pada'),
      Column.text('hasil'),
      Column.text('foto_path'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('cek_lapangan_lahan_id', ['lahan_id']),
    ],
  ),
  _syncedTable(
    'kabar_panen',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('minggu'),
      Column.text('alasan'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('kabar_panen_garapan_minggu', ['garapan_id', 'minggu']),
    ],
  ),
  _syncedTable(
    'aturan_bonus',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('berlaku_dari'),
      Column.integer('bonus_maks'),
    ],
    indexes: [
      Index.ascending('aturan_bonus_garapan_id', ['garapan_id']),
    ],
  ),
  _syncedTable(
    'pengecualian_poin',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('kebiasaan'),
      Column.text('tabel'),
      Column.text('baris_id'),
      Column.text('alasan'),
      Column.text('diterima_pada'),
      Column.text('ditolak_pada'),
    ],
    indexes: [
      Index.ascending('pengecualian_poin_garapan_id', ['garapan_id']),
    ],
  ),
  _syncedTable(
    'poin_bulanan',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('bulan'),
      Column.text('rincian_json'),
      Column.integer('nilai'),
      Column.integer('bonus_maks'),
      Column.integer('bonus'),
      Column.text('status'),
      Column.text('biaya_kebun_id'),
      Column.text('alasan'),
    ],
    indexes: [
      Index.ascending('poin_bulanan_garapan_bulan', ['garapan_id', 'bulan']),
    ],
  ),
  _syncedTable(
    'penyelesaian',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.integer('sisa_bagian'),
      Column.integer('penggantian'),
      Column.integer('pinjaman'),
      Column.integer('potong_pinjaman'),
      Column.integer('dibayar_pemilik'),
      Column.text('disetujui_pemilik_pada'),
      Column.text('disetujui_penggarap_pada'),
      Column.text('cara_setuju_pemilik'),
      Column.text('cara_setuju_penggarap'),
      Column.text('wakil_penyetuju'),
      Column.text('foto_persetujuan_path'),
      Column.text('keberatan'),
    ],
    indexes: [
      Index.ascending('penyelesaian_garapan_id', ['garapan_id']),
    ],
  ),

  // ── Ledger and money ─────────────────────────────────────────────────────
  _syncedTable(
    'buku_kas',
    const [
      Column.text('buku'),
      Column.text('bisnis_id'),
      Column.text('anggota_id'),
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('jenis'),
      Column.integer('jumlah'),
      Column.integer('efek_panen'),
      Column.integer('efek_utang'),
      Column.integer('efek_bagian'),
      Column.integer('efek_ganti'),
      Column.integer('efek_pinjam'),
      Column.text('nota_akar_id'),
      Column.text('nota_lahan_id'),
      Column.text('sumber'),
      Column.text('membalik_id'),
      Column.text('kelompok_bayar_id'),
      Column.text('kasbon_id'),
      Column.text('setoran_id'),
      Column.text('jatuh_tempo'),
      Column.text('foto_path'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('buku_kas_bisnis_anggota', ['bisnis_id', 'anggota_id']),
      Index.ascending('buku_kas_lahan_garapan', ['lahan_id', 'garapan_id']),
      Index.ascending('buku_kas_nota_akar_id', ['nota_akar_id']),
      Index.ascending('buku_kas_membalik_id', ['membalik_id']),
      Index.ascending('buku_kas_nota_lahan_id', ['nota_lahan_id']),
      Index.ascending('buku_kas_kelompok_bayar_id', ['kelompok_bayar_id']),
      Index.ascending('buku_kas_kasbon_id', ['kasbon_id']),
      Index.ascending('buku_kas_setoran_id', ['setoran_id']),
    ],
  ),
  _syncedTable(
    'kasbon',
    const [
      Column.text('pihak'),
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('bisnis_id'),
      Column.text('anggota_id'),
      Column.text('diajukan_oleh'),
      Column.integer('saldo_awal'),
      Column.integer('jumlah_diminta'),
      Column.integer('jumlah_disetujui'),
      Column.text('keperluan'),
      Column.integer('cicilan'),
      Column.text('jatuh_tempo'),
      Column.text('status'),
      Column.text('dijawab_pada'),
      Column.text('alasan_jawaban'),
      Column.text('diserahkan_pada'),
      Column.text('diterima_pada'),
      Column.text('bukti_path'),
      Column.text('cara_setuju'),
    ],
    indexes: [
      Index.ascending('kasbon_lahan_garapan', ['lahan_id', 'garapan_id']),
      Index.ascending('kasbon_bisnis_anggota', ['bisnis_id', 'anggota_id']),
    ],
  ),
  _syncedTable(
    'foto_kesepakatan',
    const [
      Column.text('kasbon_id'),
      Column.text('buku_kas_id'),
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('bisnis_id'),
      Column.text('anggota_id'),
      Column.text('foto_path'),
      Column.text('foto_asal'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('foto_kesepakatan_kasbon_id', ['kasbon_id']),
      Index.ascending('foto_kesepakatan_buku_kas_id', ['buku_kas_id']),
    ],
  ),
  _syncedTable(
    'setoran',
    const [
      Column.text('lahan_id'),
      Column.text('garapan_id'),
      Column.text('pengirim'),
      Column.integer('jumlah'),
      Column.integer('untuk_pinjaman'),
      Column.text('bukti_path'),
      Column.text('cara'),
      Column.text('status'),
      Column.text('dikonfirmasi_pada'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('setoran_lahan_garapan', ['lahan_id', 'garapan_id']),
    ],
  ),
  _syncedTable(
    'setoran_nota',
    const [
      Column.text('lahan_id'),
      Column.text('setoran_id'),
      Column.text('nota_lahan_id'),
      Column.integer('jumlah'),
    ],
    indexes: [
      Index.ascending('setoran_nota_setoran_id', ['setoran_id']),
      Index.ascending('setoran_nota_nota_lahan_id', ['nota_lahan_id']),
    ],
  ),

  // ── Factory sales and business expenses (Phase 2, UC-27) ─────────────────
  _syncedTable(
    'penjualan',
    const [
      Column.text('bisnis_id'),
      Column.text('pabrik'),
      Column.text('tanggal'),
      Column.integer('diterima_pabrik_gram'),
      Column.integer('harga_jual_per_kg'),
      Column.integer('nilai_jual'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('penjualan_bisnis_tanggal', ['bisnis_id', 'tanggal']),
    ],
  ),
  _syncedTable(
    'penjualan_sesi',
    const [
      Column.text('bisnis_id'),
      Column.text('penjualan_id'),
      Column.text('sesi_id'),
      Column.integer('gram_dijual'),
    ],
    indexes: [
      Index.ascending('penjualan_sesi_penjualan', ['penjualan_id']),
      Index.ascending('penjualan_sesi_sesi', ['sesi_id']),
    ],
  ),
  _syncedTable(
    'biaya_usaha',
    const [
      Column.text('bisnis_id'),
      Column.text('penjualan_id'),
      Column.text('jenis'),
      Column.integer('jumlah'),
      Column.text('tanggal'),
      Column.text('catatan'),
    ],
    indexes: [
      Index.ascending('biaya_usaha_bisnis_penjualan', [
        'bisnis_id',
        'penjualan_id',
      ]),
    ],
  ),

  // ── Device-only tables ───────────────────────────────────────────────────
  _localTable(
    'kiriman_ditolak',
    const [
      Column.text('tabel'),
      Column.text('baris_id'),
      Column.text('isi_json'),
      Column.text('alasan'),
      Column.text('ditolak_pada'),
      Column.text('selesai_pada'),
    ],
  ),
  _localTable(
    'antrean_foto',
    const [
      Column.text('tabel'),
      Column.text('baris_id'),
      Column.text('path_hp'),
      Column.text('path_server'),
      Column.integer('percobaan'),
      Column.text('terkirim_pada'),
    ],
  ),
]);
