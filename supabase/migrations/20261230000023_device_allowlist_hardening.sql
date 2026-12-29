-- ENH-20: Harden `perangkat_pemanggil_aktif()` to an explicit allowlist.
--
-- Previously `perangkat_pemanggil_aktif()` only denied callers whose
-- `x-kode-hp` matched a revoked device, allowing a revoked phone to bypass the
-- check simply by omitting the `x-kode-hp` header.
--
-- New allowlist rule:
-- 1. Caller MUST supply a non-empty `x-kode-hp` header AND have a matching
--    active (dikeluarkan_pada IS NULL) row in `public.perangkat` for `auth.uid()`,
--    OR be bootstrapping their very first device registration when the account
--    has zero rows in `public.perangkat` yet.
-- 2. Any revoked device (`dikeluarkan_pada IS NOT NULL`) is always rejected.

CREATE OR REPLACE FUNCTION public.perangkat_aktif(p_kode_hp text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT
    p_kode_hp IS NOT NULL
    AND length(trim(p_kode_hp)) > 0
    AND (
      -- Existing registered and active device for this account:
      EXISTS (
        SELECT 1
        FROM public.perangkat p
        WHERE p.akun_id = auth.uid()
          AND p.kode_hp = trim(p_kode_hp)
          AND p.dikeluarkan_pada IS NULL
      )
      -- Or first-time bootstrap when this account has no registered devices yet
      -- (and the device code itself is not revoked):
      OR NOT EXISTS (
        SELECT 1
        FROM public.perangkat p
        WHERE p.akun_id = auth.uid()
      )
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
