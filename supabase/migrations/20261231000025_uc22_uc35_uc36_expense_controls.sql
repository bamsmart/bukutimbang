-- UC-22-T7..T9, UC-35-T4, UC-36-T4: upah kerja, izin belanja, serah terima
-- barang, daftar alat, kejadian alat, dan cek titik kebun.
--
-- Jaminan:
-- 1. Penggarap tidak bisa mengisi `izin_pada`, `ditolak_pada`, `disetujui_pada`,
--    atau mengubah porsi. Biaya tanpa `tanggal_bayar` tidak bisa disetujui.
-- 2. Hanya pemilik yang menulis `tarif_kerja`; penggarap hanya menyetujuinya.
-- 3. `kejadian_alat` hanya untuk pemilik; `alat_kebun` terlihat oleh penggarap.
-- 4. `cek_titik` hanya dibuat server, sehingga pilihan titik tidak terbaca
--    sebelum permintaannya dikirim.
-- Hanya memakai Postgres dan pg_cron. Tidak ada layanan berbayar.

-- ── 1. Kolom tambahan ───────────────────────────────────────────────────────
ALTER TABLE public.garapan
  ADD COLUMN batas_belanja_tanpa_izin bigint
    CHECK (batas_belanja_tanpa_izin IS NULL OR batas_belanja_tanpa_izin >= 0);

ALTER TABLE public.pemeriksaan
  ADD COLUMN biaya_kebun_id uuid,
  ADD COLUMN cek_titik_id uuid;

ALTER TABLE public.biaya_kebun
  ALTER COLUMN tanggal_bayar DROP NOT NULL,
  ADD COLUMN izin_pada timestamptz,
  ADD COLUMN ditolak_pada timestamptz,
  ADD COLUMN foto_terima_path text,
  ADD COLUMN diterima_barang_pada timestamptz,
  ADD COLUMN jumlah_kerja bigint CHECK (jumlah_kerja IS NULL OR jumlah_kerja > 0),
  ADD COLUMN satuan_kerja text
    CHECK (satuan_kerja IS NULL OR satuan_kerja IN ('m2', 'gram', 'hari_orang', 'pokok')),
  ADD COLUMN harga_satuan bigint CHECK (harga_satuan IS NULL OR harga_satuan > 0);

ALTER TABLE public.biaya_kebun
  ADD CONSTRAINT biaya_kebun_setuju_setelah_bayar
  CHECK (disetujui_pada IS NULL OR tanggal_bayar IS NOT NULL);

ALTER TABLE public.barang_kebun
  ADD COLUMN foto_path text,
  ADD COLUMN keadaan text NOT NULL DEFAULT 'ada'
    CHECK (keadaan IN ('ada', 'rusak', 'hilang')),
  ADD COLUMN terakhir_dicek timestamptz,
  ADD COLUMN pengganti_dari_id uuid,
  ADD COLUMN biaya_kebun_id uuid;

