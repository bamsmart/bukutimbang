-- UC-07-T6: Row Level Security policies for `aturan_potongan`.
--
-- Security guarantees:
-- 1. Only the business owner (`pemilik_bisnis`) can read or write
--    `aturan_potongan` rows for their business.
-- 2. No DELETE policy: replaced rules are closed via `berlaku_sampai` so
--    historical deduction rules remain auditable (K3).

CREATE POLICY aturan_potongan_select_owner
  ON public.aturan_potongan
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY aturan_potongan_insert_owner
  ON public.aturan_potongan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND nilai >= 0
  );

CREATE POLICY aturan_potongan_update_owner
  ON public.aturan_potongan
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
    AND nilai >= 0
  );
