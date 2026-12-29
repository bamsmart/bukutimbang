-- UC-25-T1 & UC-25-T3: Read-only Row Level Security policies for the member
-- role (`anggota`) across one or more collector businesses, plus Supabase
-- Realtime publication for live draft weighing updates.
--
-- Security guarantees (`docs/usecase/UC-25-halaman-anggota.md`, K1):
-- 1. Member A and Member B in the same business: Member A can ONLY read rows
--    belonging to an `anggota` record where `anggota.akun_id = auth.uid()`.
--    Member B's `anggota`, `nota`, `timbangan`, `potongan_timbangan`, and
--    `buku_kas` rows are never visible to Member A.
-- 2. Member in multiple businesses: `anggota` can have multiple rows with the
--    same `akun_id` across different `bisnis_id` values; all of them are
--    readable by that member and isolated from other members in each business.
-- 3. Strictly read-only: NO INSERT, UPDATE, or DELETE policies are granted to
--    the member role on `bisnis`, `sesi_timbang`, `nota`, `timbangan`,
--    `potongan_timbangan`, `kualitas`, or `buku_kas`.
-- 4. Unlinking a member (`anggota.akun_id = NULL`) revokes access immediately.
-- 5. Plot owners' `penggarap_pemilik` ledger rows are never exposed here
--    because `buku_kas_select_member` requires `buku = 'pengepul_anggota'`.

CREATE OR REPLACE FUNCTION public.adalah_anggota_milik_sendiri(p_anggota_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.anggota a
    WHERE a.id = p_anggota_id
      AND a.akun_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.adalah_anggota_di_bisnis(p_bisnis_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.anggota a
    WHERE a.bisnis_id = p_bisnis_id
      AND a.akun_id = auth.uid()
  );
$$;

-- ── `bisnis`: read-only metadata for businesses where caller is a linked member
DROP POLICY IF EXISTS bisnis_select_member ON public.bisnis;
CREATE POLICY bisnis_select_member
  ON public.bisnis
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_anggota_di_bisnis(id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `kualitas`: read-only quality names for businesses where caller is a member
DROP POLICY IF EXISTS kualitas_select_member ON public.kualitas;
CREATE POLICY kualitas_select_member
  ON public.kualitas
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_anggota_di_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `sesi_timbang`: read-only sessions that contain at least one receipt of caller
DROP POLICY IF EXISTS sesi_timbang_select_member ON public.sesi_timbang;
CREATE POLICY sesi_timbang_select_member
  ON public.sesi_timbang
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.nota n
      JOIN public.anggota a ON a.id = n.anggota_id
      WHERE n.sesi_id = sesi_timbang.id
        AND a.akun_id = auth.uid()
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `nota`: read-only receipts belonging strictly to caller's `anggota_id`
-- Includes draft receipts (`status = 'draf'`) so live weighing appears in
-- Realtime while clearly marked "sedang ditimbang" and not yet final.
DROP POLICY IF EXISTS nota_select_member ON public.nota;
CREATE POLICY nota_select_member
  ON public.nota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_anggota_milik_sendiri(anggota_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `timbangan`: read-only weighing items belonging strictly to caller's receipts
DROP POLICY IF EXISTS timbangan_select_member ON public.timbangan;
CREATE POLICY timbangan_select_member
  ON public.timbangan
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.nota n
      JOIN public.anggota a ON a.id = n.anggota_id
      WHERE n.id = timbangan.nota_id
        AND a.akun_id = auth.uid()
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `potongan_timbangan`: read-only deduction lines on caller's weighing items
DROP POLICY IF EXISTS potongan_timbangan_select_member ON public.potongan_timbangan;
CREATE POLICY potongan_timbangan_select_member
  ON public.potongan_timbangan
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.timbangan t
      JOIN public.nota n ON n.id = t.nota_id
      JOIN public.anggota a ON a.id = n.anggota_id
      WHERE t.id = potongan_timbangan.timbangan_id
        AND a.akun_id = auth.uid()
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `buku_kas`: read-only collector-member ledger strictly for caller's `anggota_id`
DROP POLICY IF EXISTS buku_kas_select_member ON public.buku_kas;
CREATE POLICY buku_kas_select_member
  ON public.buku_kas
  FOR SELECT
  TO authenticated
  USING (
    buku = 'pengepul_anggota'
    AND anggota_id IS NOT NULL
    AND public.adalah_anggota_milik_sendiri(anggota_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── Supabase Realtime publication for live weighing & balance updates (UC-25-T3)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'nota'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.nota;
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'timbangan'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.timbangan;
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime'
        AND schemaname = 'public'
        AND tablename = 'buku_kas'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.buku_kas;
    END IF;
  END IF;
END;
$$;
