-- UC-17-T7: Row-Level Security for harvest & external sale tables
-- (`panen`, `panen_nota`, `nota_luar`, `nota_lahan`, `pemeriksaan`).
--
-- Security guarantees:
-- 1. Stopped worker NEVER receives or writes rows dated after `garapan.berhenti`.
-- 2. Plot owner ONLY receives rows matching their own `lahan_id` — NEVER rows
--    belonging to another owner's plot even when they share `kelompok_nota_id` (K6).
-- 3. Collector NEVER receives `panen`, `panen_nota`, `nota_luar`, or `pemeriksaan`.

CREATE OR REPLACE FUNCTION public.penggarap_boleh_akses_pada_tanggal(
  p_garapan_id uuid,
  p_tanggal date
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.garapan g
    WHERE g.id = p_garapan_id
      AND g.penggarap_akun_id = auth.uid()
      AND (g.berhenti IS NULL OR p_tanggal <= g.berhenti::date)
  );
$$;

-- ── `panen` ────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS panen_select_owner ON public.panen;
CREATE POLICY panen_select_owner
  ON public.panen FOR SELECT TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS panen_select_worker ON public.panen;
CREATE POLICY panen_select_worker
  ON public.panen FOR SELECT TO authenticated
  USING (
    public.penggarap_boleh_akses_pada_tanggal(garapan_id, (waktu AT TIME ZONE 'Asia/Jakarta')::date)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS panen_insert_owner_or_worker ON public.panen;
CREATE POLICY panen_insert_owner_or_worker
  ON public.panen FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.penggarap_boleh_akses_pada_tanggal(garapan_id, (waktu AT TIME ZONE 'Asia/Jakarta')::date)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS panen_update_owner_or_worker ON public.panen;
CREATE POLICY panen_update_owner_or_worker
  ON public.panen FOR UPDATE TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.penggarap_boleh_akses_pada_tanggal(garapan_id, (waktu AT TIME ZONE 'Asia/Jakarta')::date)
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `nota_luar` ────────────────────────────────────────────────────────────
-- Owner isolation strictly by `lahan_id` (NEVER by `kelompok_nota_id`).
DROP POLICY IF EXISTS nota_luar_select_owner ON public.nota_luar;
CREATE POLICY nota_luar_select_owner
  ON public.nota_luar FOR SELECT TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS nota_luar_select_worker ON public.nota_luar;
CREATE POLICY nota_luar_select_worker
  ON public.nota_luar FOR SELECT TO authenticated
  USING (
    public.penggarap_boleh_akses_pada_tanggal(garapan_id, tanggal::date)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS nota_luar_insert_owner_or_worker ON public.nota_luar;
CREATE POLICY nota_luar_insert_owner_or_worker
  ON public.nota_luar FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.penggarap_boleh_akses_pada_tanggal(garapan_id, tanggal::date)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `nota_lahan` (owner & worker read + worker external insert/cancel) ────
DROP POLICY IF EXISTS nota_lahan_select_owner ON public.nota_lahan;
CREATE POLICY nota_lahan_select_owner
  ON public.nota_lahan FOR SELECT TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS nota_lahan_select_worker ON public.nota_lahan;
CREATE POLICY nota_lahan_select_worker
  ON public.nota_lahan FOR SELECT TO authenticated
  USING (
    public.penggarap_boleh_akses_pada_tanggal(garapan_id, tanggal::date)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS nota_lahan_insert_worker_or_owner ON public.nota_lahan;
CREATE POLICY nota_lahan_insert_worker_or_owner
  ON public.nota_lahan FOR INSERT TO authenticated
  WITH CHECK (
    label_sumber = 'dicatat_sendiri'
    AND (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.penggarap_boleh_akses_pada_tanggal(garapan_id, tanggal::date)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `panen_nota` ───────────────────────────────────────────────────────────
DROP POLICY IF EXISTS panen_nota_select_owner ON public.panen_nota;
CREATE POLICY panen_nota_select_owner
  ON public.panen_nota FOR SELECT TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS panen_nota_select_worker ON public.panen_nota;
CREATE POLICY panen_nota_select_worker
  ON public.panen_nota FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.panen p
      WHERE p.id = panen_nota.panen_id
        AND public.penggarap_boleh_akses_pada_tanggal(p.garapan_id, (p.waktu AT TIME ZONE 'Asia/Jakarta')::date)
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS panen_nota_insert_owner_or_worker ON public.panen_nota;
CREATE POLICY panen_nota_insert_owner_or_worker
  ON public.panen_nota FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR EXISTS (
        SELECT 1
        FROM public.panen p
        WHERE p.id = panen_nota.panen_id
          AND public.penggarap_boleh_akses_pada_tanggal(p.garapan_id, (p.waktu AT TIME ZONE 'Asia/Jakarta')::date)
      )
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `pemeriksaan` ──────────────────────────────────────────────────────────
DROP POLICY IF EXISTS pemeriksaan_select_owner ON public.pemeriksaan;
CREATE POLICY pemeriksaan_select_owner
  ON public.pemeriksaan FOR SELECT TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS pemeriksaan_select_worker ON public.pemeriksaan;
CREATE POLICY pemeriksaan_select_worker
  ON public.pemeriksaan FOR SELECT TO authenticated
  USING (
    public.penggarap_boleh_akses_pada_tanggal(garapan_id, (dibuat_pada AT TIME ZONE 'Asia/Jakarta')::date)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS pemeriksaan_insert_owner_or_worker ON public.pemeriksaan;
CREATE POLICY pemeriksaan_insert_owner_or_worker
  ON public.pemeriksaan FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.penggarap_boleh_akses_pada_tanggal(garapan_id, (dibuat_pada AT TIME ZONE 'Asia/Jakarta')::date)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );
