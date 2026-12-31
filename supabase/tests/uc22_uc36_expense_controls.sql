-- Uji perilaku server untuk migrasi 25 (UC-22, UC-35, UC-36).
-- Jalankan hanya di database Postgres sementara yang kosong, sesudah semua
-- migrasi, dengan skema `auth` dan `storage` tiruan. JANGAN di database Supabase:
-- berkas ini menulis dan menghapus baris contoh.
--   psql -d uji -f supabase/tests/uc22_uc36_expense_controls.sql
-- Setiap baris NOTICE harus diawali "OK".
\set ON_ERROR_STOP 1
\set QUIET 1
CREATE FUNCTION public.masuk(u uuid, hp text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN
 PERFORM set_config('request.jwt.claim.sub',u::text,false), set_config('request.jwt.claim.role','authenticated',false), set_config('request.headers',json_build_object('x-kode-hp',hp)::text,false); END $$;
CREATE FUNCTION public.harus_gagal(q text, nama text) RETURNS void LANGUAGE plpgsql AS $$ DECLARE n int; BEGIN
 BEGIN EXECUTE q; GET DIAGNOSTICS n=ROW_COUNT; EXCEPTION WHEN others THEN RAISE NOTICE 'OK ditolak: % (%)',nama,SQLERRM; RETURN; END;
 IF n=0 THEN RAISE NOTICE 'OK 0 baris: %',nama; ELSE RAISE EXCEPTION 'LOLOS: %',nama; END IF; END $$;
CREATE FUNCTION public.cek(b boolean, nama text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF b IS NOT TRUE THEN RAISE EXCEPTION 'SALAH: %',nama; END IF; RAISE NOTICE 'OK %',nama; END $$;
\set O '''00000000-0000-0000-0000-00000000000a'''
\set W '''00000000-0000-0000-0000-00000000000b'''
\set L '''00000000-0000-0000-0000-000000000001'''
\set G '''00000000-0000-0000-0000-000000000002'''
INSERT INTO perangkat(id,dibuat_pada,dibuat_oleh,kode_hp,akun_id) VALUES (gen_random_uuid(),now(),:O,'o',:O),(gen_random_uuid(),now(),:W,'w',:W);
INSERT INTO lahan(id,dibuat_pada,dibuat_oleh,kode_hp,pemilik_akun_id,nama,komoditas,luas_m2,batas_hari_kosong,batas_hari_setor,status) VALUES (:L,now(),:O,'o',:O,'Kebun','sawit',20000,20,7,'aktif');
INSERT INTO garapan(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,penggarap_akun_id,nama_penggarap,cara_upah,cara_bayar,mulai,status) VALUES (:G,now(),:O,'o',:L,:W,'Budi','bagi_hasil','terpisah','2026-01-01','aktif');
SET ROLE authenticated;
SELECT masuk(:W,'w');
\set B '''00000000-0000-0000-0000-000000000010'''
INSERT INTO biaya_kebun(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,garapan_id,jenis,jumlah,porsi_pemilik_bp,dibayar_oleh,golongan) VALUES (:B,now(),:W,'w',:L,:G,'Jembatan',800000,5000,'penggarap','operasional');
SELECT harus_gagal('UPDATE biaya_kebun SET izin_pada=now()','penggarap mengisi izin');
SELECT harus_gagal('UPDATE biaya_kebun SET porsi_pemilik_bp=10000','penggarap mengubah porsi');
SELECT harus_gagal($$INSERT INTO tarif_kerja(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,pekerjaan,satuan_kerja,harga_satuan,berlaku_dari) VALUES (gen_random_uuid(),now(),auth.uid(),'w','00000000-0000-0000-0000-000000000001','Semprot','m2',1,'2026-01-01')$$,'penggarap membuat tarif');
SELECT masuk(:O,'o');
SELECT harus_gagal('UPDATE biaya_kebun SET disetujui_pada=now()','setuju sebelum dibayar');
UPDATE biaya_kebun SET izin_pada=now() WHERE id=:B;
INSERT INTO tarif_kerja(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,pekerjaan,satuan_kerja,harga_satuan,berlaku_dari) VALUES (gen_random_uuid(),now(),:O,'o',:L,'Semprot','m2',350000,'2026-01-01');
SELECT harus_gagal('UPDATE tarif_kerja SET disetujui_penggarap_pada=now()','pemilik menyetujui atas nama penggarap');
INSERT INTO titik_kebun(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,nomor,lat,lng) SELECT gen_random_uuid(),now(),:O,'o',:L,n,0,0 FROM generate_series(1,6) n;
INSERT INTO alat_kebun(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,jenis,nama,terpasang_pada,diberitahukan_pada) VALUES ('00000000-0000-0000-0000-000000000030',now(),:O,'o',:L,'kamera','K',now(),now());
INSERT INTO kejadian_alat(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,alat_id,waktu,jenis) VALUES (gen_random_uuid(),now(),:O,'o',:L,'00000000-0000-0000-0000-000000000030',now(),'orang');
INSERT INTO barang_kebun(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,garapan_id,nama) VALUES (gen_random_uuid(),now(),:O,'o',:L,:G,'Egrek');
SELECT harus_gagal('SELECT public.kirim_cek_titik_bulanan()','aplikasi memanggil fungsi server');
SELECT masuk(:W,'w');
UPDATE biaya_kebun SET tanggal_bayar='2026-06-10',jumlah=750000,foto_path='/data/a.jpg' WHERE id=:B;
UPDATE biaya_kebun SET foto_path='biaya_kebun/a.jpg' WHERE id=:B;
SELECT harus_gagal('UPDATE biaya_kebun SET foto_path=''biaya_kebun/b.jpg''','ganti foto terkirim');
SELECT harus_gagal('UPDATE biaya_kebun SET jumlah=1','ubah jumlah sesudah dibayar');
SELECT cek((SELECT jumlah=750000 FROM biaya_kebun WHERE id=:B),'izin dilengkapi');
UPDATE tarif_kerja SET disetujui_penggarap_pada=now();
SELECT cek((SELECT disetujui_penggarap_pada IS NOT NULL FROM tarif_kerja),'penggarap setuju tarif');
SELECT harus_gagal('UPDATE tarif_kerja SET harga_satuan=1','penggarap mengubah tarif');
UPDATE barang_kebun SET keadaan='rusak',terakhir_dicek=now(); SELECT cek((SELECT keadaan='rusak' FROM barang_kebun),'penggarap cek alat');
SELECT harus_gagal('UPDATE barang_kebun SET nama=''x''','penggarap ganti nama alat');
SELECT cek((SELECT count(*)=0 FROM kejadian_alat),'kejadian tidak terbaca penggarap');
SELECT cek((SELECT count(*)=1 FROM alat_kebun),'alat terbaca penggarap');
SELECT cek((SELECT count(*)=0 FROM cek_titik),'belum ada titik terpilih');
SELECT harus_gagal($$INSERT INTO cek_titik(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,garapan_id,titik_id,diminta_pada,batas_pada) SELECT gen_random_uuid(),now(),auth.uid(),'w',lahan_id,'00000000-0000-0000-0000-000000000002',id,now(),now() FROM titik_kebun LIMIT 1$$,'penggarap membuat permintaan');
INSERT INTO kegiatan_kebun(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,pekerjaan,rencana,selesai,status) VALUES ('00000000-0000-0000-0000-000000000040',now(),:W,'w',:L,'Penyemprotan','2026-06-01','2026-06-01','selesai');
SELECT cek((SELECT count(*)=3 AND count(DISTINCT titik_id)=3 AND bool_and(kegiatan_id IS NOT NULL) FROM cek_titik),'K2: 3 titik setelah semprot');
RESET ROLE; SELECT set_config('request.jwt.claim.sub','',false);
SELECT cek(kirim_cek_titik_bulanan()=0,'bulanan digabung ke permintaan terbuka');
UPDATE cek_titik SET batas_pada=now()-interval '1 hour', diminta_pada=now()-interval '3 days 1 hour';
SELECT cek(tandai_cek_titik_terlewat()=3 ,'3 terlewat ditanyakan'); SELECT cek(tandai_cek_titik_terlewat()=0,'tidak ditanyakan dua kali');
SET ROLE authenticated; SELECT masuk(:W,'w');
UPDATE cek_titik SET waktu=now()-interval '2 days',foto_path='/data/t.jpg' WHERE id=(SELECT id FROM cek_titik ORDER BY id LIMIT 1);
SELECT cek((SELECT count(*)=1 FROM pemeriksaan WHERE jenis='titik_terlewat' AND dijelaskan_pada IS NOT NULL),'K5: foto terlambat terkirim menutup pertanyaan');
UPDATE cek_titik SET foto_path='cek_titik/t.jpg' WHERE waktu IS NOT NULL;
SELECT cek((SELECT count(*)=1 FROM cek_titik WHERE foto_path='cek_titik/t.jpg'),'alamat foto diganti ke server');
SELECT harus_gagal('UPDATE cek_titik SET waktu=now() WHERE waktu IS NOT NULL','jawaban kedua');
UPDATE cek_titik SET alasan='terendam' WHERE id=(SELECT id FROM cek_titik WHERE waktu IS NULL ORDER BY id LIMIT 1);
SELECT cek((SELECT count(*)=4 AND count(DISTINCT titik_id)=4 FROM cek_titik),'satu titik pengganti, berbeda');
SELECT masuk('00000000-0000-0000-0000-00000000000c','x');
SELECT cek((SELECT count(*) FROM biaya_kebun)+(SELECT count(*) FROM tarif_kerja)+(SELECT count(*) FROM cek_titik)+(SELECT count(*) FROM titik_kebun)+(SELECT count(*) FROM pekerja_biaya)=0,'orang lain tidak melihat apa pun');
RESET ROLE; SELECT set_config('request.jwt.claim.sub','',false);
DELETE FROM cek_titik; SELECT cek(kirim_cek_titik_bulanan()=3,'K1: bulanan 3 titik'); SELECT cek(kirim_cek_titik_bulanan()=0,'satu permintaan per bulan');
DELETE FROM cek_titik; UPDATE lahan SET status='istirahat'; SELECT cek(kirim_cek_titik_bulanan()=0,'lahan istirahat dilewati');
UPDATE lahan SET status='aktif'; UPDATE titik_kebun SET aktif=0 WHERE nomor>2;
SELECT cek(kirim_cek_titik_bulanan()=2,'titik kurang dari 3: pakai semua yang ada');
-- Giliran: titik 1-3 baru saja terpilih, titik 4-6 belum pernah. Bobotnya 1 banding 366,
-- jadi dari 100 kali memilih 3 titik, titik lama hampir tidak pernah muncul.
DELETE FROM cek_titik; UPDATE titik_kebun SET aktif=1;
INSERT INTO cek_titik(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,garapan_id,titik_id,diminta_pada,batas_pada) SELECT gen_random_uuid(),now(),:O,'o',:L,:G,id,now(),now() FROM titik_kebun WHERE nomor<=3;
SELECT cek((SELECT count(*) FILTER (WHERE t.nomor>3) > 270 FROM generate_series(1,100) n, LATERAL (SELECT p.id FROM pilih_titik_kebun(CASE WHEN n>0 THEN :L::uuid END,3) p(id)) x JOIN titik_kebun t ON t.id=x.id),'giliran: titik yang lama tidak terpilih didahulukan');
