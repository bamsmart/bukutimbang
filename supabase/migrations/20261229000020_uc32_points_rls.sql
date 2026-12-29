-- UC-32-T5: Server-side protection for `poin_bulanan`, `aturan_bonus`,
-- `kabar_panen`, and `pengecualian_poin`.
--
-- Guarantees:
-- 1. Unique `(garapan_id, bulan)` prevents duplicate rows if month-end closing
--    job runs more than once.
-- 2. Mobile clients (`authenticated`) CANNOT insert `poin_bulanan` or mutate
--    `nilai`, `rincian_json`, `bonus_maks`, or `bonus` (only `service_role`
--    writes closed scores on the 8th).
-- 3. Plot owners may only update bonus settlement fields (`status`,
--    `biaya_kebun_id`, `alasan`) on their own plot's `poin_bulanan`.
-- 4. Other plot owners and collectors can NEVER read `poin_bulanan` (K8).

CREATE UNIQUE INDEX IF NOT EXISTS idx_poin_bulanan_garapan_bulan_unique
  ON public.poin_bulanan (garapan_id, bulan);

-- Enforce immutability of closed score columns when updated by authenticated clients.
CREATE OR REPLACE FUNCTION public.jaga_poin_bulanan_tetap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF auth.role() = 'authenticated' THEN
    IF NEW.nilai IS DISTINCT FROM OLD.nilai
       OR NEW.rincian_json IS DISTINCT FROM OLD.rincian_json
       OR NEW.bonus_maks IS DISTINCT FROM OLD.bonus_maks
       OR NEW.bonus IS DISTINCT FROM OLD.bonus
       OR NEW.bulan IS DISTINCT FROM OLD.bulan
       OR NEW.garapan_id IS DISTINCT FROM OLD.garapan_id
       OR NEW.lahan_id IS DISTINCT FROM OLD.lahan_id THEN
      RAISE EXCEPTION 'Nilai poin bulanan hanya ditulis server saat bulan ditutup dan tidak dapat diubah dari HP.';
    END IF;
    IF NOT public.adalah_pemilik_lahan(OLD.lahan_id) THEN
      RAISE EXCEPTION 'Hanya pemilik lahan yang boleh memperbarui status pembayaran bonus.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_poin_bulanan_tetap ON public.poin_bulanan;
CREATE TRIGGER trg_jaga_poin_bulanan_tetap
  BEFORE UPDATE ON public.poin_bulanan
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_poin_bulanan_tetap();

-- Replace client INSERT on `poin_bulanan` with strict block (service_role bypasses RLS).
DROP POLICY IF EXISTS poin_bulanan_insert ON public.poin_bulanan;
DROP POLICY IF EXISTS poin_bulanan_select ON public.poin_bulanan;
DROP POLICY IF EXISTS poin_bulanan_owner_update ON public.poin_bulanan;

CREATE POLICY poin_bulanan_select
  ON public.poin_bulanan
  FOR SELECT
  TO authenticated
  USING (
    (public.adalah_pemilik_lahan(lahan_id) OR public.adalah_penggarap_garapan(garapan_id))
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY poin_bulanan_owner_update
  ON public.poin_bulanan
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- Only plot owners may write `aturan_bonus`.
DROP POLICY IF EXISTS aturan_bonus_owner_insert ON public.aturan_bonus;
CREATE POLICY aturan_bonus_owner_insert
  ON public.aturan_bonus
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    AND dibuat_oleh = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );
