-- UC-02-T5, UC-04-T5, UC-05-T6, UC-06-T4, UC-07-T6, UC-08-T8, UC-24-T4.
-- Akun: 1 pengepul A, 2 pengepul B, 3 petugas A, 4 pemilik lahan, 5 penggarap, 6 penggarap pengganti.
-- Baris contoh untuk bisnis p_n (1 = A, 2 = B). Id: p_n * 100 + nomor.
CREATE FUNCTION uji.isi_bisnis(p_n int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE i int := p_n * 100; b uuid := uji.u(p_n * 100); nm text := ' bisnis ' || p_n;
BEGIN
  PERFORM uji.boleh(uji.kirim('bisnis', b, jsonb_build_object('nama', 'B', 'komoditas', 'karet', 'pemilik_akun_id', auth.uid(), 'pembulatan_gram', 0, 'boleh_ubah_potongan', 0)), 'buat' || nm);
  PERFORM uji.boleh(uji.kirim('tempat', uji.u(i + 1), jsonb_build_object('bisnis_id', b, 'nama', 'T', 'aktif', 1)), 'tempat' || nm);
  PERFORM uji.boleh(uji.kirim('kualitas', uji.u(i + 2), jsonb_build_object('bisnis_id', b, 'nama', 'K', 'aktif', 1)), 'kualitas' || nm);
  PERFORM uji.boleh(uji.kirim('anggota', uji.u(i + 3), jsonb_build_object('bisnis_id', b, 'nama', 'M', 'status_undangan', 'diundang', 'keadaan_utang', 'normal', 'aktif', 1)), 'anggota' || nm);
  PERFORM uji.boleh(uji.kirim('undangan', uji.u(i + 4), jsonb_build_object('jenis', 'anggota', 'target_id', uji.u(i + 3), 'token_hash', 'h' || p_n, 'kedaluwarsa_pada', now() + interval '7 days')), 'undangan' || nm);
  PERFORM uji.boleh(uji.kirim('harga', uji.u(i + 5), jsonb_build_object('bisnis_id', b, 'kualitas_id', uji.u(i + 2), 'berlaku_dari', '2026-01-01', 'berlaku_sampai', '2026-12-31', 'harga_per_kg', 10000)), 'harga' || nm);
  PERFORM uji.boleh(uji.kirim('aturan_potongan', uji.u(i + 6), jsonb_build_object('bisnis_id', b, 'nama', 'Air', 'cara', 'persen', 'nilai', 500, 'berlaku_dari', '2026-01-01')), 'potongan' || nm);
  PERFORM uji.boleh(uji.kirim('sesi_timbang', uji.u(i + 7), jsonb_build_object('bisnis_id', b, 'tempat_id', uji.u(i + 1), 'tanggal', '2026-06-01', 'status', 'buka')), 'sesi' || nm);
  PERFORM uji.boleh(uji.kirim('nota', uji.u(i + 8), jsonb_build_object('bisnis_id', b, 'sesi_id', uji.u(i + 7), 'anggota_id', uji.u(i + 3), 'nomor', 'N' || p_n, 'status', 'draf', 'total_netto_gram', 10000, 'penyesuaian', 0, 'nota_akar_id', uji.u(i + 8))), 'nota' || nm);
  PERFORM uji.boleh(uji.kirim('timbangan', uji.u(i + 9), jsonb_build_object('bisnis_id', b, 'nota_id', uji.u(i + 8), 'urutan', 1, 'kualitas_id', uji.u(i + 2), 'bruto_gram', 10000, 'tara_gram', 0, 'jumlah_karung', 0, 'potongan_gram', 0, 'netto_gram', 10000)), 'timbangan' || nm);
  PERFORM uji.boleh(uji.kirim('buku_kas', uji.u(i + 10), jsonb_build_object('buku', 'pengepul_anggota', 'bisnis_id', b, 'anggota_id', uji.u(i + 3), 'jenis', 'utang_baru', 'jumlah', 5000,
    'efek_panen', 0, 'efek_utang', 5000, 'efek_bagian', 0, 'efek_ganti', 0, 'efek_pinjam', 0, 'sumber', 'tunai')), 'buku kas' || nm);
END $$;
GRANT EXECUTE ON FUNCTION uji.isi_bisnis(int) TO authenticated;

SELECT uji.sebagai(uji.u(a), 'HP' || a), uji.boleh(uji.kirim('perangkat', uji.u(a + 10), jsonb_build_object('akun_id', uji.u(a), 'terakhir_tersambung', now())), 'HP akun ' || a)
FROM generate_series(1, 6) a;

SELECT uji.sebagai(uji.u(1), 'HP1');
SELECT uji.isi_bisnis(1);
SELECT uji.boleh(uji.kirim('peran_pengguna', uji.u(150), jsonb_build_object('bisnis_id', uji.u(100), 'akun_id', uji.u(3), 'peran', 'petugas')), 'A menambah petugas');
SELECT uji.sebagai(uji.u(2), 'HP2');
SELECT uji.isi_bisnis(2);

-- Bisnis lain tidak terbaca dan tidak bisa diubah.
SELECT uji.jumlah(format('SELECT 1 FROM %I WHERE %s', t, CASE t WHEN 'bisnis' THEN 'pemilik_akun_id <> auth.uid()' ELSE format('bisnis_id <> %L', uji.u(200)) END), 0, 'B tidak membaca ' || t || ' milik A'),
       uji.jumlah(format('SELECT 1 FROM %I', t), 1, 'B membaca ' || t || ' miliknya'),
       uji.ditolak(format('UPDATE %I SET kode_hp = ''HP2'' WHERE id = %L', t, uji.u(n)), 'B tidak bisa mengubah ' || t || ' milik A')
FROM (VALUES ('bisnis', 100), ('tempat', 101), ('kualitas', 102), ('anggota', 103), ('harga', 105), ('aturan_potongan', 106), ('sesi_timbang', 107), ('nota', 108), ('timbangan', 109), ('buku_kas', 110)) v(t, n);
SELECT uji.jumlah('SELECT 1 FROM undangan', 1, 'B hanya membaca undangannya sendiri');
SELECT uji.ditolak(uji.kirim('harga', uji.u(290), jsonb_build_object('bisnis_id', uji.u(100), 'kualitas_id', uji.u(102), 'berlaku_dari', '2026-01-01', 'berlaku_sampai', '2026-12-31', 'harga_per_kg', 1)), 'B tidak bisa menulis harga A');
SELECT uji.ditolak(uji.kirim('aturan_potongan', uji.u(291), jsonb_build_object('bisnis_id', uji.u(100), 'nama', 'x', 'cara', 'persen', 'nilai', 1, 'berlaku_dari', '2026-01-01')), 'B tidak bisa menulis potongan A');
SELECT uji.ditolak(uji.kirim('nota', uji.u(292), jsonb_build_object('bisnis_id', uji.u(100), 'sesi_id', uji.u(107), 'anggota_id', uji.u(103), 'nomor', 'x', 'status', 'draf', 'total_netto_gram', 1, 'nota_akar_id', uji.u(292))), 'B tidak bisa membuat nota A');

-- Petugas boleh menimbang, tetapi tidak mengatur harga, potongan, atau petugas.
SELECT uji.sebagai(uji.u(3), 'HP3');
SELECT uji.jumlah('SELECT 1 FROM harga', 1, 'petugas membaca harga bisnisnya');
SELECT uji.ditolak(uji.kirim('harga', uji.u(190), jsonb_build_object('bisnis_id', uji.u(100), 'kualitas_id', uji.u(102), 'berlaku_dari', '2026-01-01', 'berlaku_sampai', '2026-12-31', 'harga_per_kg', 1)), 'petugas tidak bisa menulis harga');
SELECT uji.ditolak('UPDATE harga SET harga_per_kg = 1', 'petugas tidak bisa mengubah harga');
SELECT uji.ditolak(uji.kirim('aturan_potongan', uji.u(191), jsonb_build_object('bisnis_id', uji.u(100), 'nama', 'x', 'cara', 'persen', 'nilai', 1, 'berlaku_dari', '2026-01-01')), 'petugas tidak bisa menulis potongan');
SELECT uji.ditolak('UPDATE aturan_potongan SET nilai = 1', 'petugas tidak bisa mengubah potongan');
SELECT uji.ditolak(uji.kirim('peran_pengguna', uji.u(192), jsonb_build_object('bisnis_id', uji.u(200), 'akun_id', uji.u(3), 'peran', 'petugas')), 'petugas tidak bisa mengangkat diri di bisnis lain');
SELECT uji.boleh(uji.kirim('nota', uji.u(193), jsonb_build_object('bisnis_id', uji.u(100), 'sesi_id', uji.u(107), 'anggota_id', uji.u(103), 'nomor', 'P1', 'status', 'draf', 'total_netto_gram', 1, 'penyesuaian', 0, 'nota_akar_id', uji.u(193))), 'petugas membuat nota');

-- UC-26: 8 hari tanpa sinyal, lalu tersambung lagi. Penanda dikirim lebih dulu.
SELECT uji.server();
UPDATE perangkat SET terakhir_tersambung = now() - interval '8 days' WHERE id = uji.u(13);
SELECT uji.sebagai(uji.u(3), 'HP3');
SELECT uji.ditolak(uji.kirim('nota', uji.u(194), jsonb_build_object('bisnis_id', uji.u(100), 'sesi_id', uji.u(107), 'anggota_id', uji.u(103), 'nomor', 'P2', 'status', 'draf', 'total_netto_gram', 1, 'penyesuaian', 0, 'nota_akar_id', uji.u(194))), 'petugas 8 hari tanpa tersambung ditolak');
SELECT uji.jumlah('SELECT 1 WHERE public.tandai_perangkat_tersambung() IS NOT NULL', 1, 'HP petugas ditandai tersambung');
SELECT uji.boleh(uji.kirim('nota', uji.u(194), jsonb_build_object('bisnis_id', uji.u(100), 'sesi_id', uji.u(107), 'anggota_id', uji.u(103), 'nomor', 'P2', 'status', 'draf', 'total_netto_gram', 1, 'penyesuaian', 0, 'nota_akar_id', uji.u(194))), 'petugas mengirim setelah tersambung');
SELECT uji.sebagai(uji.u(3), 'LAIN');
SELECT uji.jumlah('SELECT 1 WHERE public.tandai_perangkat_tersambung() IS NOT NULL', 0, 'HP tak terdaftar tidak bisa menandai diri');

-- Kebun: pemilik 4, penggarap lama 5 sampai 30 Juni, pengganti 6 mulai 1 Juli.
SELECT uji.sebagai(uji.u(4), 'HP4');
SELECT uji.boleh(uji.kirim('lahan', uji.u(400), jsonb_build_object('pemilik_akun_id', uji.u(4), 'nama', 'K', 'komoditas', 'karet', 'luas_m2', 10000, 'sudah_menghasilkan', 1, 'batas_hari_kosong', 7, 'batas_hari_setor', 3, 'status', 'aktif')), 'daftar lahan');
SELECT uji.boleh(uji.kirim('garapan', uji.u(401), jsonb_build_object('lahan_id', uji.u(400), 'penggarap_akun_id', uji.u(5), 'nama_penggarap', 'Lama', 'cara_upah', 'bagi_hasil', 'cara_bayar', 'lewat_penggarap', 'mulai', '2026-01-01', 'status', 'aktif')), 'garapan lama');
SELECT uji.boleh(uji.kirim('kegiatan_kebun', uji.u(410), jsonb_build_object('lahan_id', uji.u(400), 'pekerjaan', 'Pupuk', 'rencana', '2026-03-01', 'status', 'disetujui', 'lokasi_tiruan', 0)), 'pekerjaan Maret');
SELECT uji.boleh(uji.kirim('acuan_harga', uji.u(411), jsonb_build_object('lahan_id', uji.u(400), 'tanggal', '2026-03-01', 'harga_per_kg', 11000)), 'acuan harga');
SELECT uji.boleh(uji.kirim('kode_lahan', uji.u(412), jsonb_build_object('lahan_id', uji.u(400), 'garapan_id', uji.u(401), 'kode', 'ABCD2345', 'aktif', 1)), 'kode lahan');
SELECT uji.sebagai(uji.u(5), 'HP5');
SELECT uji.boleh(uji.kirim('panen', uji.u(420), jsonb_build_object('lahan_id', uji.u(400), 'garapan_id', uji.u(401), 'waktu', '2026-03-05T03:00:00Z', 'lokasi_tiruan', 0, 'keadaan', 'di_kebun')), 'panen lama');
SELECT uji.sebagai(uji.u(1), 'HP1');
SELECT uji.boleh(uji.kirim('nota_lahan', uji.u(430), jsonb_build_object('lahan_id', uji.u(400), 'garapan_id', uji.u(401), 'nota_id', uji.u(108), 'tanggal', '2026-03-05', 'nama_pengepul', 'A', 'netto_gram', 10000, 'nilai', 100000, 'bagian_pemilik', 50000, 'bagian_penggarap', 50000,
  'label_sumber', 'dari_pengepul', 'kg_perkiraan', 0, 'penyesuaian', 0, 'pihak_sama', 0, 'dihubungkan_susulan', 0)), 'pengepul mengirim nota kebun');
SELECT uji.jumlah('SELECT 1 FROM nota_lahan', 1, 'pengepul hanya melihat nota kebun yang ia kirim');
SELECT uji.jumlah('SELECT 1 FROM lahan', 0, 'pengepul tidak membaca lahan');
SELECT uji.jumlah('SELECT 1 FROM panen', 0, 'pengepul tidak membaca panen');
SELECT uji.sebagai(uji.u(2), 'HP2');
SELECT uji.jumlah('SELECT 1 FROM nota_lahan', 0, 'pengepul lain tidak melihat nota kebun');
SELECT uji.sebagai(uji.u(5), 'HP5');
SELECT uji.boleh(uji.kirim('panen_nota', uji.u(440), jsonb_build_object('lahan_id', uji.u(400), 'panen_id', uji.u(420), 'nota_lahan_id', uji.u(430), 'gram', 10000)), 'hubungkan panen');
SELECT uji.ditolak('UPDATE garapan SET batas_kasbon = 1 WHERE id = uji.u(401)', 'penggarap tidak bisa mengubah ketentuan garapan');
SELECT uji.jumlah('SELECT 1 FROM acuan_harga', 0, 'penggarap tidak membaca acuan harga');
SELECT uji.ditolak(uji.kirim('kode_lahan', uji.u(413), jsonb_build_object('lahan_id', uji.u(400), 'garapan_id', uji.u(999), 'kode', 'ZZZZ2345', 'aktif', 1)), 'penggarap tidak bisa menerbitkan kode garapan lain');
SELECT uji.boleh(uji.kirim('patokan_hasil', uji.u(450), jsonb_build_object('lahan_id', uji.u(400), 'bulan', '2026-03', 'wajar_gram', 300000, 'asal', 'awal', 'alasan_rendah', 'hujan', 'alasan_diterima', NULL)), 'penggarap mengisi alasan hasil rendah');
SELECT uji.ditolak('UPDATE patokan_hasil SET wajar_gram = 1', 'penggarap tidak bisa menurunkan patokan');
SELECT uji.ditolak('UPDATE patokan_hasil SET alasan_diterima = 1', 'penggarap tidak bisa menerima alasannya sendiri');

SELECT uji.sebagai(uji.u(4), 'HP4');
SELECT uji.boleh('UPDATE patokan_hasil SET alasan_diterima = 1', 'pemilik menerima alasan');
SELECT uji.jumlah('SELECT 1 FROM nota', 0, 'pemilik lahan tidak membaca nota');
SELECT uji.jumlah('SELECT 1 FROM timbangan', 0, 'pemilik lahan tidak membaca timbangan');
SELECT uji.jumlah('SELECT 1 FROM buku_kas', 0, 'pemilik lahan tidak membaca buku kas pengepul');
SELECT uji.boleh('UPDATE garapan SET berhenti = ''2026-06-30'', status = ''selesai'' WHERE id = uji.u(401)', 'garapan lama berhenti');
SELECT uji.boleh(uji.kirim('garapan', uji.u(402), jsonb_build_object('lahan_id', uji.u(400), 'penggarap_akun_id', uji.u(6), 'nama_penggarap', 'Baru', 'cara_upah', 'bagi_hasil', 'cara_bayar', 'lewat_penggarap', 'mulai', '2026-07-01', 'status', 'aktif')), 'garapan baru');
SELECT uji.boleh(uji.kirim('kegiatan_kebun', uji.u(414), jsonb_build_object('lahan_id', uji.u(400), 'pekerjaan', 'Pupuk', 'rencana', '2026-09-01', 'status', 'disetujui', 'lokasi_tiruan', 0)), 'pekerjaan September');

-- Data yang turun ke HP menurut powersync/sync-rules.yaml.
SELECT uji.server();
SELECT uji.jumlah('SELECT 1 FROM uji.aturan_sinkron WHERE data LIKE ''%penyelesaian%''', 2, 'aturan sinkron termuat');
SELECT uji.jumlah(format('SELECT * FROM uji.turun(uji.u(%s), %L)', a, t), n, format('akun %s menerima %s baris %s', a, n, t))
FROM (VALUES
  (1, 'nota', 3), (1, 'timbangan', 1), (1, 'buku_kas', 1), (1, 'undangan', 1), (1, 'nota_lahan', 0), (1, 'lahan', 0), (1, 'panen', 0),
  (2, 'bisnis', 1), (2, 'nota', 1), (2, 'anggota', 1), (2, 'harga', 1), (2, 'undangan', 1), (2, 'nota_lahan', 0),
  (3, 'nota', 3), (3, 'harga', 1), (3, 'penjualan', 0), (3, 'undangan', 0),
  (4, 'nota', 0), (4, 'timbangan', 0), (4, 'buku_kas', 0), (4, 'nota_lahan', 1), (4, 'panen', 1), (4, 'acuan_harga', 1), (4, 'kegiatan_kebun', 2), (4, 'garapan', 2),
  (5, 'nota', 0), (5, 'timbangan', 0), (5, 'buku_kas', 0), (5, 'nota_lahan', 1), (5, 'panen_nota', 1), (5, 'acuan_harga', 0), (5, 'garapan', 1), (5, 'kegiatan_kebun', 1),
  (6, 'nota_lahan', 0), (6, 'panen', 0), (6, 'panen_nota', 0), (6, 'garapan', 1), (6, 'lahan', 1), (6, 'kegiatan_kebun', 1)
) v(a, t, n);
SELECT uji.jumlah('SELECT 1 FROM uji.turun(uji.u(5), ''kegiatan_kebun'') k WHERE k = uji.u(410)', 1, 'penggarap lama hanya menerima pekerjaan di masanya');
SELECT uji.jumlah('SELECT 1 FROM uji.turun(uji.u(6), ''kegiatan_kebun'') k WHERE k = uji.u(414)', 1, 'penggarap baru hanya menerima pekerjaan di masanya');

-- Foto bukti mengikuti barisnya: hanya pihak kebun itu yang bisa membukanya.
UPDATE garapan SET penggarap_akun_id = uji.u(5) WHERE id = uji.u(401);
SELECT uji.sebagai(uji.u(5), 'HP5');
SELECT uji.boleh(uji.kirim('nota_luar', uji.u(460), jsonb_build_object('lahan_id', uji.u(400), 'garapan_id', uji.u(401), 'nama_pengepul', 'X', 'tanggal', '2026-03-06', 'netto_gram', 1000, 'penyesuaian', 0, 'foto_path', '/hp/nota.jpg')), 'nota luar dengan foto di HP');
SELECT uji.boleh(uji.kirim('nota_lahan', uji.u(461), jsonb_build_object('lahan_id', uji.u(400), 'garapan_id', uji.u(401), 'nota_luar_id', uji.u(460), 'tanggal', '2026-03-06', 'nama_pengepul', 'X', 'netto_gram', 1000,
  'label_sumber', 'dicatat_sendiri', 'kg_perkiraan', 0, 'penyesuaian', 0, 'pihak_sama', 0, 'dihubungkan_susulan', 0, 'foto_path', '/hp/nota.jpg')), 'nota lahan dengan foto di HP');
SELECT uji.boleh('INSERT INTO storage.objects (bucket_id, name, owner_id) VALUES (''foto-bukti'', ''nota_luar/a.jpg'', auth.uid()::text)', 'penggarap mengirim foto');
SELECT uji.boleh('UPDATE nota_luar SET foto_path = ''nota_luar/a.jpg'' WHERE id = uji.u(460)', 'path foto diganti setelah terkirim');
SELECT uji.jumlah('SELECT 1 FROM storage.objects', 1, 'penggarap membuka fotonya');
SELECT uji.sebagai(uji.u(4), 'HP4');
SELECT uji.jumlah('SELECT 1 FROM nota_lahan WHERE foto_path = ''nota_luar/a.jpg''', 1, 'nota lahan pemilik menunjuk foto di server');
SELECT uji.jumlah('SELECT 1 FROM storage.objects', 1, 'pemilik membuka foto nota kebunnya');
SELECT uji.ditolak('UPDATE storage.objects SET metadata = ''{}''', 'pemilik tidak bisa menimpa foto penggarap');
SELECT uji.sebagai(uji.u(2), 'HP2');
SELECT uji.jumlah('SELECT 1 FROM storage.objects', 0, 'akun lain tidak bisa membuka foto');
SELECT uji.server();
