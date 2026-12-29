-- UC-06-T4: Row Level Security policies for `harga`.
--
-- Security guarantees:
-- 1. Only the business owner (`pemilik_bisnis`) can read or write `harga` rows
--    for their business.
-- 2. Prices are never exposed outside the business in Phase 1.
-- 3. No DELETE policy: price plans remain for auditability; newer plans take
--    precedence on overlapping dates.

CREATE POLICY harga_select_owner
  ON public.harga
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY harga_insert_owner
  ON public.harga
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND harga_per_kg > 0
  );

CREATE POLICY harga_update_owner
  ON public.harga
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
    AND harga_per_kg > 0
  );
