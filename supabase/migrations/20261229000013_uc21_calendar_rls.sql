-- UC-21-T6: RLS policies for jadwal_kebun and kegiatan_kebun.
-- Cross-plot isolation: users only read/write plots they own or actively work on.
-- Only the plot owner may insert/update/delete jadwal_kebun (prevents workers
-- from changing recurrence intervals).

ALTER TABLE public.jadwal_kebun ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.kegiatan_kebun ENABLE ROW LEVEL SECURITY;

-- ── jadwal_kebun ─────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS jadwal_kebun_select_owner_or_worker ON public.jadwal_kebun;
CREATE POLICY jadwal_kebun_select_owner_or_worker
  ON public.jadwal_kebun
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = jadwal_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.lahan_id = jadwal_kebun.lahan_id
        AND g.penggarap_akun_id = auth.uid()
        AND g.status = 'aktif'
    )
  );

DROP POLICY IF EXISTS jadwal_kebun_insert_owner_only ON public.jadwal_kebun;
CREATE POLICY jadwal_kebun_insert_owner_only
  ON public.jadwal_kebun
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = jadwal_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS jadwal_kebun_update_owner_only ON public.jadwal_kebun;
CREATE POLICY jadwal_kebun_update_owner_only
  ON public.jadwal_kebun
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = jadwal_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = jadwal_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  );

-- ── kegiatan_kebun ───────────────────────────────────────────────────────────
DROP POLICY IF EXISTS kegiatan_kebun_select_owner_or_worker ON public.kegiatan_kebun;
CREATE POLICY kegiatan_kebun_select_owner_or_worker
  ON public.kegiatan_kebun
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = kegiatan_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.lahan_id = kegiatan_kebun.lahan_id
        AND g.penggarap_akun_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS kegiatan_kebun_insert_owner_or_active_worker ON public.kegiatan_kebun;
CREATE POLICY kegiatan_kebun_insert_owner_or_active_worker
  ON public.kegiatan_kebun
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = kegiatan_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.lahan_id = kegiatan_kebun.lahan_id
        AND g.penggarap_akun_id = auth.uid()
        AND g.status = 'aktif'
    )
  );

DROP POLICY IF EXISTS kegiatan_kebun_update_owner_or_active_worker ON public.kegiatan_kebun;
CREATE POLICY kegiatan_kebun_update_owner_or_active_worker
  ON public.kegiatan_kebun
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = kegiatan_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.lahan_id = kegiatan_kebun.lahan_id
        AND g.penggarap_akun_id = auth.uid()
        AND g.status = 'aktif'
    )
  );
