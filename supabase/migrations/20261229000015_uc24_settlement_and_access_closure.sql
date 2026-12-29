-- UC-24-T4 & T8: Server-side access closure, plot code deactivation,
-- post-stop grace acceptance for pre-stop harvests (K2), post-stop sales of
-- pre-stop harvests (K5), and RLS on penyelesaian & barang_kebun.

ALTER TABLE public.penyelesaian ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.barang_kebun ENABLE ROW LEVEL SECURITY;

-- ── penyelesaian RLS ─────────────────────────────────────────────────────────
DROP POLICY IF EXISTS penyelesaian_select_owner_or_worker ON public.penyelesaian;
CREATE POLICY penyelesaian_select_owner_or_worker
  ON public.penyelesaian
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = penyelesaian.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.id = penyelesaian.garapan_id
        AND g.penggarap_akun_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS penyelesaian_write_owner_or_worker ON public.penyelesaian;
CREATE POLICY penyelesaian_write_owner_or_worker
  ON public.penyelesaian
  FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = penyelesaian.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.id = penyelesaian.garapan_id
        AND g.penggarap_akun_id = auth.uid()
    )
  );

-- ── barang_kebun RLS ─────────────────────────────────────────────────────────
DROP POLICY IF EXISTS barang_kebun_select_owner_or_worker ON public.barang_kebun;
CREATE POLICY barang_kebun_select_owner_or_worker
  ON public.barang_kebun
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = barang_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.garapan g
      WHERE g.id = barang_kebun.garapan_id
        AND g.penggarap_akun_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS barang_kebun_write_owner ON public.barang_kebun;
CREATE POLICY barang_kebun_write_owner
  ON public.barang_kebun
  FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.lahan l
      WHERE l.id = barang_kebun.lahan_id
        AND l.pemilik_akun_id = auth.uid()
    )
  );

-- ── Trigger 1: Auto-deactivate kode_lahan when garapan leaves 'aktif' (K3) ───
-- Scoped strictly to NEW.id so other active tenancies of the same worker on
-- different plots remain 100% active (K4).
CREATE OR REPLACE FUNCTION public.deactivate_codes_on_tenancy_stop()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.status IN ('penyelesaian', 'belum_sepakat', 'selesai')
     AND OLD.status IS DISTINCT FROM NEW.status THEN
    UPDATE public.kode_lahan
    SET aktif = 0,
        dimatikan_pada = COALESCE(dimatikan_pada, now())
    WHERE garapan_id = NEW.id
      AND aktif = 1;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_deactivate_codes_on_tenancy_stop ON public.garapan;
CREATE TRIGGER trg_deactivate_codes_on_tenancy_stop
  AFTER UPDATE ON public.garapan
  FOR EACH ROW
  EXECUTE FUNCTION public.deactivate_codes_on_tenancy_stop();

-- ── Trigger 2: Guard panen inserts against garapan.berhenti (K2 & T4) ────────
-- - Rejects panen with waktu::date > garapan.berhenti.
-- - Accepts delayed offline sync when waktu::date <= garapan.berhenti and
--   stamps alasan_belakangan = 'terkirim setelah berhenti' if synced after stop.
CREATE OR REPLACE FUNCTION public.enforce_panen_stop_date_boundary()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_berhenti date;
  v_status text;
BEGIN
  SELECT berhenti, status INTO v_berhenti, v_status
  FROM public.garapan
  WHERE id = NEW.garapan_id;

  IF v_berhenti IS NOT NULL AND NEW.waktu::date > v_berhenti THEN
    RAISE EXCEPTION 'Panen setelah tanggal berhenti garapan (%) ditolak.', v_berhenti
      USING ERRCODE = '22000';
  END IF;

  IF v_berhenti IS NOT NULL AND now()::date > v_berhenti THEN
    NEW.alasan_belakangan := COALESCE(NEW.alasan_belakangan, 'terkirim setelah berhenti');
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_panen_stop_date_boundary ON public.panen;
CREATE TRIGGER trg_enforce_panen_stop_date_boundary
  BEFORE INSERT ON public.panen
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_panen_stop_date_boundary();

-- ── Trigger 3: Allow post-stop sale ONLY for pre-stop harvests (K5 & T8) ─────
CREATE OR REPLACE FUNCTION public.enforce_post_stop_sale_harvest_date()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_berhenti date;
  v_panen_date date;
BEGIN
  SELECT g.berhenti, p.waktu::date INTO v_berhenti, v_panen_date
  FROM public.panen p
  JOIN public.garapan g ON g.id = p.garapan_id
  WHERE p.id = NEW.panen_id;

  IF v_berhenti IS NOT NULL AND v_panen_date > v_berhenti THEN
    RAISE EXCEPTION 'Penjualan tidak boleh dihubungkan ke panen setelah tanggal berhenti (%).', v_berhenti
      USING ERRCODE = '22000';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_post_stop_sale_harvest_date ON public.panen_nota;
CREATE TRIGGER trg_enforce_post_stop_sale_harvest_date
  BEFORE INSERT ON public.panen_nota
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_post_stop_sale_harvest_date();
