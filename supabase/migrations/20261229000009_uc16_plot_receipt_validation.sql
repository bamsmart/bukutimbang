-- UC-16-T6: Server-side validation of plot code, commodity, tenancy status,
-- and authoritative share rule when `nota_lahan` is uploaded by a collector.
--
-- Guarantees:
-- 1. Rejects dead/disabled `kode_lahan`, inactive `garapan`, or inactive `lahan`.
--    Rejected upload enters collector's "Perlu tindakan" queue while the
--    collector's `nota` remains valid.
-- 2. Rejects mismatched commodity between collector `bisnis` and `lahan`.
-- 3. If the QR carried a stale `bagian_pemilik_bp` compared to the active
--    approved `aturan_bagi` on `nota_lahan.tanggal`, server recalculates
--    `bagian_pemilik` and `bagian_penggarap` per R4 and logs a `pemeriksaan`
--    (`jenis = 'aturan_qr_usang'`) to alert all parties.
-- 4. Collector can INSERT `nota_lahan` (and `buku_kas` `bagian_pemilik`),
--    but NEVER SELECT plot history.

CREATE OR REPLACE FUNCTION public.bulat_setengah_ke_atas(p_a bigint, p_b bigint)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_b <= 0 THEN NULL
    WHEN p_a = 0 THEN 0
    WHEN p_a > 0 THEN (2 * p_a + p_b) / (2 * p_b)
    ELSE -((2 * (-p_a) + p_b) / (2 * p_b))
  END;
$$;

CREATE OR REPLACE FUNCTION public.hitung_bagian_pemilik_r4(
  p_nilai bigint,
  p_bp integer
)
RETURNS bigint
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN p_nilai IS NULL THEN NULL
    WHEN p_bp = 3333 THEN public.bulat_setengah_ke_atas(p_nilai, 3)
    WHEN p_bp = 6667 THEN public.bulat_setengah_ke_atas(p_nilai * 2, 3)
    ELSE public.bulat_setengah_ke_atas(p_nilai * p_bp, 10000)
  END;
$$;

CREATE OR REPLACE FUNCTION public.validasi_nota_lahan_pengepul()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_lahan public.lahan%ROWTYPE;
  v_garapan public.garapan%ROWTYPE;
  v_kode_aktif boolean;
  v_bisnis_komoditas text;
  v_bisnis_pemilik uuid;
  v_bp integer;
  v_bagian_benar bigint;
BEGIN
  IF NEW.label_sumber <> 'dari_pengepul' THEN
    RETURN NEW;
  END IF;

  SELECT * INTO v_lahan FROM public.lahan WHERE id = NEW.lahan_id;
  IF NOT FOUND OR v_lahan.status <> 'aktif' THEN
    RAISE EXCEPTION 'kode_mati_atau_lahan_berhenti: lahan tidak aktif'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT * INTO v_garapan FROM public.garapan WHERE id = NEW.garapan_id;
  IF NOT FOUND OR v_garapan.lahan_id <> NEW.lahan_id OR v_garapan.status <> 'aktif' THEN
    RAISE EXCEPTION 'garapan_berhenti: garapan tidak aktif'
      USING ERRCODE = 'P0001';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.kode_lahan k
    WHERE k.lahan_id = NEW.lahan_id
      AND k.garapan_id = NEW.garapan_id
      AND k.aktif = 1
      AND k.dimatikan_pada IS NULL
  ) INTO v_kode_aktif;

  IF NOT v_kode_aktif THEN
    RAISE EXCEPTION 'kode_mati: kode lahan sudah dimatikan'
      USING ERRCODE = 'P0001';
  END IF;

  IF NEW.nota_id IS NOT NULL THEN
    SELECT b.komoditas, b.pemilik_akun_id
      INTO v_bisnis_komoditas, v_bisnis_pemilik
    FROM public.nota n
    JOIN public.bisnis b ON b.id = n.bisnis_id
    WHERE n.id = NEW.nota_id;

    IF v_bisnis_komoditas IS NOT NULL AND v_bisnis_komoditas <> v_lahan.komoditas THEN
      RAISE EXCEPTION 'komoditas_tidak_cocok: bisnis % berbeda dengan lahan %',
        v_bisnis_komoditas, v_lahan.komoditas
        USING ERRCODE = 'P0001';
    END IF;

    -- Mark `pihak_sama = 1` when collector is also owner or worker of this plot.
    IF v_bisnis_pemilik IS NOT NULL AND (
      v_bisnis_pemilik = v_lahan.pemilik_akun_id
      OR v_bisnis_pemilik = v_garapan.penggarap_akun_id
    ) THEN
      NEW.pihak_sama := 1;
    END IF;
  END IF;

  -- Check authoritative active share rule on `NEW.tanggal`.
  SELECT ab.bagian_pemilik_bp INTO v_bp
  FROM public.aturan_bagi ab
  WHERE ab.garapan_id = NEW.garapan_id
    AND ab.disetujui_pemilik_pada IS NOT NULL
    AND ab.disetujui_penggarap_pada IS NOT NULL
    AND ab.berlaku_dari <= NEW.tanggal
  ORDER BY ab.berlaku_dari DESC, ab.dibuat_pada DESC
  LIMIT 1;

  IF v_bp IS NOT NULL AND NEW.nilai IS NOT NULL THEN
    v_bagian_benar := public.hitung_bagian_pemilik_r4(NEW.nilai, v_bp);
    IF NEW.bagian_pemilik IS DISTINCT FROM v_bagian_benar THEN
      NEW.bagian_pemilik := v_bagian_benar;
      NEW.bagian_penggarap := NEW.nilai - v_bagian_benar;

      INSERT INTO public.pemeriksaan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, nota_lahan_id,
        jenis, pesan
      ) VALUES (
        gen_random_uuid(),
        now(),
        NEW.dibuat_oleh,
        NEW.kode_hp,
        NEW.lahan_id,
        NEW.garapan_id,
        NEW.id,
        'aturan_qr_usang',
        'Aturan bagi hasil di kode QR sudah berubah. Server memakai aturan aktif terbaru.'
      );
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validasi_nota_lahan_pengepul ON public.nota_lahan;
CREATE TRIGGER trg_validasi_nota_lahan_pengepul
  BEFORE INSERT ON public.nota_lahan
  FOR EACH ROW
  EXECUTE FUNCTION public.validasi_nota_lahan_pengepul();

-- Collector insert-only RLS for `nota_lahan` from their own business `nota`.
-- Collector NEVER gets SELECT access to plot history via this policy.
DROP POLICY IF EXISTS nota_lahan_insert_from_collector ON public.nota_lahan;
CREATE POLICY nota_lahan_insert_from_collector
  ON public.nota_lahan
  FOR INSERT
  WITH CHECK (
    label_sumber = 'dari_pengepul'
    AND nota_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.nota n
      JOIN public.bisnis b ON b.id = n.bisnis_id
      WHERE n.id = nota_id
        AND b.pemilik_akun_id = auth.uid()
    )
  );
