-- UC-10-T5: Row Level Security and append-only rules for `buku_kas`
-- (`pengepul_anggota`) and `foto_kesepakatan`.
--
-- Security & accounting guarantees (`docs/skema-data.md`, UC-10):
-- 1. `buku_kas` is strictly append-only (enforced by `trg_buku_kas_hanya_tambah`
--    in migration 20261229000004 AND by having ONLY SELECT + INSERT policies;
--    no UPDATE or DELETE policies exist).
-- 2. Collector business owners can read and append ONLY `buku = 'pengepul_anggota'`
--    rows for their own `bisnis_id`.
-- 3. Plot owners and workers NEVER receive or read `pengepul_anggota` rows from
--    `buku_kas` or collector `foto_kesepakatan` rows (enforced both here and in
--    `powersync/sync-rules.yaml`).
-- 4. `foto_kesepakatan` is append-only (`Hanya bisa ditambah` in `skema-data.md`):
--    UPDATE and DELETE are rejected by trigger and RLS.
-- 5. A single `buku_kas` row cannot be reversed twice (`membalik_id` uniqueness
--    enforced via partial unique index).

-- ── 1. Prevent reversing the same `buku_kas` row twice ─────────────────────
CREATE UNIQUE INDEX IF NOT EXISTS idx_buku_kas_membalik_unik
  ON public.buku_kas (membalik_id)
  WHERE membalik_id IS NOT NULL;

-- ── 2. Append-only trigger on `foto_kesepakatan` ───────────────────────────
CREATE OR REPLACE FUNCTION public.jaga_foto_kesepakatan_hanya_tambah()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION 'foto_kesepakatan hanya boleh ditambah, tidak boleh diubah atau dihapus'
    USING ERRCODE = 'check_violation';
END;
$$;

DROP TRIGGER IF EXISTS trg_foto_kesepakatan_hanya_tambah ON public.foto_kesepakatan;
CREATE TRIGGER trg_foto_kesepakatan_hanya_tambah
  BEFORE UPDATE OR DELETE ON public.foto_kesepakatan
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_foto_kesepakatan_hanya_tambah();

-- ── 3. RLS policies for `buku_kas` (collector book `pengepul_anggota`) ─────
CREATE POLICY buku_kas_collector_select
  ON public.buku_kas
  FOR SELECT
  TO authenticated
  USING (
    buku = 'pengepul_anggota'
    AND bisnis_id IS NOT NULL
    AND public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY buku_kas_collector_insert
  ON public.buku_kas
  FOR INSERT
  TO authenticated
  WITH CHECK (
    buku = 'pengepul_anggota'
    AND bisnis_id IS NOT NULL
    AND public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 4. RLS policies for `foto_kesepakatan` (collector direct debt photos) ──
CREATE POLICY foto_kesepakatan_collector_select
  ON public.foto_kesepakatan
  FOR SELECT
  TO authenticated
  USING (
    bisnis_id IS NOT NULL
    AND buku_kas_id IS NOT NULL
    AND lahan_id IS NULL
    AND public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY foto_kesepakatan_collector_insert
  ON public.foto_kesepakatan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bisnis_id IS NOT NULL
    AND buku_kas_id IS NOT NULL
    AND lahan_id IS NULL
    AND public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );
