-- UC-13-T6 (K5): Enforce that at most ONE non-draft correction receipt can
-- target any given original receipt (`mengoreksi_nota_id`).
--
-- If two offline devices both correct the same locked receipt, the first
-- upload to reach Postgres succeeds; the second upload violates
-- `idx_nota_satu_koreksi` (SQLSTATE 23505) and is routed by the client sync
-- connector into `kiriman_ditolak` ("Perlu tindakan"), preventing double
-- accounting.

CREATE UNIQUE INDEX IF NOT EXISTS idx_nota_satu_koreksi
  ON public.nota (mengoreksi_nota_id)
  WHERE mengoreksi_nota_id IS NOT NULL
    AND status <> 'draf';