-- ── 2. Tabel baru ───────────────────────────────────────────────────────────
CREATE TABLE public.tarif_kerja (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  pekerjaan text NOT NULL,
  satuan_kerja text NOT NULL CHECK (satuan_kerja IN ('m2', 'gram', 'hari_orang', 'pokok')),
  harga_satuan bigint NOT NULL CHECK (harga_satuan > 0),
  berlaku_dari text NOT NULL,
  disetujui_penggarap_pada timestamptz
);
ALTER TABLE public.tarif_kerja ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.pekerja_biaya (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid,
  biaya_kebun_id uuid NOT NULL,
  nama text NOT NULL,
  hari_kerja integer NOT NULL CHECK (hari_kerja > 0)
);
ALTER TABLE public.pekerja_biaya ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.alat_kebun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  jenis text NOT NULL CHECK (jenis IN ('kamera', 'pelacak_kendaraan', 'timbangan', 'lainnya')),
  nama text NOT NULL,
  letak text,
  terpasang_pada timestamptz NOT NULL,
  diberitahukan_pada timestamptz NOT NULL,
  kuota_habis_pada text,
  terakhir_hidup timestamptz,
  dilepas_pada timestamptz
);
ALTER TABLE public.alat_kebun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.kejadian_alat (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  alat_id uuid NOT NULL,
  waktu timestamptz NOT NULL,
  jenis text NOT NULL CHECK (jenis IN ('hasil_keluar', 'kendaraan', 'orang', 'tidak_jelas')),
  foto_path text,
  catatan text,
  panen_id uuid,
  nota_lahan_id uuid,
  selesai_pada timestamptz
);
ALTER TABLE public.kejadian_alat ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.titik_kebun (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  nomor integer NOT NULL CHECK (nomor > 0),
  lat double precision,
  lng double precision,
  aktif smallint NOT NULL DEFAULT 1
);
ALTER TABLE public.titik_kebun ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.cek_titik (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  garapan_id uuid NOT NULL,
  titik_id uuid NOT NULL,
  kegiatan_id uuid,
  diminta_pada timestamptz NOT NULL,
  batas_pada timestamptz NOT NULL,
  waktu timestamptz,
  foto_path text,
  lat double precision,
  lng double precision,
  lokasi_tiruan smallint NOT NULL DEFAULT 0,
  alasan text
);
ALTER TABLE public.cek_titik ENABLE ROW LEVEL SECURITY;

CREATE INDEX pekerja_biaya_biaya_idx ON public.pekerja_biaya (biaya_kebun_id);
CREATE INDEX cek_titik_garapan_idx ON public.cek_titik (garapan_id, diminta_pada);
CREATE INDEX cek_titik_titik_idx ON public.cek_titik (titik_id, diminta_pada);

-- ── 3. Aturan baris ─────────────────────────────────────────────────────────
DROP POLICY IF EXISTS tarif_kerja_select_owner_or_worker ON public.tarif_kerja;
CREATE POLICY tarif_kerja_select_owner_or_worker
  ON public.tarif_kerja FOR SELECT TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS tarif_kerja_insert_owner ON public.tarif_kerja;
CREATE POLICY tarif_kerja_insert_owner
  ON public.tarif_kerja FOR INSERT TO authenticated
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS tarif_kerja_update_owner ON public.tarif_kerja;
CREATE POLICY tarif_kerja_update_owner
  ON public.tarif_kerja FOR UPDATE TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS tarif_kerja_update_worker_approval ON public.tarif_kerja;
CREATE POLICY tarif_kerja_update_worker_approval
  ON public.tarif_kerja FOR UPDATE TO authenticated
  USING (
    (EXISTS (
        SELECT 1 FROM public.garapan g
        WHERE g.lahan_id = tarif_kerja.lahan_id
          AND g.penggarap_akun_id = auth.uid()
          AND g.status IN ('aktif', 'penyelesaian')
      ))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (EXISTS (
        SELECT 1 FROM public.garapan g
        WHERE g.lahan_id = tarif_kerja.lahan_id
          AND g.penggarap_akun_id = auth.uid()
          AND g.status IN ('aktif', 'penyelesaian')
      ))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS pekerja_biaya_select_owner_or_worker ON public.pekerja_biaya;
CREATE POLICY pekerja_biaya_select_owner_or_worker
  ON public.pekerja_biaya FOR SELECT TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS pekerja_biaya_insert_owner_or_worker ON public.pekerja_biaya;
CREATE POLICY pekerja_biaya_insert_owner_or_worker
  ON public.pekerja_biaya FOR INSERT TO authenticated
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id)
      OR (
        public.adalah_penggarap_garapan(garapan_id)
        AND EXISTS (
          SELECT 1 FROM public.biaya_kebun b
          WHERE b.id = biaya_kebun_id
            AND b.lahan_id = pekerja_biaya.lahan_id
            AND b.garapan_id = pekerja_biaya.garapan_id
            AND b.disetujui_pada IS NULL
        )
      ))
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS alat_kebun_select_owner_or_worker ON public.alat_kebun;
CREATE POLICY alat_kebun_select_owner_or_worker
  ON public.alat_kebun FOR SELECT TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id)
      OR EXISTS (
        SELECT 1 FROM public.garapan g
        WHERE g.lahan_id = alat_kebun.lahan_id
          AND g.penggarap_akun_id = auth.uid()
          AND g.status IN ('aktif', 'penyelesaian')
      ))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS alat_kebun_insert_owner ON public.alat_kebun;
CREATE POLICY alat_kebun_insert_owner
  ON public.alat_kebun FOR INSERT TO authenticated
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS alat_kebun_update_owner ON public.alat_kebun;
CREATE POLICY alat_kebun_update_owner
  ON public.alat_kebun FOR UPDATE TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS kejadian_alat_select_owner ON public.kejadian_alat;
CREATE POLICY kejadian_alat_select_owner
  ON public.kejadian_alat FOR SELECT TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS kejadian_alat_insert_owner ON public.kejadian_alat;
CREATE POLICY kejadian_alat_insert_owner
  ON public.kejadian_alat FOR INSERT TO authenticated
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS kejadian_alat_update_owner ON public.kejadian_alat;
CREATE POLICY kejadian_alat_update_owner
  ON public.kejadian_alat FOR UPDATE TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS titik_kebun_select_owner_or_worker ON public.titik_kebun;
CREATE POLICY titik_kebun_select_owner_or_worker
  ON public.titik_kebun FOR SELECT TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id)
      OR EXISTS (
        SELECT 1 FROM public.garapan g
        WHERE g.lahan_id = titik_kebun.lahan_id
          AND g.penggarap_akun_id = auth.uid()
          AND g.status IN ('aktif', 'penyelesaian')
      ))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS titik_kebun_insert_owner ON public.titik_kebun;
CREATE POLICY titik_kebun_insert_owner
  ON public.titik_kebun FOR INSERT TO authenticated
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS titik_kebun_update_owner ON public.titik_kebun;
CREATE POLICY titik_kebun_update_owner
  ON public.titik_kebun FOR UPDATE TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS cek_titik_select_owner_or_worker ON public.cek_titik;
CREATE POLICY cek_titik_select_owner_or_worker
  ON public.cek_titik FOR SELECT TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  );

-- Tidak ada policy INSERT untuk `cek_titik`: hanya fungsi server yang membuatnya.
DROP POLICY IF EXISTS cek_titik_update_owner_or_worker ON public.cek_titik;
CREATE POLICY cek_titik_update_owner_or_worker
  ON public.cek_titik FOR UPDATE TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS barang_kebun_update_worker_check ON public.barang_kebun;
