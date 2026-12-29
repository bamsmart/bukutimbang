-- UC-04-T5: Row Level Security policies for `bisnis`, `tempat`, `kualitas`,
-- `peran_pengguna`, and `riwayat_perubahan`.
-- Collector A can never read or write Collector B's business data.
-- Revoked devices (`dikeluarkan_pada IS NOT NULL`) are blocked.

CREATE OR REPLACE FUNCTION public.adalah_pemilik_bisnis(p_bisnis_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.bisnis b
    WHERE b.id = p_bisnis_id
      AND b.pemilik_akun_id = auth.uid()
  );
$$;

-- ── `bisnis` ───────────────────────────────────────────────────────────────

CREATE POLICY bisnis_select_owner
  ON public.bisnis
  FOR SELECT
  TO authenticated
  USING (
    pemilik_akun_id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY bisnis_insert_owner
  ON public.bisnis
  FOR INSERT
  TO authenticated
  WITH CHECK (
    pemilik_akun_id = auth.uid()
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY bisnis_update_owner
  ON public.bisnis
  FOR UPDATE
  TO authenticated
  USING (
    pemilik_akun_id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    pemilik_akun_id = auth.uid()
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `tempat` ───────────────────────────────────────────────────────────────

CREATE POLICY tempat_owner_all
  ON public.tempat
  FOR ALL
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

-- ── `kualitas` ─────────────────────────────────────────────────────────────

CREATE POLICY kualitas_owner_all
  ON public.kualitas
  FOR ALL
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

-- ── `peran_pengguna` ───────────────────────────────────────────────────────

CREATE POLICY peran_pengguna_owner_all
  ON public.peran_pengguna
  FOR ALL
  TO authenticated
  USING (
    (public.adalah_pemilik_bisnis(bisnis_id) OR akun_id = auth.uid())
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `riwayat_perubahan` (bisnis-scoped) ────────────────────────────────────

CREATE POLICY riwayat_perubahan_bisnis_owner_select
  ON public.riwayat_perubahan
  FOR SELECT
  TO authenticated
  USING (
    bisnis_id IS NOT NULL
    AND public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY riwayat_perubahan_bisnis_owner_insert
  ON public.riwayat_perubahan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bisnis_id IS NOT NULL
    AND public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );
