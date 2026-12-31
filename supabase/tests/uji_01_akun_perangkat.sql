-- UC-01-T5, UC-01-T6: akun A tidak bisa membaca akun B; HP yang dikeluarkan tertutup.
SELECT uji.sebagai(uji.u(1), 'HPA1');
-- Urutan yang dipakai AccountRepository: perangkat dulu, lalu akun.
SELECT uji.boleh(uji.kirim('perangkat', uji.u(11), jsonb_build_object('akun_id', uji.u(1), 'nama_hp', 'A1')), 'A mendaftarkan HP pertama');
SELECT uji.boleh(uji.kirim('akun', uji.u(1), '{"nama":"A"}'), 'A membuat akun');
SELECT uji.sebagai(uji.u(2), 'HPB1');
SELECT uji.boleh(uji.kirim('perangkat', uji.u(21), jsonb_build_object('akun_id', uji.u(2), 'nama_hp', 'B1')), 'B mendaftarkan HP');
SELECT uji.boleh(uji.kirim('akun', uji.u(2), '{"nama":"B"}'), 'B membuat akun');

SELECT uji.jumlah('SELECT 1 FROM akun', 1, 'B hanya membaca akunnya sendiri');
SELECT uji.jumlah('SELECT 1 FROM perangkat', 1, 'B hanya membaca HP-nya sendiri');
SELECT uji.ditolak('UPDATE akun SET nama = ''x'' WHERE id = uji.u(1)', 'B tidak bisa mengubah akun A');
SELECT uji.ditolak(uji.kirim('akun', uji.u(1), '{"nama":"dibajak"}'), 'B tidak bisa menimpa akun A lewat upsert');
SELECT uji.ditolak(uji.kirim('perangkat', uji.u(22), jsonb_build_object('akun_id', uji.u(1))), 'B tidak bisa mendaftarkan HP atas nama A');

SELECT uji.sebagai(uji.u(1), 'HPA2');
SELECT uji.boleh(uji.kirim('perangkat', uji.u(12), jsonb_build_object('akun_id', uji.u(1), 'nama_hp', 'A2')), 'A mendaftarkan HP kedua');
SELECT uji.boleh('UPDATE perangkat SET dikeluarkan_pada = now() WHERE id = uji.u(11)', 'A mengeluarkan HP pertama dari HP kedua');

SELECT uji.sebagai(uji.u(1), 'HPA1');
SELECT uji.jumlah('SELECT 1 FROM akun', 0, 'HP yang dikeluarkan tidak menerima data');
SELECT uji.ditolak('UPDATE akun SET nama = ''x'' WHERE id = uji.u(1)', 'HP yang dikeluarkan tidak bisa menulis');
SELECT uji.ditolak('UPDATE perangkat SET dikeluarkan_pada = NULL WHERE id = uji.u(11)', 'HP yang dikeluarkan tidak bisa mengaktifkan diri');
SELECT uji.ditolak(uji.kirim('perangkat', uji.u(13), jsonb_build_object('akun_id', uji.u(1))), 'HP yang dikeluarkan tidak bisa mendaftar ulang');
SELECT uji.ditolak(uji.kirim('lahan', uji.u(90), jsonb_build_object('pemilik_akun_id', uji.u(1), 'nama', 'K', 'komoditas', 'karet',
  'luas_m2', 1, 'batas_hari_kosong', 7, 'batas_hari_setor', 7, 'status', 'aktif')), 'HP yang dikeluarkan tidak bisa menulis lahan');
SELECT uji.sebagai(uji.u(1), NULL);
SELECT uji.jumlah('SELECT 1 FROM akun', 0, 'tanpa kode HP tidak menerima data');
SELECT uji.tanpa_masuk();
SELECT uji.jumlah('SELECT 1 FROM akun', 0, 'tanpa masuk tidak terbaca');
