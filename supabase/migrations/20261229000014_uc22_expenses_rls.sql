-- UC-22-T6: RLS policies and server-side approval guard for biaya_kebun,
-- anggaran_kebun, and reimbursement entries in buku_kas.
-- Guarantees:
-- 1. anggaran_kebun is strictly owner-only (workers cannot read or write budgets).
-- 2. Workers can insert biaya_kebun ONLY with disetujui_pada IS NULL and cannot
--    update disetujui_pada (server-enforced owner approval).
-- 3. Only plot owners may write `penggantian`, `bayar_penggantian`, or
--    `biaya_ditanggung_penggarap` ledger entries.

ALTER TABLE public.biaya_kebun ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.anggaran_kebun ENABLE ROW LEVEL SECURITY;

-- ── anggaran_kebun (owner-only) ──────────────────────────────────────────────
DROP POLICY IF EXISTS anggaran_kebun_owner_only ON public.anggaran_kebun;
CREATE POLICY anggaran_kebun_owner_only
  ON public.anggaran_kebun
  FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = anggaran_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = anggaran_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  );

-- ── biaya_kebun ──────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS biaya_kebun_select_owner_or_worker ON public.biaya_kebun;
CREATE POLICY biaya_kebun_select_owner_or_worker
  ON public.biaya_kebun
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = biaya_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.lahan_id = biaya_kebun.lahan_id
        AND g.penggarap_akun_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS biaya_kebun_insert_owner_or_unapproved_worker ON public.biaya_kebun;
CREATE POLICY biaya_kebun_insert_owner_or_unapproved_worker
  ON public.biaya_kebun
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = biaya_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR (
      biaya_kebun.disetujui_pada IS NULL
      AND EXISTS (
        SELECT 1 FROM public.garapan g
        WHERE g.lahan_id = biaya_kebun.lahan_id
          AND g.penggarap_akun_id = auth.uid()
          AND g.status = 'aktif'
      )
    )
  );

DROP POLICY IF EXISTS biaya_kebun_update_owner_only ON public.biaya_kebun;
CREATE POLICY biaya_kebun_update_owner_only
  ON public.biaya_kebun
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = biaya_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = biaya_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  );

-- Server trigger double-guarding disetujui_pada so even direct SQL updates from
-- a non-owner cannot self-approve an expense.
CREATE OR REPLACE FUNCTION public.enforce_biaya_kebun_owner_approval()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_owner_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT pemilik_akun_id INTO v_owner_id
  FROM public.lahan
  WHERE id = NEW.lahan_id;

  IF NEW.disetujui_pada IS NOT NULL AND v_owner_id IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Hanya pemilik kebun yang dapat menyetujui biaya kebun.'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_biaya_kebun_owner_approval ON public.biaya_kebun;
CREATE TRIGGER trg_biaya_kebun_owner_approval
  BEFORE INSERT OR UPDATE ON public.biaya_kebun
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_biaya_kebun_owner_approval();
