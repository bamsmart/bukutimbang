-- UC-01-T5 & UC-01-T6: Row Level Security policies for `akun` and `perangkat`
-- Rules:
-- 1. Account A can never read or modify Account B's `akun` or `perangkat` rows.
-- 2. A device whose `dikeluarkan_pada` is NOT NULL cannot read or write data.

CREATE OR REPLACE FUNCTION public.perangkat_aktif(p_kode_hp text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT NOT EXISTS (
    SELECT 1
    FROM public.perangkat p
    WHERE p.akun_id = auth.uid()
      AND p.kode_hp = p_kode_hp
      AND p.dikeluarkan_pada IS NOT NULL
  );
$$;

CREATE OR REPLACE FUNCTION public.perangkat_pemanggil_aktif()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT public.perangkat_aktif(
    COALESCE(
      current_setting('request.headers', true)::jsonb ->> 'x-kode-hp',
      ''
    )
  );
$$;

-- ── `akun`: owner-only access, blocked if caller device is revoked ─────────

CREATE POLICY akun_select_owner
  ON public.akun
  FOR SELECT
  TO authenticated
  USING (
    id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY akun_insert_owner
  ON public.akun
  FOR INSERT
  TO authenticated
  WITH CHECK (
    id = auth.uid()
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY akun_update_owner
  ON public.akun
  FOR UPDATE
  TO authenticated
  USING (
    id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    id = auth.uid()
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `perangkat`: owner-only access, blocked if caller device is revoked ────

CREATE POLICY perangkat_select_owner
  ON public.perangkat
  FOR SELECT
  TO authenticated
  USING (
    akun_id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY perangkat_insert_owner
  ON public.perangkat
  FOR INSERT
  TO authenticated
  WITH CHECK (
    akun_id = auth.uid()
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY perangkat_update_owner
  ON public.perangkat
  FOR UPDATE
  TO authenticated
  USING (
    akun_id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    akun_id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );
