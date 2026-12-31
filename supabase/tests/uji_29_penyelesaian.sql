-- UC-24: angka dan persetujuan penyelesaian (migrasi 29). Jalankan lewat jalankan.sh.
\set ON_ERROR_STOP 1
\set O '''00000000-0000-0000-0000-00000000000a'''
\set W '''00000000-0000-0000-0000-00000000000b'''
\set L '''00000000-0000-0000-0000-000000000001'''
INSERT INTO perangkat(id,dibuat_pada,dibuat_oleh,kode_hp,akun_id) VALUES (gen_random_uuid(),now(),:O,'o',:O),(gen_random_uuid(),now(),:W,'w',:W);
INSERT INTO lahan(id,dibuat_pada,dibuat_oleh,kode_hp,pemilik_akun_id,nama,komoditas,luas_m2,batas_hari_kosong,batas_hari_setor,status) VALUES (:L,now(),:O,'o',:O,'Kebun','karet',20000,20,7,'aktif');
-- g2: penggarap berakun, g3: tanpa akun.
INSERT INTO garapan(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,penggarap_akun_id,nama_penggarap,cara_upah,cara_bayar,mulai,berhenti,status) VALUES
 (uji.u(2),now(),:O,'o',:L,:W,'Budi','bagi_hasil','lewat_penggarap','2026-01-01','2026-07-10','penyelesaian'),
 (uji.u(3),now(),:O,'o',:L,NULL,'Joko','bagi_hasil','lewat_penggarap','2026-01-01','2026-07-10','penyelesaian');
INSERT INTO penyelesaian(id,dibuat_pada,dibuat_oleh,kode_hp,lahan_id,garapan_id,sisa_bagian,penggantian,pinjaman,potong_pinjaman,dibayar_pemilik)
 SELECT uji.u(10+n),now(),:O,'o',:L,uji.u(n),0,150000,200000,200000,-50000 FROM generate_series(2,3) n;

SELECT uji.sebagai(:W,'w');
SELECT uji.boleh('UPDATE penyelesaian SET disetujui_penggarap_pada=now() WHERE id=uji.u(12)','penggarap setuju');
SELECT uji.ditolak('UPDATE penyelesaian SET potong_pinjaman=0, dibayar_pemilik=150000 WHERE id=uji.u(12)','penggarap mengubah angka');
SELECT uji.ditolak('UPDATE penyelesaian SET potong_pinjaman=0 WHERE id=uji.u(12)','penggarap mengubah potongan saja');
SELECT uji.sebagai(:O,'o');
SELECT uji.ditolak('UPDATE penyelesaian SET disetujui_penggarap_pada=NULL WHERE id=uji.u(12)','pemilik mencabut persetujuan');
SELECT uji.boleh('UPDATE penyelesaian SET potong_pinjaman=100000, dibayar_pemilik=50000 WHERE id=uji.u(12)','pemilik mengubah potongan');
SELECT uji.jumlah('SELECT 1 FROM penyelesaian WHERE id=uji.u(12) AND disetujui_penggarap_pada IS NULL',1,'persetujuan lama dikosongkan');
SELECT uji.ditolak($$UPDATE penyelesaian SET disetujui_penggarap_pada=now(), cara_setuju_penggarap='kertas', wakil_penyetuju='X', foto_persetujuan_path='/a.jpg' WHERE id=uji.u(12)$$,'kertas untuk penggarap yang punya akun');
SELECT uji.ditolak($$UPDATE penyelesaian SET disetujui_penggarap_pada=now(), cara_setuju_penggarap='kertas', wakil_penyetuju='X' WHERE id=uji.u(13)$$,'kertas tanpa foto');
SELECT uji.boleh($$UPDATE penyelesaian SET disetujui_penggarap_pada=now(), cara_setuju_penggarap='kertas', wakil_penyetuju='Siti', foto_persetujuan_path='/a.jpg' WHERE id=uji.u(13)$$,'kertas lengkap');
SELECT uji.boleh('UPDATE penyelesaian SET disetujui_pemilik_pada=now() WHERE id=uji.u(12)','pemilik setuju');
SELECT uji.jumlah($$SELECT 1 FROM garapan WHERE id=uji.u(2) AND status='penyelesaian'$$,1,'satu persetujuan belum cukup');
SELECT uji.sebagai(:W,'w');
SELECT uji.boleh('UPDATE penyelesaian SET disetujui_penggarap_pada=now() WHERE id=uji.u(12)','penggarap setuju lagi');
SELECT uji.jumlah($$SELECT 1 FROM garapan WHERE id=uji.u(2) AND status='selesai'$$,1,'garapan selesai di server');
SELECT uji.sebagai(:O,'o');
SELECT uji.ditolak('UPDATE penyelesaian SET potong_pinjaman=0 WHERE id=uji.u(12)','ubah angka sesudah keduanya setuju');
SELECT uji.boleh($$INSERT INTO buku_kas(id,dibuat_pada,dibuat_oleh,kode_hp,buku,lahan_id,garapan_id,jenis,jumlah,efek_bagian,sumber) VALUES (uji.u(20),now(),'00000000-0000-0000-0000-00000000000a','o','penggarap_pemilik','00000000-0000-0000-0000-000000000001',uji.u(2),'bayar_bagian_penggarap',665000,665000,'transfer')$$,'pemilik mencatat bayar bagian penggarap');