CREATE POLICY barang_kebun_update_worker_check
  ON public.barang_kebun FOR UPDATE TO authenticated
  USING (
    (public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS biaya_kebun_update_worker ON public.biaya_kebun;
CREATE POLICY biaya_kebun_update_worker
  ON public.biaya_kebun FOR UPDATE TO authenticated
  USING (
    (public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 4. Penjaga kolom ────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.jaga_kolom_garapan_penggarap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.role() = 'authenticated'
     AND NOT public.adalah_pemilik_lahan(OLD.lahan_id) THEN
    IF NEW.lahan_id IS DISTINCT FROM OLD.lahan_id
       OR NEW.penggarap_akun_id IS DISTINCT FROM OLD.penggarap_akun_id
       OR NEW.luas_m2 IS DISTINCT FROM OLD.luas_m2
       OR NEW.cara_upah IS DISTINCT FROM OLD.cara_upah
       OR NEW.cara_bayar IS DISTINCT FROM OLD.cara_bayar
       OR NEW.batas_kasbon IS DISTINCT FROM OLD.batas_kasbon
       OR NEW.batas_belanja_tanpa_izin IS DISTINCT FROM OLD.batas_belanja_tanpa_izin
       OR NEW.mulai IS DISTINCT FROM OLD.mulai THEN
      RAISE EXCEPTION 'Penggarap tidak dapat mengubah ketentuan pokok garapan.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

-- Penggarap boleh: melengkapi belanja yang diizinkan (tanggal bayar, jumlah,
-- foto nota), mengunggah foto yang belum terkirim, dan mencatat barang datang.
CREATE OR REPLACE FUNCTION public.jaga_kolom_biaya_penggarap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR public.adalah_pemilik_lahan(NEW.lahan_id) THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.izin_pada IS NOT NULL OR NEW.ditolak_pada IS NOT NULL
       OR NEW.disetujui_pada IS NOT NULL THEN
      RAISE EXCEPTION 'Izin dan persetujuan biaya hanya diisi pemilik kebun.'
        USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
  END IF;

  IF (NEW.lahan_id, NEW.garapan_id, NEW.kegiatan_id, NEW.dibuat_oleh, NEW.dibuat_pada,
      NEW.jenis, NEW.golongan, NEW.porsi_pemilik_bp, NEW.dibayar_oleh,
      NEW.izin_pada, NEW.ditolak_pada, NEW.disetujui_pada)
     IS DISTINCT FROM
     (OLD.lahan_id, OLD.garapan_id, OLD.kegiatan_id, OLD.dibuat_oleh, OLD.dibuat_pada,
      OLD.jenis, OLD.golongan, OLD.porsi_pemilik_bp, OLD.dibayar_oleh,
      OLD.izin_pada, OLD.ditolak_pada, OLD.disetujui_pada) THEN
    RAISE EXCEPTION 'Izin, persetujuan, dan porsi biaya hanya diubah pemilik kebun.'
      USING ERRCODE = '42501';
  END IF;

  -- Setelah dibayar, angka biaya tidak berubah lagi.
  IF OLD.tanggal_bayar IS NOT NULL
     AND (NEW.jumlah, NEW.tanggal_bayar, NEW.satuan, NEW.jumlah_kerja,
          NEW.satuan_kerja, NEW.harga_satuan)
         IS DISTINCT FROM
         (OLD.jumlah, OLD.tanggal_bayar, OLD.satuan, OLD.jumlah_kerja,
          OLD.satuan_kerja, OLD.harga_satuan) THEN
    RAISE EXCEPTION 'Biaya yang sudah dibayar tidak dapat diubah.'
      USING ERRCODE = '42501';
  END IF;

  -- Jumlah barang hanya berubah saat barangnya diterima, dan hanya sekali.
  IF OLD.diterima_barang_pada IS NOT NULL
     AND (NEW.diterima_barang_pada, NEW.jumlah_beli)
         IS DISTINCT FROM (OLD.diterima_barang_pada, OLD.jumlah_beli) THEN
    RAISE EXCEPTION 'Penerimaan barang sudah dicatat.' USING ERRCODE = '42501';
  END IF;
  IF OLD.tanggal_bayar IS NOT NULL
     AND NEW.jumlah_beli IS DISTINCT FROM OLD.jumlah_beli
     AND NEW.diterima_barang_pada IS NULL THEN
    RAISE EXCEPTION 'Jumlah barang hanya diubah saat barang diterima.'
      USING ERRCODE = '42501';
  END IF;

  -- Foto yang sudah terkirim tidak bisa diganti. Pengecualiannya saat melengkapi
  -- izin: foto keadaan diganti foto nota, dan alamat lamanya ada di riwayat.
  IF (OLD.tanggal_bayar IS NOT NULL AND OLD.foto_path LIKE 'biaya_kebun/%'
      AND NEW.foto_path IS DISTINCT FROM OLD.foto_path)
     OR (OLD.foto_terima_path LIKE 'biaya_kebun/%'
         AND NEW.foto_terima_path IS DISTINCT FROM OLD.foto_terima_path)
     OR (OLD.foto_sha256 IS NOT NULL AND NEW.foto_sha256 IS DISTINCT FROM OLD.foto_sha256) THEN
    RAISE EXCEPTION 'Foto bukti yang sudah terkirim tidak dapat diganti.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_kolom_biaya_penggarap ON public.biaya_kebun;
CREATE TRIGGER trg_jaga_kolom_biaya_penggarap
  BEFORE INSERT OR UPDATE ON public.biaya_kebun
  FOR EACH ROW EXECUTE FUNCTION public.jaga_kolom_biaya_penggarap();

CREATE OR REPLACE FUNCTION public.jaga_kolom_tarif_kerja()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_pemilik boolean;
BEGIN
  IF auth.uid() IS NULL THEN RETURN NEW; END IF;
  v_pemilik := public.adalah_pemilik_lahan(NEW.lahan_id);
  IF v_pemilik AND NOT public.adalah_penggarap_lahan(NEW.lahan_id) THEN
    IF (TG_OP = 'INSERT' AND NEW.disetujui_penggarap_pada IS NOT NULL)
       OR (TG_OP = 'UPDATE' AND NEW.disetujui_penggarap_pada IS NOT NULL
           AND NEW.disetujui_penggarap_pada IS DISTINCT FROM OLD.disetujui_penggarap_pada) THEN
      RAISE EXCEPTION 'Persetujuan tarif hanya diisi penggarap.' USING ERRCODE = '42501';
    END IF;
  ELSIF TG_OP = 'UPDATE' AND NOT v_pemilik
     AND (to_jsonb(NEW) - 'disetujui_penggarap_pada')
         IS DISTINCT FROM (to_jsonb(OLD) - 'disetujui_penggarap_pada') THEN
    RAISE EXCEPTION 'Tarif kerja hanya diubah pemilik kebun.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_jaga_kolom_tarif_kerja
  BEFORE INSERT OR UPDATE ON public.tarif_kerja
  FOR EACH ROW EXECUTE FUNCTION public.jaga_kolom_tarif_kerja();

CREATE OR REPLACE FUNCTION public.jaga_kolom_barang_penggarap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.adalah_pemilik_lahan(OLD.lahan_id)
     AND (to_jsonb(NEW) - 'foto_path' - 'keadaan' - 'terakhir_dicek')
         IS DISTINCT FROM (to_jsonb(OLD) - 'foto_path' - 'keadaan' - 'terakhir_dicek') THEN
    RAISE EXCEPTION 'Penggarap hanya dapat mengisi foto dan keadaan alat.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_jaga_kolom_barang_penggarap
  BEFORE UPDATE ON public.barang_kebun
  FOR EACH ROW EXECUTE FUNCTION public.jaga_kolom_barang_penggarap();

-- ── 5. Pemilihan titik kebun (UC-36) ────────────────────────────────────────
-- Acak berbobot: titik yang lama tidak terpilih lebih mungkin keluar, tetapi
-- urutannya tidak bisa ditebak.
CREATE OR REPLACE FUNCTION public.pilih_titik_kebun(
  p_lahan_id uuid,
  p_jumlah integer,
  p_kecuali uuid[] DEFAULT '{}'
)
RETURNS SETOF uuid
LANGUAGE sql
VOLATILE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT t.id
  FROM public.titik_kebun t
  LEFT JOIN LATERAL (
    SELECT max(c.diminta_pada) AS terakhir
    FROM public.cek_titik c WHERE c.titik_id = t.id
  ) r ON true
  WHERE t.lahan_id = p_lahan_id
    AND t.aktif = 1
    AND NOT (t.id = ANY (p_kecuali))
  ORDER BY -ln(1 - random()) / (
    1 + least(365, coalesce(extract(epoch FROM now() - r.terakhir) / 86400, 365))
  )
  LIMIT greatest(p_jumlah, 0);
$$;

CREATE OR REPLACE FUNCTION public.kirim_permintaan_titik(
  p_garapan_id uuid,
  p_kegiatan_id uuid DEFAULT NULL
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_g public.garapan%ROWTYPE;
  v_l public.lahan%ROWTYPE;
  v_jumlah integer;
  v_akun uuid;
BEGIN
  SELECT * INTO v_g FROM public.garapan WHERE id = p_garapan_id FOR UPDATE;
  IF NOT FOUND OR v_g.status <> 'aktif' THEN RETURN 0; END IF;
  SELECT * INTO v_l FROM public.lahan WHERE id = v_g.lahan_id;
  IF NOT FOUND OR v_l.status <> 'aktif' THEN RETURN 0; END IF;

  -- Permintaan yang masih terbuka digabung, bukan ditambah.
  IF EXISTS (
    SELECT 1 FROM public.cek_titik
    WHERE garapan_id = p_garapan_id AND waktu IS NULL AND alasan IS NULL
      AND batas_pada > now()
  ) THEN
    IF p_kegiatan_id IS NOT NULL THEN
      UPDATE public.cek_titik SET kegiatan_id = p_kegiatan_id
      WHERE garapan_id = p_garapan_id AND waktu IS NULL AND alasan IS NULL
        AND batas_pada > now() AND kegiatan_id IS NULL;
    END IF;
    RETURN 0;
  END IF;

  v_akun := coalesce(v_g.penggarap_akun_id, v_l.pemilik_akun_id);
  INSERT INTO public.cek_titik (
    id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id, titik_id,
    kegiatan_id, diminta_pada, batas_pada
  )
  SELECT gen_random_uuid(), now(), v_l.pemilik_akun_id, 'server', v_l.id, v_g.id, t.id,
         p_kegiatan_id, now(), now() + interval '3 days'
  FROM public.pilih_titik_kebun(v_l.id, 3) AS t(id);
  GET DIAGNOSTICS v_jumlah = ROW_COUNT;

  IF v_jumlah > 0 THEN
    INSERT INTO public.pemberitahuan (
      id, dibuat_pada, dibuat_oleh, kode_hp, akun_id, jenis, judul, isi, rute
    ) VALUES (
      gen_random_uuid(), now(), v_l.pemilik_akun_id, 'server', v_akun, 'cek_titik',
      'Foto titik kebun',
      format('Mohon foto %s titik di %s dalam 3 hari. Nomor papannya harus terlihat.',
             v_jumlah, v_l.nama),
      '/garden/points-check'
    );
  END IF;
  RETURN v_jumlah;
END;
$$;

CREATE OR REPLACE FUNCTION public.kirim_cek_titik_bulanan()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total integer := 0;
  v_id uuid;
BEGIN
  FOR v_id IN
    SELECT g.id FROM public.garapan g
    WHERE g.status = 'aktif'
      AND NOT EXISTS (
        SELECT 1 FROM public.cek_titik c
        WHERE c.garapan_id = g.id AND c.kegiatan_id IS NULL
          AND date_trunc('month', c.diminta_pada AT TIME ZONE 'Asia/Jakarta')
            = date_trunc('month', now() AT TIME ZONE 'Asia/Jakarta')
      )
  LOOP
    v_total := v_total + public.kirim_permintaan_titik(v_id);
  END LOOP;
  RETURN v_total;
END;
$$;

CREATE OR REPLACE FUNCTION public.tandai_cek_titik_terlewat()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total integer;
BEGIN
  INSERT INTO public.pemeriksaan (
    id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id, cek_titik_id, jenis, pesan
  )
  SELECT gen_random_uuid(), now(), c.dibuat_oleh, 'server', c.lahan_id, c.garapan_id, c.id,
         'titik_terlewat',
         format('Foto titik nomor %s belum diterima. Apakah ada kendala?', t.nomor)
  FROM public.cek_titik c
  JOIN public.titik_kebun t ON t.id = c.titik_id
  WHERE c.waktu IS NULL AND c.alasan IS NULL AND c.batas_pada < now()
    AND NOT EXISTS (
      SELECT 1 FROM public.pemeriksaan p
      WHERE p.cek_titik_id = c.id AND p.jenis = 'titik_terlewat'
    );
  GET DIAGNOSTICS v_total = ROW_COUNT;
  RETURN v_total;
END;
$$;

CREATE OR REPLACE FUNCTION public.minta_titik_setelah_kegiatan()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_garapan uuid;
BEGIN
  IF NEW.status <> 'selesai'
     OR (TG_OP = 'UPDATE' AND OLD.status = 'selesai')
     OR NEW.pekerjaan !~* '([pm]upuk|(s|ny)emprot|(s|ny)iang|piringan|gawangan)' THEN
    RETURN NEW;
  END IF;
  SELECT g.id INTO v_garapan FROM public.garapan g
  WHERE g.lahan_id = NEW.lahan_id AND g.status = 'aktif'
  ORDER BY (g.penggarap_akun_id IS NOT DISTINCT FROM auth.uid()) DESC, g.mulai DESC
  LIMIT 1;
  IF v_garapan IS NOT NULL THEN
    PERFORM public.kirim_permintaan_titik(v_garapan, NEW.id);
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_minta_titik_setelah_kegiatan
  AFTER INSERT OR UPDATE OF status ON public.kegiatan_kebun
  FOR EACH ROW EXECUTE FUNCTION public.minta_titik_setelah_kegiatan();

CREATE OR REPLACE FUNCTION public.jaga_jawaban_cek_titik()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RETURN NEW; END IF;
  -- Penggabungan permintaan oleh server (kegiatan_id) berjalan di dalam trigger lain.
  IF pg_trigger_depth() > 1 THEN RETURN NEW; END IF;
  IF (to_jsonb(NEW) - 'waktu' - 'foto_path' - 'lat' - 'lng' - 'lokasi_tiruan' - 'alasan')
     IS DISTINCT FROM
     (to_jsonb(OLD) - 'waktu' - 'foto_path' - 'lat' - 'lng' - 'lokasi_tiruan' - 'alasan') THEN
    RAISE EXCEPTION 'Permintaan titik tidak dapat diubah.' USING ERRCODE = '42501';
  END IF;
  -- Jawaban hanya sekali. Yang boleh berubah sesudahnya hanya alamat foto
  -- dari HP menjadi alamat di server.
  IF (OLD.waktu IS NOT NULL OR OLD.alasan IS NOT NULL)
     AND ((to_jsonb(NEW) - 'foto_path') IS DISTINCT FROM (to_jsonb(OLD) - 'foto_path')
          OR (NEW.foto_path IS DISTINCT FROM OLD.foto_path
              AND (OLD.foto_path IS NULL OR OLD.foto_path LIKE 'cek_titik/%'))) THEN
    RAISE EXCEPTION 'Titik ini sudah dijawab.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_jaga_jawaban_cek_titik
  BEFORE UPDATE ON public.cek_titik
  FOR EACH ROW EXECUTE FUNCTION public.jaga_jawaban_cek_titik();

-- Setelah dijawab: tutup pertanyaan "terlewat" bila fotonya diambil tepat waktu
-- tetapi terlambat terkirim, dan pilih satu titik pengganti bila titiknya tidak
-- bisa didatangi.
CREATE OR REPLACE FUNCTION public.proses_jawaban_cek_titik()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF OLD.waktu IS NOT NULL OR OLD.alasan IS NOT NULL THEN RETURN NEW; END IF;

  IF (NEW.waktu IS NOT NULL AND NEW.waktu <= NEW.batas_pada) OR NEW.alasan IS NOT NULL THEN
    UPDATE public.pemeriksaan
    SET dijelaskan_pada = now(),
        penjelasan = coalesce(NEW.alasan, 'Foto diambil tepat waktu dan baru terkirim.')
    WHERE cek_titik_id = NEW.id AND jenis = 'titik_terlewat' AND dijelaskan_pada IS NULL;
  END IF;

  IF NEW.alasan IN ('terendam', 'berbahaya') AND NEW.waktu IS NULL THEN
    INSERT INTO public.cek_titik (
      id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id, titik_id,
      kegiatan_id, diminta_pada, batas_pada
    )
    SELECT gen_random_uuid(), now(), NEW.dibuat_oleh, 'server', NEW.lahan_id, NEW.garapan_id,
           t.id, NEW.kegiatan_id, now(), greatest(NEW.batas_pada, now() + interval '3 days')
    FROM public.pilih_titik_kebun(
      NEW.lahan_id, 1,
      ARRAY(SELECT c.titik_id FROM public.cek_titik c
            WHERE c.garapan_id = NEW.garapan_id
              AND c.diminta_pada > NEW.diminta_pada - interval '3 days')
    ) AS t(id);
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_proses_jawaban_cek_titik
  AFTER UPDATE ON public.cek_titik
  FOR EACH ROW EXECUTE FUNCTION public.proses_jawaban_cek_titik();

-- Fungsi server tidak boleh dipanggil langsung dari aplikasi.
REVOKE ALL ON FUNCTION public.pilih_titik_kebun(uuid, integer, uuid[]) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.kirim_permintaan_titik(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.kirim_cek_titik_bulanan() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.tandai_cek_titik_terlewat() FROM PUBLIC, anon, authenticated;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    -- 07.00 WIB tanggal 1. Jam 00.00 UTC tanggal 1 sudah tanggal 1 di Jakarta.
    PERFORM cron.schedule('bukutimbang_cek_titik_bulanan', '0 0 1 * *',
      'SELECT public.kirim_cek_titik_bulanan();');
    PERFORM cron.schedule('bukutimbang_cek_titik_terlewat', '30 1 * * *',
      'SELECT public.tandai_cek_titik_terlewat();');
  END IF;
END
$$;

-- ── 6. Folder foto baru ─────────────────────────────────────────────────────
DO $$
BEGIN
  IF to_regclass('storage.objects') IS NOT NULL THEN
    DROP POLICY IF EXISTS foto_bukti_insert_authenticated ON storage.objects;
    CREATE POLICY foto_bukti_insert_authenticated
      ON storage.objects FOR INSERT TO authenticated
      WITH CHECK (
        bucket_id = 'foto-bukti'
        AND (storage.foldername(name))[1] IN (
          'timbangan', 'panen', 'nota_luar', 'nota_lahan', 'biaya_kebun',
          'kegiatan_kebun', 'foto_kesepakatan', 'cek_lapangan', 'setoran',
          'kasbon', 'patokan_hasil', 'aturan_bagi', 'penyelesaian',
          'barang_kebun', 'cek_titik', 'kejadian_alat'
        )
        AND public.perangkat_pemanggil_aktif()
      );

    DROP POLICY IF EXISTS foto_bukti_update_authenticated ON storage.objects;
    CREATE POLICY foto_bukti_update_authenticated
      ON storage.objects FOR UPDATE TO authenticated
      USING (
        bucket_id = 'foto-bukti'
        AND (storage.foldername(name))[1] IN (
          'timbangan', 'panen', 'nota_luar', 'nota_lahan', 'biaya_kebun',
          'kegiatan_kebun', 'foto_kesepakatan', 'cek_lapangan', 'setoran',
          'kasbon', 'patokan_hasil', 'aturan_bagi', 'penyelesaian',
          'barang_kebun', 'cek_titik', 'kejadian_alat'
        )
        AND public.perangkat_pemanggil_aktif()
      )
      WITH CHECK (
        bucket_id = 'foto-bukti'
        AND public.perangkat_pemanggil_aktif()
      );
  END IF;
END
$$;

-- ── 7. Tabel baru untuk PowerSync ───────────────────────────────────────────
ALTER PUBLICATION powersync ADD TABLE
  public.tarif_kerja,
  public.pekerja_biaya,
  public.alat_kebun,
  public.kejadian_alat,
  public.titik_kebun,
  public.cek_titik;
