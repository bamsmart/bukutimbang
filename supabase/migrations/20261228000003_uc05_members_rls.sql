-- UC-05-T6 & UC-05-T7: Row Level Security policies for `anggota` and `undangan`.
--
-- Security guarantees:
-- 1. Members of Business B are never readable or writable by Collector A.
-- 2. Members are never deleted (only deactivated via `aktif = 0`).
-- 3. A linked member account can only read its own `anggota` row while
--    `akun_id = auth.uid()`. Once the collector unlinks the account
--    (`akun_id = NULL`), server-side access is revoked immediately (K4).
-- 4. Invitations (`undangan`) are strictly scoped to the owner of the target
--    member's business (or target plot for `penggarap`).

CREATE OR REPLACE FUNCTION public.adalah_pemilik_target_undangan(
  p_jenis text,
  p_target_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT CASE
    WHEN p_jenis = 'anggota' THEN EXISTS (
      SELECT 1
      FROM public.anggota a
      WHERE a.id = p_target_id
        AND public.adalah_pemilik_bisnis(a.bisnis_id)
    )
    WHEN p_jenis = 'penggarap' THEN EXISTS (
      SELECT 1
      FROM public.garapan g
      JOIN public.lahan l ON l.id = g.lahan_id
      WHERE g.id = p_target_id
        AND l.pemilik_akun_id = auth.uid()
    )
    ELSE false
  END;
$$;

-- ── `anggota` ──────────────────────────────────────────────────────────────
-- No DELETE policy: members are only deactivated (`aktif = 0`).

CREATE POLICY anggota_select_owner_or_self
  ON public.anggota
  FOR SELECT
  TO authenticated
  USING (
    (
      public.adalah_pemilik_bisnis(bisnis_id)
      OR akun_id = auth.uid()
    )
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY anggota_insert_owner
  ON public.anggota
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY anggota_update_owner
  ON public.anggota
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `undangan` ─────────────────────────────────────────────────────────────
-- No DELETE policy: expired/used invitations remain for auditability.

CREATE POLICY undangan_select_target_owner
  ON public.undangan
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_target_undangan(jenis, target_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY undangan_insert_target_owner
  ON public.undangan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_target_undangan(jenis, target_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY undangan_update_target_owner
  ON public.undangan
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_pemilik_target_undangan(jenis, target_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_target_undangan(jenis, target_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );
