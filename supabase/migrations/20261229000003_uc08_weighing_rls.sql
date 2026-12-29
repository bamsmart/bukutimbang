-- UC-08-T8: Row Level Security policies for `sesi_timbang`, `nota`,
-- `timbangan`, and `potongan_timbangan`.
--
-- Security guarantees:
-- 1. Collector business tables are isolated strictly by `bisnis_id` owner.
-- 2. Plot owners never receive or read `nota`, `timbangan`, or
--    `potongan_timbangan` (enforced both here and in PowerSync sync rules).
-- 3. Draft receipts can be deleted only while `status = 'draf'`. Locked
--    receipts are further protected by immutability triggers in UC-09-T2.

-- ── `sesi_timbang` ─────────────────────────────────────────────────────────
CREATE POLICY sesi_timbang_select_owner
  ON public.sesi_timbang
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY sesi_timbang_insert_owner
  ON public.sesi_timbang
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY sesi_timbang_update_owner
  ON public.sesi_timbang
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

-- ── `nota` ─────────────────────────────────────────────────────────────────
CREATE POLICY nota_select_owner
  ON public.nota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY nota_insert_owner
  ON public.nota
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY nota_update_owner
  ON public.nota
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

CREATE POLICY nota_delete_draft_owner
  ON public.nota
  FOR DELETE
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND status = 'draf'
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `timbangan` ────────────────────────────────────────────────────────────
CREATE POLICY timbangan_select_owner
  ON public.timbangan
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY timbangan_insert_owner
  ON public.timbangan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY timbangan_update_owner
  ON public.timbangan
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

CREATE POLICY timbangan_delete_draft_owner
  ON public.timbangan
  FOR DELETE
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND EXISTS (
      SELECT 1 FROM public.nota n
      WHERE n.id = nota_id AND n.status = 'draf'
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `potongan_timbangan` ───────────────────────────────────────────────────
CREATE POLICY potongan_timbangan_select_owner
  ON public.potongan_timbangan
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY potongan_timbangan_insert_owner
  ON public.potongan_timbangan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY potongan_timbangan_delete_draft_owner
  ON public.potongan_timbangan
  FOR DELETE
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND EXISTS (
      SELECT 1
      FROM public.timbangan tb
      JOIN public.nota n ON n.id = tb.nota_id
      WHERE tb.id = timbangan_id AND n.status = 'draf'
    )
    AND public.perangkat_pemanggil_aktif()
  );
