-- UC-24: angka penyelesaian yang berubah harus disetujui lagi.
--
-- 1. Bila pemilik mengubah angka (misalnya panen lama baru dijual, atau
--    potongan pinjaman diubah), persetujuan kedua pihak dikosongkan. Tanpa ini
--    pemilik bisa mengubah angka sesudah penggarap setuju.
-- 2. Pemilik tetap tidak bisa mengisi atau mencabut persetujuan penggarap,
--    kecuali penggarap tanpa akun atau sudah meninggal menyetujui di kertas,
--    lengkap dengan nama wakil dan foto (UC-24-T8).
-- 3. Bila kedua pihak menyetujui dari HP masing-masing saat tanpa sinyal,
--    server yang menandai garapan selesai.

CREATE OR REPLACE FUNCTION public.jaga_persetujuan_penyelesaian()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_owner boolean;
  v_is_worker boolean;
  v_angka_berubah boolean := false;
BEGIN
  IF auth.role() = 'authenticated' THEN
    v_is_owner := public.adalah_pemilik_lahan(NEW.lahan_id);
    v_is_worker := public.adalah_penggarap_garapan(NEW.garapan_id);

    IF TG_OP = 'UPDATE' THEN
      v_angka_berubah :=
        NEW.sisa_bagian IS DISTINCT FROM OLD.sisa_bagian
        OR NEW.penggantian IS DISTINCT FROM OLD.penggantian
        OR NEW.pinjaman IS DISTINCT FROM OLD.pinjaman
        OR NEW.potong_pinjaman IS DISTINCT FROM OLD.potong_pinjaman
        OR NEW.dibayar_pemilik IS DISTINCT FROM OLD.dibayar_pemilik;
    END IF;

    IF NOT v_is_owner AND v_is_worker THEN
      IF TG_OP = 'INSERT' AND NEW.disetujui_pemilik_pada IS NOT NULL THEN
        RAISE EXCEPTION 'Penggarap tidak boleh mengisi persetujuan pemilik pada penyelesaian';
      ELSIF TG_OP = 'UPDATE' AND (
        NEW.disetujui_pemilik_pada IS DISTINCT FROM OLD.disetujui_pemilik_pada
        OR v_angka_berubah
      ) THEN
        RAISE EXCEPTION 'Penggarap tidak boleh mengubah persetujuan atau angka pemilik pada penyelesaian';
      END IF;
    END IF;

    IF v_is_owner AND NOT v_is_worker THEN
      IF TG_OP = 'INSERT' AND NEW.disetujui_penggarap_pada IS NOT NULL THEN
        RAISE EXCEPTION 'Pemilik tidak boleh mengisi persetujuan penggarap pada penyelesaian';
      ELSIF TG_OP = 'UPDATE'
        AND NEW.disetujui_penggarap_pada IS DISTINCT FROM OLD.disetujui_penggarap_pada
        AND NOT (v_angka_berubah AND NEW.disetujui_penggarap_pada IS NULL)
        AND NOT (
          NEW.cara_setuju_penggarap = 'kertas'
          AND NULLIF(btrim(NEW.wakil_penyetuju), '') IS NOT NULL
          AND NULLIF(btrim(NEW.foto_persetujuan_path), '') IS NOT NULL
          AND EXISTS (
            SELECT 1 FROM public.garapan g
            WHERE g.id = NEW.garapan_id
              AND (g.penggarap_akun_id IS NULL OR g.cara_berhenti = 'meninggal')
          )
        ) THEN
        RAISE EXCEPTION 'Pemilik tidak boleh mengubah persetujuan penggarap pada penyelesaian';
      END IF;
    END IF;

    IF v_angka_berubah THEN
      IF OLD.disetujui_pemilik_pada IS NOT NULL
         AND OLD.disetujui_penggarap_pada IS NOT NULL THEN
        RAISE EXCEPTION 'Penyelesaian sudah disetujui kedua pihak';
      END IF;
      NEW.disetujui_pemilik_pada := NULL;
      NEW.disetujui_penggarap_pada := NULL;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.selesaikan_garapan_disetujui()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.disetujui_pemilik_pada IS NOT NULL
     AND NEW.disetujui_penggarap_pada IS NOT NULL THEN
    UPDATE public.garapan
    SET status = 'selesai'
    WHERE id = NEW.garapan_id
      AND status IN ('penyelesaian', 'belum_sepakat');
  END IF;
  RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.selesaikan_garapan_disetujui() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_selesaikan_garapan_disetujui ON public.penyelesaian;
CREATE TRIGGER trg_selesaikan_garapan_disetujui
  AFTER UPDATE ON public.penyelesaian
  FOR EACH ROW
  EXECUTE FUNCTION public.selesaikan_garapan_disetujui();
