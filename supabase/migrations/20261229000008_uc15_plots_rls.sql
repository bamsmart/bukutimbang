-- UC-15-T6: Row-Level Security for Plantation Registration (`lahan`, `garapan`,
-- `aturan_bagi`, `kode_lahan`, worker `undangan`, and plot `riwayat_perubahan`).
--
-- Security guarantees:
-- 1. A plot owner ONLY reads/writes their own `lahan` and child rows.
--    Owner A NEVER sees Owner B's plots, even when they share the same worker (K5).
-- 2. A worker with multiple active `garapan` rows receives ALL of their own
--    tenancies, parent plots, share rules, and plot codes across different owners,
--    and can counter-approve `aturan_bagi` for their own `garapan`.
-- 3. Plot owners NEVER receive collector `nota`/`timbangan`/`buku_kas(pengepul_anggota)`.

CREATE OR REPLACE FUNCTION public.adalah_pemilik_lahan(p_lahan_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.lahan l
    WHERE l.id = p_lahan_id
      AND l.pemilik_akun_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.adalah_penggarap_lahan(p_lahan_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.garapan g
    WHERE g.lahan_id = p_lahan_id
      AND g.penggarap_akun_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.adalah_penggarap_garapan(p_garapan_id uuid)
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
  );
$$;

-- ── lahan ────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS lahan_select_owner_or_worker ON public.lahan;
CREATE POLICY lahan_select_owner_or_worker
  ON public.lahan
  FOR SELECT
  USING (
    pemilik_akun_id = auth.uid()
    OR public.adalah_penggarap_lahan(id)
  );

DROP POLICY IF EXISTS lahan_insert_owner ON public.lahan;
CREATE POLICY lahan_insert_owner
  ON public.lahan
  FOR INSERT
  WITH CHECK (pemilik_akun_id = auth.uid());

DROP POLICY IF EXISTS lahan_update_owner ON public.lahan;
CREATE POLICY lahan_update_owner
  ON public.lahan
  FOR UPDATE
  USING (pemilik_akun_id = auth.uid())
  WITH CHECK (pemilik_akun_id = auth.uid());

-- ── garapan ──────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS garapan_select_owner_or_worker ON public.garapan;
CREATE POLICY garapan_select_owner_or_worker
  ON public.garapan
  FOR SELECT
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    OR penggarap_akun_id = auth.uid()
  );

DROP POLICY IF EXISTS garapan_insert_owner ON public.garapan;
CREATE POLICY garapan_insert_owner
  ON public.garapan
  FOR INSERT
  WITH CHECK (public.adalah_pemilik_lahan(lahan_id));

DROP POLICY IF EXISTS garapan_update_owner ON public.garapan;
CREATE POLICY garapan_update_owner
  ON public.garapan
  FOR UPDATE
  USING (public.adalah_pemilik_lahan(lahan_id))
  WITH CHECK (public.adalah_pemilik_lahan(lahan_id));

-- ── aturan_bagi ──────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS aturan_bagi_select_owner_or_worker ON public.aturan_bagi;
CREATE POLICY aturan_bagi_select_owner_or_worker
  ON public.aturan_bagi
  FOR SELECT
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    OR public.adalah_penggarap_garapan(garapan_id)
  );

DROP POLICY IF EXISTS aturan_bagi_insert_owner_or_worker ON public.aturan_bagi;
CREATE POLICY aturan_bagi_insert_owner_or_worker
  ON public.aturan_bagi
  FOR INSERT
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    OR public.adalah_penggarap_garapan(garapan_id)
  );

DROP POLICY IF EXISTS aturan_bagi_update_owner_or_worker ON public.aturan_bagi;
CREATE POLICY aturan_bagi_update_owner_or_worker
  ON public.aturan_bagi
  FOR UPDATE
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    OR public.adalah_penggarap_garapan(garapan_id)
  )
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    OR public.adalah_penggarap_garapan(garapan_id)
  );

-- ── kode_lahan ───────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS kode_lahan_select_owner_or_worker ON public.kode_lahan;
CREATE POLICY kode_lahan_select_owner_or_worker
  ON public.kode_lahan
  FOR SELECT
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    OR public.adalah_penggarap_garapan(garapan_id)
  );

DROP POLICY IF EXISTS kode_lahan_insert_owner ON public.kode_lahan;
CREATE POLICY kode_lahan_insert_owner
  ON public.kode_lahan
  FOR INSERT
  WITH CHECK (public.adalah_pemilik_lahan(lahan_id));

DROP POLICY IF EXISTS kode_lahan_update_owner ON public.kode_lahan;
CREATE POLICY kode_lahan_update_owner
  ON public.kode_lahan
  FOR UPDATE
  USING (public.adalah_pemilik_lahan(lahan_id))
  WITH CHECK (public.adalah_pemilik_lahan(lahan_id));

-- ── undangan (jenis = 'penggarap') ───────────────────────────────────────────
DROP POLICY IF EXISTS undangan_penggarap_owner_select ON public.undangan;
CREATE POLICY undangan_penggarap_owner_select
  ON public.undangan
  FOR SELECT
  USING (
    jenis = 'penggarap'
    AND EXISTS (
      SELECT 1
      FROM public.garapan g
      WHERE g.id = target_id
        AND public.adalah_pemilik_lahan(g.lahan_id)
    )
  );

DROP POLICY IF EXISTS undangan_penggarap_owner_insert ON public.undangan;
CREATE POLICY undangan_penggarap_owner_insert
  ON public.undangan
  FOR INSERT
  WITH CHECK (
    jenis = 'penggarap'
    AND EXISTS (
      SELECT 1
      FROM public.garapan g
      WHERE g.id = target_id
        AND public.adalah_pemilik_lahan(g.lahan_id)
    )
  );

DROP POLICY IF EXISTS undangan_penggarap_owner_update ON public.undangan;
CREATE POLICY undangan_penggarap_owner_update
  ON public.undangan
  FOR UPDATE
  USING (
    jenis = 'penggarap'
    AND EXISTS (
      SELECT 1
      FROM public.garapan g
      WHERE g.id = target_id
        AND public.adalah_pemilik_lahan(g.lahan_id)
    )
  )
  WITH CHECK (
    jenis = 'penggarap'
    AND EXISTS (
      SELECT 1
      FROM public.garapan g
      WHERE g.id = target_id
        AND public.adalah_pemilik_lahan(g.lahan_id)
    )
  );

-- ── riwayat_perubahan (plot history: area changes & account detach) ──────────
DROP POLICY IF EXISTS riwayat_perubahan_plot_owner_select ON public.riwayat_perubahan;
CREATE POLICY riwayat_perubahan_plot_owner_select
  ON public.riwayat_perubahan
  FOR SELECT
  USING (
    lahan_id IS NOT NULL
    AND public.adalah_pemilik_lahan(lahan_id)
  );

DROP POLICY IF EXISTS riwayat_perubahan_plot_owner_insert ON public.riwayat_perubahan;
CREATE POLICY riwayat_perubahan_plot_owner_insert
  ON public.riwayat_perubahan
  FOR INSERT
  WITH CHECK (
    lahan_id IS NOT NULL
    AND public.adalah_pemilik_lahan(lahan_id)
  );
